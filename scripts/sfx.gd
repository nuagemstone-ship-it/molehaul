extends Node
## Plays the sounds in res://audio. Swap a .wav for your own with the same name.

const NAMES: Array[String] = ["tap", "grab", "chip", "tink", "break", "pocket", "coin", "buy", "no", "click", "whoosh"]
var streams: Dictionary = {}
var pool: Array[AudioStreamPlayer3D] = []
var idx: int = 0


func _ready() -> void:
	for n: String in NAMES:
		var path: String = "res://audio/%s.wav" % n
		if ResourceLoader.exists(path):
			streams[n] = load(path)
	for i: int in 14:
		var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p.unit_size = 4.0
		p.max_distance = 30.0
		add_child(p)
		pool.append(p)
	if ResourceLoader.exists("res://audio/cave.wav"):
		var amb: AudioStreamPlayer = AudioStreamPlayer.new()
		var s: AudioStreamWAV = load("res://audio/cave.wav")
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		amb.stream = s
		amb.volume_db = -14.0
		add_child(amb)
		amb.play()


func play(n: String, at: Vector3, db: float = 0.0, spread: float = 0.08) -> void:
	if not streams.has(n):
		return
	var p: AudioStreamPlayer3D = pool[idx]
	idx = (idx + 1) % pool.size()
	p.stream = streams[n]
	p.global_position = at
	p.volume_db = db
	p.pitch_scale = randf_range(1.0 - spread, 1.0 + spread)
	p.play()
