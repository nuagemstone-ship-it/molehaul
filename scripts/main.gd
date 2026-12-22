extends Node3D
## Starts VR if a headset is there, otherwise a keyboard and mouse preview.

var world: World
var player: Player


func _ready() -> void:
	world = World.new()
	add_child(world)
	player = Player.new()
	add_child(player)
	world.player = player
	for p: Paw in player.paws:
		p.add_to_group("paws")
	var xr: XRInterface = XRServer.find_interface("OpenXR")
	if xr != null and xr.is_initialized():
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		if xr.has_signal("session_begun"):
			xr.connect("session_begun", _match_refresh_rate.bind(xr))
	elif not OS.has_feature("mobile"):
		player.enter_flat()


## Runs physics at the headset's own refresh rate so the paws feel smooth.
func _match_refresh_rate(xr: XRInterface) -> void:
	var rate: float = float(xr.call("get_display_refresh_rate"))
	var rates: Array = xr.call("get_available_display_refresh_rates")
	if rates.has(90.0):
		xr.call("set_display_refresh_rate", 90.0)
		rate = 90.0
	Engine.physics_ticks_per_second = int(roundf(rate)) if rate > 30.0 else 90
