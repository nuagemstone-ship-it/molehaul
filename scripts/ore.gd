class_name Ore
extends StaticBody3D
## Ore in the wall. It cracks and loses pieces as you hit it, then breaks into nuggets.

const RESPAWN: float = 150.0

var id: String = "copper"
var out: Vector3 = Vector3.UP   ## direction away from the wall
var hp: float = 1.0
var broken: bool = false
var _vis: MeshInstance3D
var _shape: CollisionShape3D
var _shake: float = 0.0
var _back: float = 0.0
static var _meshes: Dictionary = {}


## stage 0 = untouched, 1 = cracked, 2 = nearly broken
static func mesh_for(item: String, stage: int) -> ArrayMesh:
	var key: String = item + str(stage)
	if not _meshes.has(key):
		var c: Color = Game.ITEMS[item]["color"]
		var r: RandomNumberGenerator = RandomNumberGenerator.new()
		r.seed = hash(item)
		var m: MeshLib = MeshLib.new()
		var rock: Color = {"copper": Color(0.44, 0.31, 0.27), "iron": Color(0.25, 0.25, 0.30), "gold": Color(0.40, 0.30, 0.26), "amber": Color(0.32, 0.27, 0.22)}.get(item, Color(0.33, 0.30, 0.42))
		var shrink: float = 1.0 - 0.10 * stage
		m.blob(MeshLib.at(Vector3(0, 0.02, 0), Vector3(0.33, 0.17, 0.31) * shrink), 0.20 + 0.08 * stage, 5 + stage, MeshLib.matte(rock))
		m.blob(MeshLib.at(Vector3(0.19, 0.0, 0.10), Vector3(0.16, 0.12, 0.15) * shrink), 0.25, 8, MeshLib.matte(rock.lightened(0.08)), 0)
		m.blob(MeshLib.at(Vector3(-0.17, 0.0, -0.14), Vector3(0.15, 0.11, 0.16) * shrink), 0.25, 9, MeshLib.matte(rock.darkened(0.12)), 0)
		var full: int = 9
		var left: int = full - stage * 3
		for i: int in full:
			var a: float = TAU * i / full * 2.0 + r.randf() * 0.6
			var k: float = 0.02 if i == 0 else r.randf_range(0.10, 0.27)
			var big: float = r.randf_range(0.75, 1.25)
			var turn: Vector3 = Vector3(r.randf() * 3.0, r.randf() * 3.0, r.randf() * 3.0)
			if i >= left:
				continue
			var p: Vector3 = Vector3(cos(a) * k, 0.155 - k * 0.32, sin(a) * k)
			var lean: Vector3 = Vector3(cos(a) * k * 2.6, 1, sin(a) * k * 2.6)
			match item:
				"copper":
					m.gloss(0.7).blob(MeshLib.at(p, Vector3(0.075, 0.05, 0.075) * big, turn), 0.22, i, MeshLib.glow(c, 0.14), 0)
					if i % 3 == 0:
						m.gloss(0.2).blob(MeshLib.at(p + Vector3(0.05, 0.0, 0.03), Vector3.ONE * 0.03, turn), 0.2, i, MeshLib.matte(Color(0.35, 0.70, 0.58)), 0)
				"iron":
					m.gloss(1.0).box(MeshLib.at(p, Vector3.ONE, turn), Vector3(0.10, 0.075, 0.085) * big, MeshLib.matte(c.darkened(0.12 * (i % 3))))
				"gold":
					m.gloss(1.0).blob(MeshLib.at(p, Vector3(0.062, 0.05, 0.062) * big, turn), 0.3, i, MeshLib.glow(c, 0.25), 0)
					m.box(MeshLib.at(p * 0.92, Vector3.ONE, Vector3(0, a, 0.2)), Vector3(0.17, 0.018, 0.026), MeshLib.glow(c.lightened(0.1), 0.2))
				"amber":
					m.gloss(0.8).blob(MeshLib.at(p, Vector3(0.062, 0.085, 0.062) * big, turn * 0.15), 0.08, i, MeshLib.glow(c, 0.5), 1 if i == 0 else 0)
				"frost":
					m.gloss(1.0).crystal(p - Vector3(0, 0.05, 0), lean, 0.36 * big, 0.034, MeshLib.glow(c, 0.4))
				"opal":
					m.gloss(1.0).crystal(p - Vector3(0, 0.05, 0), lean, 0.20 * big, 0.066, MeshLib.glow(c.lerp(Color(0.6, 0.8, 1.0), 0.35 * (i % 3)), 0.45))
				"star":
					m.gloss(1.0).crystal(p - Vector3(0, 0.05, 0), lean, 0.34 * big, 0.045, MeshLib.glow(c, 0.75))
		if stage > 0:
			m.gloss(0.0)
			for i: int in 3 + stage * 3:   # dark cracks
				var a: float = TAU * i / (3.0 + stage * 3.0) + 0.4
				m.box(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, 0.42), Vector3(cos(a) * 0.15, 0.135, sin(a) * 0.15)), Vector3(0.25, 0.02, 0.014 + 0.007 * stage), MeshLib.matte(Color(0.07, 0.04, 0.07)))
		m.ink(0.009)
		_meshes[key] = m.mesh()
	return _meshes[key]


func _ready() -> void:
	add_to_group("ores")
	collision_layer = 1
	collision_mask = 0
	hp = float(Game.ORES[id]["hp"])
	_vis = MeshInstance3D.new()
	_vis.mesh = mesh_for(id, 0)
	_vis.visibility_range_end = 40.0
	add_child(_vis)
	_shape = CollisionShape3D.new()
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = 0.24
	_shape.shape = s
	add_child(_shape)
	set_process(false)


static func touching(tree: SceneTree, p: Vector3, extra: float = 0.0) -> Ore:
	for n: Node in tree.get_nodes_in_group("ores"):
		var o: Ore = n
		if not o.broken and o.global_position.distance_to(p) < 0.42 + extra:
			return o
	return null


func hit(force: float, at: Vector3) -> bool:
	if broken:
		return false
	set_process(true)
	var tier: int = int(Game.ORES[id]["tier"])
	var lv: int = Game.level("pick")
	if lv < tier:   # too hard: it just rings and sparks
		Sfx.play("tink", at, 0.0, 0.05, 0.8)
		_bits(at, 5, Color(1.0, 0.9, 0.55), 0.012, 4.0)
		return false
	hp -= float(Game.PICKS[lv]["damage"]) * force
	_shake = 1.0
	_bits(at, 7, Game.ITEMS[id]["color"], 0.03, 3.0)
	if hp > 0.0:
		var part: float = hp / float(Game.ORES[id]["hp"])
		Sfx.play(Game.ORES[id]["sound"], at, 0.0, 0.05, 1.0 + (1.0 - part) * 0.25)   # rises as it gets close to breaking
		_vis.mesh = mesh_for(id, 0 if part > 0.67 else (1 if part > 0.34 else 2))
		return true
	broken = true
	_back = RESPAWN
	_vis.visible = false
	_shape.set_deferred("disabled", true)
	Sfx.play("break", at, 2.0)
	Sfx.play(Game.ORES[id]["sound"], at, 0.0, 0.05, 0.75)
	_bits(global_position + out * 0.2, 16, Game.ITEMS[id]["color"], 0.035, 3.5)
	_bits(global_position + out * 0.15, 9, Color(0.36, 0.30, 0.36), 0.085, 2.6)
	for i: int in 3:
		var l: Loose = Loose.make(id)
		get_parent().add_child(l)
		l.global_position = global_position + out * 0.35 + Vector3(randf_range(-0.12, 0.12), 0.1 * i, randf_range(-0.12, 0.12))
		l.rotation = Vector3(randf(), randf(), randf()) * TAU
		l.linear_velocity = out * randf_range(0.6, 1.4) + Vector3.UP * 1.2
		l.free_t = 2.4
	return true


func _bits(at: Vector3, n: int, col: Color, size: float, speed: float) -> void:
	MeshLib.burst(get_parent(), at, out, n, col, size, speed)


func _process(dt: float) -> void:
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - dt * 6.0)
		_vis.position = Vector3(randf() - 0.5, 0, randf() - 0.5) * 0.05 * _shake
	if broken:
		_back -= dt
		if _back <= 0.0:
			broken = false
			hp = float(Game.ORES[id]["hp"])
			_vis.mesh = mesh_for(id, 0)
			_vis.visible = true
			_shape.disabled = false
	elif _shake <= 0.0:
		set_process(false)
