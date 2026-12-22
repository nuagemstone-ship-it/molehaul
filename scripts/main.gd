extends Node3D
## Starts VR if a headset is there, otherwise a keyboard and mouse preview.

var world: World
var player: Player
var _xr: XRInterface
var _rates: Array[float] = []
var _rate: float = 90.0
var _slow: int = 0
var _t: float = 0.0
var _frames: int = 0


func _ready() -> void:
	player = Player.new()
	world = World.new()
	world.player = player
	player.world = world
	add_child(world)
	add_child(player)
	for p: Paw in player.paws:
		p.add_to_group("paws")
	_xr = XRServer.find_interface("OpenXR")
	if _xr != null and _xr.is_initialized():
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		if _xr.has_signal("session_begun"):
			_xr.connect("session_begun", _session)
	elif not OS.has_feature("mobile"):
		_xr = null
		player.enter_flat()


func _session() -> void:
	for r: Variant in _xr.call("get_available_display_refresh_rates"):
		if float(r) >= 72.0 and float(r) <= 120.5:
			_rates.append(float(r))
	_rates.sort()
	if _xr.has_method("set_cpu_level"):   # ask the headset for steady high speed
		_xr.call("set_cpu_level", 2)
		_xr.call("set_gpu_level", 2)
	_set_rate(_rates[-1] if not _rates.is_empty() else float(_xr.call("get_display_refresh_rate")))


func _set_rate(r: float) -> void:
	_rate = r if r > 30.0 else 90.0
	_xr.call("set_display_refresh_rate", _rate)
	Engine.physics_ticks_per_second = roundi(_rate)
	_slow = 0


## Starts at the fastest rate the headset offers and steps down if it can't hold it: a steady 90 beats a shaky 120.
func _process(dt: float) -> void:
	if _xr == null or _rates.is_empty():
		return
	_t += dt
	_frames += 1
	if _t < 2.0:
		return
	var fps: float = _frames / _t
	_t = 0.0
	_frames = 0
	if Time.get_ticks_msec() < 8000 or fps < 20.0:   # still loading, or the headset is off
		return
	_slow = _slow + 1 if fps < _rate * 0.95 else maxi(0, _slow - 1)
	if _slow >= 3:
		var i: int = _rates.find(_rate)
		if i > 0:
			_set_rate(_rates[i - 1])
		else:
			_slow = 0
