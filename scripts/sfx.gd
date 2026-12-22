extends Node
## Plays the sounds in res://audio (made by tools/make_audio.py). "hit_rock" picks one of hit_rock_0, hit_rock_1, ... each time.
## Every cave has its own echo, and under water everything is muffled.

const AMBIENCE: Dictionary = {"camp": "amb_camp", "hollow": "amb_cave", "loft": "amb_cave", "lake": "amb_lake", "falls": "amb_lake",
	"grotto": "amb_grotto", "crystal": "amb_crystal", "deep": "amb_deep", "vault": "amb_deep", "ice": "amb_ice", "forge": "amb_forge"}
const ECHO: Dictionary = {"camp": 0.14, "hollow": 0.16, "lake": 0.24, "grotto": 0.20, "crystal": 0.30, "deep": 0.26, "ice": 0.26, "forge": 0.20}
var streams: Dictionary = {}
var pool: Array[AudioStreamPlayer3D] = []
var idx: int = 0
var _last: Dictionary = {}
var _amb: Array[AudioStreamPlayer] = []
var _amb_on: int = 0
var _amb_name: String = ""
var _echo: AudioEffectReverb
var _muffle: AudioEffectLowPassFilter
var _echo_to: float = 0.1
var _dull_to: float = 20000.0


func _ready() -> void:
	AudioServer.add_bus()
	var b: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(b, "World")
	_muffle = AudioEffectLowPassFilter.new()
	_muffle.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(b, _muffle)
	_echo = AudioEffectReverb.new()
	_echo.room_size = 0.62
	_echo.damping = 0.72
	_echo.spread = 0.9
	_echo.hipass = 0.12
	_echo.wet = 0.1
	_echo.dry = 1.0
	AudioServer.add_bus_effect(b, _echo)
	var takes: Dictionary = (load("res://audio/takes.json") as JSON).data
	for n: String in takes.keys():
		var list: Array[AudioStream] = []
		if int(takes[n]) == 0:
			list.append(load("res://audio/%s.wav" % n))
		for i: int in int(takes[n]):
			list.append(load("res://audio/%s_%d.wav" % [n, i]))
		streams[n] = list
	for i: int in 24:
		var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p.unit_size = 4.0
		p.max_distance = 34.0
		p.bus = &"World"
		p.attenuation_filter_cutoff_hz = 9000.0
		add_child(p)
		pool.append(p)
	for i: int in 2:
		var a: AudioStreamPlayer = AudioStreamPlayer.new()
		a.volume_db = -60.0
		a.bus = &"World"
		add_child(a)
		_amb.append(a)


func looped(n: String) -> AudioStreamWAV:
	var s: AudioStreamWAV = load("res://audio/%s.wav" % n)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	return s


## Fades to the background sound and echo of an area.
func area(zone: String) -> void:
	_echo_to = float(ECHO.get(zone, 0.18))
	var n: String = AMBIENCE.get(zone, "amb_cave")
	if n == _amb_name:
		return
	_amb_name = n
	_amb_on = 1 - _amb_on
	_amb[_amb_on].stream = looped(n)
	_amb[_amb_on].play()


func under_water(on: bool) -> void:
	_dull_to = 620.0 if on else 20000.0


func _process(dt: float) -> void:
	_echo.wet = move_toward(_echo.wet, _echo_to, dt * 0.25)
	_muffle.cutoff_hz = lerpf(_muffle.cutoff_hz, _dull_to, 1.0 - exp(-9.0 * dt))
	for i: int in 2:
		var goal: float = -13.0 if i == _amb_on else -60.0
		_amb[i].volume_db = move_toward(_amb[i].volume_db, goal, dt * 22.0)
		if i != _amb_on and _amb[i].playing and _amb[i].volume_db < -59.0:
			_amb[i].stop()


func play(n: String, at: Vector3, db: float = 0.0, spread: float = 0.06, pitch: float = 1.0) -> void:
	if not streams.has(n):
		push_warning("no sound called " + n)
		return
	var list: Array = streams[n]
	var k: int = randi() % list.size()
	if list.size() > 1 and k == int(_last.get(n, -1)):   # never the same take twice in a row
		k = (k + 1) % list.size()
	_last[n] = k
	var p: AudioStreamPlayer3D = pool[idx]
	idx = (idx + 1) % pool.size()
	p.stream = list[k]
	p.global_position = at
	p.volume_db = db + randf_range(-1.0, 0.5)
	p.pitch_scale = pitch * randf_range(1.0 - spread, 1.0 + spread)
	p.play()


## A looping sound stuck to a place, like a waterfall.
func place_loop(parent: Node, n: String, at: Vector3, db: float, reach: float) -> void:
	var p: AudioStreamPlayer3D = loop_on(parent, n, db)
	p.unit_size = reach * 0.25
	p.max_distance = reach
	p.global_position = at


func loop_on(parent: Node, n: String, db: float) -> AudioStreamPlayer3D:
	var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	p.stream = looped(n)
	p.volume_db = db
	p.bus = &"World"
	parent.add_child(p)
	p.play()
	return p
