class_name Loose
extends RigidBody3D
## A stone or nugget you can pick up. Sits still until something moves it.

signal gone

var id: String = "pebble"
var in_hand: bool = false
static var _meshes: Dictionary = {}


static func make(item: String) -> Loose:
	var l: Loose = Loose.new()
	l.id = item
	return l


static func mesh_for(item: String) -> ArrayMesh:
	if not _meshes.has(item):
		var c: Color = Game.ITEMS[item]["color"]
		var m: MeshLib = MeshLib.new()
		if item in ["pebble", "smooth", "geode"]:
			m.blob(MeshLib.at(Vector3.ZERO, Vector3(0.095, 0.07, 0.085)), 0.22 if item == "pebble" else 0.08, hash(item) % 90, MeshLib.matte(c if item != "geode" else Color(0.55, 0.5, 0.52)))
			if item == "geode":
				m.crystal(Vector3(0, 0.03, 0), Vector3(0.1, 1, 0.1), 0.09, 0.028, MeshLib.glow(c))
				m.crystal(Vector3(0.03, 0.03, 0.02), Vector3(0.6, 1, 0.3), 0.07, 0.022, MeshLib.glow(c))
		else:
			m.blob(MeshLib.at(Vector3.ZERO, Vector3(0.062, 0.055, 0.066)), 0.3, hash(item) % 90, MeshLib.glow(c, 0.55), 0)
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
	add_child(mi)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = 0.065
	cs.shape = s
	add_child(cs)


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
	in_hand = true
	freeze = true


func let_go(v: Vector3) -> void:
	in_hand = false
	freeze = false
	linear_velocity = v


func collect() -> void:
	remove_from_group("loose")
	gone.emit()
	queue_free()
