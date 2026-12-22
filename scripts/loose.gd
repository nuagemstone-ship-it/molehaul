class_name Loose
extends RigidBody3D
## A stone or a piece of ore you can pick up. Sits still until something moves it.

signal gone

var id: String = "pebble"
var count: int = 1         ## how many pieces this one stands for (only when you empty a very full backpack)
var in_hand: bool = false
var free_t: float = 99.0   ## seconds since you let go of it, so the magnet doesn't snatch it back
var _clinks: int = 0
var _was: Vector3 = Vector3.INF
static var _grip: PhysicsMaterial


static func make(item: String) -> Loose:
	var l: Loose = Loose.new()
	l.id = item
	return l


func _ready() -> void:
	add_to_group("loose")
	collision_layer = 2
	collision_mask = 1
	mass = 0.6
	continuous_cd = true
	linear_damp = 0.35
	angular_damp = 6.0
	if _grip == null:
		_grip = PhysicsMaterial.new()
		_grip.friction = 1.0
		_grip.rough = true
		_grip.bounce = 0.0
	physics_material_override = _grip
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = Models.get_mesh("loot_" + id)
	mi.visibility_range_end = 26.0
	add_child(mi)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var s: BoxShape3D = BoxShape3D.new()   # flat sides, so it lies still
	s.size = (mi.mesh.get_aabb().size * 0.80).max(Vector3.ONE * 0.06)
	cs.shape = s
	cs.position = mi.mesh.get_aabb().get_center()
	add_child(cs)
	contact_monitor = true
	max_contacts_reported = 1
	body_entered.connect(_clink)
	set_physics_process(not freeze)


func _clink(_o: Node) -> void:
	if _clinks < 3 and linear_velocity.length() > 0.7:
		_clinks += 1
		Sfx.play("clack", global_position, clampf(linear_velocity.length() * 2.0 - 14.0, -14.0, -3.0), 0.2)


func _physics_process(dt: float) -> void:
	free_t += dt
	if freeze or sleeping:
		_was = global_position
	else:
		_was = keep_out_of_rock(self, _was)
	if not freeze and get_contact_count() > 0:   # on the ground: come to rest quickly
		linear_velocity *= exp(-5.0 * dt)
		angular_velocity *= exp(-9.0 * dt)
	if global_position.y < -110.0:
		collect()


## Small fast things can slip through thin rock between two physics steps. If that happened, put it back on the surface.
static func keep_out_of_rock(b: RigidBody3D, was: Vector3) -> Vector3:
	var now: Vector3 = b.global_position
	if was.distance_squared_to(now) > 0.000004 and was.distance_squared_to(now) < 4.0:
		var h: Dictionary = b.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(was, now, 1))
		if not h.is_empty() and h["collider"] is StaticBody3D:
			var n: Vector3 = h["normal"]
			now = (h["position"] as Vector3) + n * 0.055
			b.global_position = now
			b.linear_velocity = b.linear_velocity.slide(n) * 0.5
	return now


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
	_layer(Models.HANDS)


func let_go(v: Vector3) -> void:
	in_hand = false
	freeze = false
	sleeping = false
	linear_velocity = v + Vector3.DOWN * 0.2   # never hangs in the air for a moment
	free_t = 0.0
	_clinks = 0
	_layer(1)


func _layer(n: int) -> void:
	(get_child(0) as MeshInstance3D).layers = n


func collect() -> void:
	remove_from_group("loose")
	gone.emit()
	queue_free()
