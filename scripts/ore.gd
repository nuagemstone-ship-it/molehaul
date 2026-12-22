class_name Ore
extends StaticBody3D
## A lump of ore in the wall. Crack it with a pickaxe and nuggets drop out.

const RESPAWN: float = 150.0

var id: String = "copper"
var out: Vector3 = Vector3.UP   ## direction away from the wall
var hp: float = 1.0
var broken: bool = false
var _vis: MeshInstance3D
var _shape: CollisionShape3D
var _label: Label3D
var _label_t: float = 0.0
var _shake: float = 0.0
var _back: float = 0.0
static var _meshes: Dictionary = {}


static func mesh_for(item: String) -> ArrayMesh:
	if not _meshes.has(item):
		var c: Color = Game.ITEMS[item]["color"]
		var g: Color = MeshLib.glow(c, 0.6)
		var m: MeshLib = MeshLib.new()
		m.blob(MeshLib.at(Vector3(0, 0.02, 0), Vector3(0.34, 0.17, 0.32)), 0.18, 5, MeshLib.matte(Color(0.42, 0.36, 0.38)))
		var r: RandomNumberGenerator = RandomNumberGenerator.new()
		r.seed = hash(item)
		for i: int in 7:
			var a: float = TAU * i / 7.0 + r.randf() * 0.5
			var k: float = 0.0 if i == 0 else r.randf_range(0.12, 0.23)
			var p: Vector3 = Vector3(cos(a) * k, 0.12 - k * 0.2, sin(a) * k)
			if item in ["copper", "amber"]:
				m.blob(MeshLib.at(p, Vector3.ONE * r.randf_range(0.07, 0.12), Vector3(r.randf() * 3.0, 0, r.randf() * 3.0)), 0.22, i, g, 0)
			else:
				m.crystal(p - Vector3(0, 0.04, 0), Vector3(cos(a) * k * 2.4, 1, sin(a) * k * 2.4), r.randf_range(0.2, 0.38), r.randf_range(0.035, 0.06), g)
		_meshes[item] = m.mesh()
	return _meshes[item]


func _ready() -> void:
	add_to_group("ores")
	collision_layer = 1
	collision_mask = 0
	hp = float(Game.ORES[id]["hp"])
	_vis = MeshInstance3D.new()
	_vis.mesh = mesh_for(id)
	add_child(_vis)
	_shape = CollisionShape3D.new()
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = 0.24
	_shape.shape = s
	add_child(_shape)
	_label = MeshLib.text("", 0.05)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position = Vector3(0, 0.55, 0)
	_label.visible = false
	add_child(_label)


static func touching(tree: SceneTree, p: Vector3, extra: float = 0.0) -> Ore:
	for n: Node in tree.get_nodes_in_group("ores"):
		var o: Ore = n
		if not o.broken and o.global_position.distance_to(p) < 0.40 + extra:
			return o
	return null


func hit(force: float, at: Vector3) -> bool:
	if broken:
		return false
	var tier: int = int(Game.ORES[id]["tier"])
	var lv: int = Game.level("pick")
	if lv < tier:
		_say("Needs %s" % Game.PICKS[tier]["name"])
		Sfx.play("tink", at)
		return false
	hp -= float(Game.PICKS[lv]["damage"]) * force
	_shake = 1.0
	_chips(at, 7)
	if hp > 0.0:
		Sfx.play("chip", at)
		_say(str(Game.ITEMS[id]["name"]))
		_vis.scale = Vector3.ONE * lerpf(0.72, 1.0, clampf(hp / float(Game.ORES[id]["hp"]), 0.0, 1.0))
		return true
	broken = true
	_back = RESPAWN
	_vis.visible = false
	_shape.set_deferred("disabled", true)
	Sfx.play("break", at, 2.0)
	_chips(global_position + out * 0.2, 18)
	for i: int in 3:
		var l: Loose = Loose.make(id)
		get_parent().add_child(l)
		l.global_position = global_position + out * 0.35 + Vector3(randf_range(-0.12, 0.12), 0.1 * i, randf_range(-0.12, 0.12))
		l.linear_velocity = out * randf_range(0.6, 1.4) + Vector3.UP * 1.2
	return true


func _say(s: String) -> void:
	_label.text = s
	_label.visible = true
	_label_t = 1.6


func _chips(at: Vector3, n: int) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3.ONE * 0.03
	var mt: StandardMaterial3D = StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.albedo_color = Game.ITEMS[id]["color"]
	bm.material = mt
	p.mesh = bm
	p.amount = n
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.7
	p.direction = out
	p.spread = 55.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, -8, 0)
	get_parent().add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


func _process(dt: float) -> void:
	if _label_t > 0.0:
		_label_t -= dt
		_label.visible = _label_t > 0.0
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - dt * 6.0)
		_vis.position = Vector3(randf() - 0.5, 0, randf() - 0.5) * 0.05 * _shake
	if broken:
		_back -= dt
		if _back <= 0.0:
			broken = false
			hp = float(Game.ORES[id]["hp"])
			_vis.scale = Vector3.ONE
			_vis.visible = true
			_shape.disabled = false
