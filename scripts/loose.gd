class_name Loose
extends RigidBody3D
## A stone or nugget you can pick up. Sits still until something moves it.

signal gone

var id: String = "pebble"
var in_hand: bool = false
var free_t: float = 99.0   ## seconds since you let go of it, so the magnet doesn't snatch it back
var _clinks: int = 0
static var _meshes: Dictionary = {}


static func make(item: String) -> Loose:
	var l: Loose = Loose.new()
	l.id = item
	return l


static func mesh_for(item: String) -> ArrayMesh:
	if not _meshes.has(item):
		var c: Color = Game.ITEMS[item]["color"]
		var m: MeshLib = MeshLib.new()
		match item:
			"pebble":
				m.blob(MeshLib.at(Vector3.ZERO, Vector3(0.095, 0.07, 0.085)), 0.24, 3, MeshLib.matte(c))
			"smooth":
				m.gloss(0.35).blob(MeshLib.at(Vector3.ZERO, Vector3(0.10, 0.058, 0.082)), 0.05, 8, MeshLib.matte(c))
			"geode":
				m.blob(MeshLib.at(Vector3.ZERO, Vector3(0.095, 0.075, 0.09)), 0.16, 5, MeshLib.matte(Color(0.50, 0.44, 0.50)))
				m.gloss(1.0)
				for i: int in 4:
					var a: float = TAU * i / 4.0
					m.crystal(Vector3(cos(a) * 0.025, 0.035, sin(a) * 0.025), Vector3(cos(a) * 0.5, 1, sin(a) * 0.5), 0.075, 0.02, MeshLib.glow(c, 0.45))
			"copper", "gold", "iron":
				m.gloss(1.0).blob(MeshLib.at(Vector3.ZERO, Vector3(0.062, 0.052, 0.058)), 0.26, 4, MeshLib.glow(c, 0.12))
				m.blob(MeshLib.at(Vector3(0.035, 0.018, 0.015), Vector3.ONE * 0.034), 0.25, 9, MeshLib.glow(c.lightened(0.12), 0.12), 0)
				m.blob(MeshLib.at(Vector3(-0.03, 0.01, -0.025), Vector3.ONE * 0.030), 0.25, 2, MeshLib.glow(c.darkened(0.12), 0.1), 0)
			"amber":
				m.gloss(0.8).blob(MeshLib.at(Vector3.ZERO, Vector3(0.056, 0.068, 0.052)), 0.12, 6, MeshLib.glow(c, 0.5))
			_:
				m.gloss(1.0)
				m.crystal(Vector3(0, -0.06, 0), Vector3(0.1, 1, 0), 0.14, 0.034, MeshLib.glow(c, 0.5))
				m.crystal(Vector3(0.012, -0.05, 0.01), Vector3(0.8, 1, 0.4), 0.095, 0.024, MeshLib.glow(c, 0.5))
				m.crystal(Vector3(-0.012, -0.05, -0.01), Vector3(-0.7, 1, -0.5), 0.085, 0.022, MeshLib.glow(c.lightened(0.15), 0.5))
		m.ink(0.0045)
		_meshes[item] = m.mesh()
	return _meshes[item]


func _ready() -> void:
	add_to_group("loose")
	collision_layer = 2
	collision_mask = 1
	mass = 0.4
	continuous_cd = true
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh_for(id)
	mi.visibility_range_end = 26.0
	add_child(mi)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = 0.065
	cs.shape = s
	add_child(cs)
	contact_monitor = true
	max_contacts_reported = 1
	body_entered.connect(_clink)
	set_physics_process(not freeze)


func _clink(_o: Node) -> void:
	if _clinks < 3 and linear_velocity.length() > 0.7:
		_clinks += 1
		Sfx.play("rattle", global_position, -9.0, 0.2)


func _physics_process(dt: float) -> void:
	free_t += dt


static func nearest(tree: SceneTree, p: Vector3, reach: float) -> Loose:
	var best: Loose = null
	var d: float = reach
	for n: Node in tree.get_nodes_in_group("loose"):
		var l: Loose = n
		var e: float = l.global_position.distance_to(p)
		if e < d and not l.is_queued_for_deletion():
			d = e
			best = l
	return best


func take() -> void:
	set_physics_process(true)
	in_hand = true
	freeze = true


func let_go(v: Vector3) -> void:
	in_hand = false
	freeze = false
	linear_velocity = v
	free_t = 0.0
	_clinks = 0


func collect() -> void:
	remove_from_group("loose")
	gone.emit()
	queue_free()
