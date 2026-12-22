extends Node
## Plays the sounds in res://audio. Swap a .wav for your own with the same name.

const NAMES: Array[String] = ["tap", "grab", "chip", "chip_metal", "chip_crystal", "chip_soft", "tink", "break", "pocket", "coin", "buy", "no",
	"click", "whoosh", "sell", "rattle", "leather", "splash", "paddle", "clap", "mole_hi", "mole_happy"]
const AMBIENCE: Dictionary = {"camp": "amb_camp", "hollow": "amb_camp", "loft": "amb_camp", "lake": "amb_lake", "falls": "amb_lake",
	"grotto": "amb_shroom", "crystal": "amb_crystal", "deep": "amb_deep", "vault": "amb_deep"}
var streams: Dictionary = {}
var pool: Array[AudioStreamPlayer3D] = []
var idx: int = 0
var _amb: Array[AudioStreamPlayer] = []
var _amb_on: int = 0
var _amb_name: String = ""


func _ready() -> void:
	for n: String in NAMES:
		streams[n] = load("res://audio/%s.wav" % n)
	for i: int in 18:
		var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p.unit_size = 4.0
		p.max_distance = 32.0
		add_child(p)
		pool.append(p)
	for i: int in 2:
		var a: AudioStreamPlayer = AudioStreamPlayer.new()
		a.volume_db = -60.0
		add_child(a)
		_amb.append(a)


func looped(n: String) -> AudioStreamWAV:
	var s: AudioStreamWAV = load("res://audio/%s.wav" % n)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	return s


## Fades to the background sound of an area.
func area(zone: String) -> void:
	var n: String = AMBIENCE.get(zone, "amb_camp")
	if n == _amb_name:
		return
	_amb_name = n
	_amb_on = 1 - _amb_on
	_amb[_amb_on].stream = looped(n)
	_amb[_amb_on].play()


func _process(dt: float) -> void:
	for i: int in 2:
		var goal: float = -15.0 if i == _amb_on else -60.0
		_amb[i].volume_db = move_toward(_amb[i].volume_db, goal, dt * 22.0)
		if i != _amb_on and _amb[i].playing and _amb[i].volume_db < -59.0:
			_amb[i].stop()


func play(n: String, at: Vector3, db: float = 0.0, spread: float = 0.08, pitch: float = 1.0) -> void:
	if not streams.has(n):
		return
	var p: AudioStreamPlayer3D = pool[idx]
	idx = (idx + 1) % pool.size()
	p.stream = streams[n]
	p.global_position = at
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(1.0 - spread, 1.0 + spread)
	p.play()


## A looping sound stuck to a place, like a waterfall.
func place_loop(parent: Node, n: String, at: Vector3, db: float, reach: float) -> void:
	var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	p.stream = looped(n)
	p.unit_size = reach * 0.25
	p.max_distance = reach
	p.volume_db = db
	parent.add_child(p)
	p.global_position = at
	p.play()
