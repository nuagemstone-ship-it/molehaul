class_name Paw
extends Node3D
## One digging paw: works out what the hand touches, and draws itself.
## The paw stays where it touched the rock while your real hand keeps moving,
## and the gap between the two is what pushes your body.

const RADIUS: float = 0.075
const STICK: float = 0.025      ## how far you must lift off before the paw lets go
const GRAB_REACH: float = 0.09  ## extra reach when squeezing grip
const BREAK_DIST: float = 0.65  ## paw lets go if your hand gets this far away

var player: Node3D
var ctrl: XRController3D
var left: bool = false

# filled in by the player (or by tests)
var grip: bool = false
var trigger: bool = false
var grip_edge: bool = false
var trigger_edge: bool = false

var pos: Vector3 = Vector3.ZERO      ## where the paw really is
var normal: Vector3 = Vector3.UP
var touching: bool = false
var grabbed: bool = false
var push: Vector3 = Vector3.ZERO     ## how far this paw wants to move the body
var held: Loose = null
var pick_out: bool = false
var hand_vel: Vector3 = Vector3.ZERO

var _last_target: Vector3 = Vector3.ZERO
var _tips: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _hit_cool: float = 0.0
var _tink_cool: float = 0.0
var _touch_cool: float = 0.0
var _shape: SphereShape3D = SphereShape3D.new()
var _pick: Node3D
var _pick_level: int = -1


func setup(p: Node3D, c: XRController3D, is_left: bool) -> void:
	player = p
	ctrl = c
	left = is_left
	top_level = true
	_shape.radius = RADIUS
	add_child(_build_paw())
	reset()


func target() -> Vector3:
	var head: Vector3 = player.head_pos()
	var chest: Vector3 = head + Vector3.DOWN * 0.22
	var off: Vector3 = (ctrl.global_position - chest) * Game.t("arm")
	return chest + off.limit_length(1.25)


func reset() -> void:
	touching = false
	grabbed = false
	push = Vector3.ZERO
	_last_target = target()
	pos = _last_target
	if is_inside_tree() and player.is_inside_tree():
		pos = _sweep(player.head_pos() + Vector3.DOWN * 0.1, pos)[0]   # never start behind a wall


func _space() -> PhysicsDirectSpaceState3D:
	return player.get_world_3d().direct_space_state


## Moves a ball from a to b and stops at rock. Returns [end position, hit?, normal].
func _sweep(a: Vector3, b: Vector3) -> Array:
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = _shape
	q.collision_mask = 1
	for attempt: int in 3:
		q.transform.origin = a
		q.motion = b - a
		var r: PackedFloat32Array = _space().cast_motion(q)
		if r[0] >= 1.0:
			return [b, false, Vector3.UP]
		var at: Vector3 = a + (b - a) * r[0]
		q.transform.origin = a + (b - a) * minf(r[1] + 0.02, 1.0)
		q.motion = Vector3.ZERO
		var info: Dictionary = _space().get_rest_info(q)
		if r[0] < 0.001:
			# started flush with the rock: ease off it, so moving away is never "blocked"
			q.transform.origin = a
			var start: Dictionary = _space().get_rest_info(q)
			var out: Vector3 = start["normal"] if not start.is_empty() else (b - a).normalized()
			if attempt < 2 and out.dot(b - a) > 0.0:
				a += out * 0.006
				continue
		var n: Vector3 = info["normal"] if not info.is_empty() else -(b - a).normalized()
		return [at + n * 0.002, true, n]
	return [a, true, -(b - a).normalized()]


func _near_rock(extra: float) -> bool:
	return _touches(pos, extra)


func _touches(p: Vector3, extra: float) -> bool:
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = RADIUS + extra
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.collision_mask = 1
	q.transform.origin = p
	return not _space().get_rest_info(q).is_empty()


func solve(dt: float) -> void:
	var to: Vector3 = target()
	hand_vel = hand_vel.lerp((to - _last_target) / dt, 0.4)
	_last_target = to
	push = Vector3.ZERO
	_touch_cool -= dt
	var was: bool = touching or grabbed

	if grabbed:
		if not grip or pos.distance_to(to) > BREAK_DIST * 1.6 or not _near_rock(GRAB_REACH + 0.08):
			grabbed = false
		else:
			push = pos - to
			return
	if touching:
		var off: Vector3 = to - pos
		# keep holding while your real hand is still in, or right against, the rock
		var way: Array = _sweep(pos, to)
		var blocked: bool = way[1] and (way[0] as Vector3).distance_to(pos) < 0.05
		if off.length() < BREAK_DIST and (blocked or (off.length() < 0.16 and _touches(to, STICK))):
			var along: Vector3 = off - normal * off.dot(normal)
			var slide: Vector3 = along * Game.t("slip")
			if slide.length() > 0.0005:
				pos = _sweep(pos, pos + slide)[0]
			push = pos - to
		else:
			touching = false
	if not touching:
		if pos.distance_to(to) > BREAK_DIST:
			pos = player.head_pos() + Vector3.DOWN * 0.15
		var r: Array = _sweep(pos, to)
		pos = r[0]
		if r[1]:
			touching = true
			normal = r[2]
			push = pos - to
	if grip and held == null and (touching or (grip_edge and _near_rock(GRAB_REACH))):
		grabbed = true
		touching = false
		push = pos - to
		Sfx.play("grab", pos, -4.0)
		buzz(0.5, 0.05)
	elif touching and not was and _touch_cool <= 0.0:
		_touch_cool = 0.12
		var hard: float = clampf(hand_vel.length() / 4.0, 0.1, 1.0)
		Sfx.play("tap", pos, linear_to_db(hard) - 3.0)
		buzz(0.15 + 0.5 * hard, 0.03)


func buzz(amp: float, secs: float) -> void:
	ctrl.trigger_haptic_pulse("haptic", 0.0, amp, secs, 0.0)


func handle_items() -> void:
	if held != null and not is_instance_valid(held):
		held = null
	if grip_edge and held == null and not grabbed:
		var it: Loose = Loose.nearest(get_tree(), pos, 0.2)
		if it != null and not it.in_hand:
			held = it
			it.take()
			buzz(0.4, 0.04)
	if trigger_edge:
		var it2: Loose = held if held != null else Loose.nearest(get_tree(), pos, 0.38)
		if it2 != null and (it2 == held or not it2.in_hand):
			if Game.pocket(it2.id):
				held = null
				it2.collect()
				Sfx.play("pocket", pos)
				buzz(0.5, 0.05)
			else:
				Sfx.play("no", pos)
	if held != null:
		held.global_position = pos + ctrl.global_basis.orthonormalized() * Vector3(0, -0.02, -0.08)
		if not grip:
			held.let_go((hand_vel + player.velocity).limit_length(12.0))
			held = null


func toggle_pick() -> void:
	if Game.level("pick") == 0:
		Sfx.play("no", pos)
		Game.toast.emit("Buy a pickaxe first")
		return
	pick_out = not pick_out
	Sfx.play("click", pos)
	buzz(0.3, 0.04)


## Pickaxe hits count when the tip is moving fast enough and is close to an ore.
func swing(dt: float) -> void:
	_hit_cool -= dt
	_tink_cool -= dt
	if Game.level("pick") != _pick_level:
		_rebuild_pick()
	_pick.visible = pick_out and held == null
	if not _pick.visible:
		return
	for i: int in 2:
		var tip: Vector3 = _pick.global_transform * Vector3(0, 0.27 if i == 0 else -0.27, -0.46)
		var v: Vector3 = (tip - _tips[i]) / dt - (player.velocity as Vector3)
		_tips[i] = tip
		if v.length() < 1.8 or v.length() > 60.0 or _hit_cool > 0.0:
			continue
		var ore: Ore = Ore.touching(get_tree(), tip)
		if ore != null:
			_hit_cool = 0.22
			ore.hit(clampf(v.length() / 3.0, 0.7, 1.5), tip)
			buzz(0.9, 0.08)
		elif _tink_cool <= 0.0:
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(pos, tip, 1)
			if not _space().intersect_ray(q).is_empty():
				_tink_cool = 0.3
				Sfx.play("tink", tip, -6.0)
				buzz(0.4, 0.04)


func _process(_dt: float) -> void:
	if player == null:
		return
	global_position = pos if (touching or grabbed) else target().lerp(pos, 0.0 if pos.distance_to(target()) < 0.15 else 1.0)
	global_basis = ctrl.global_basis.orthonormalized()


func _build_paw() -> Node3D:
	var m: MeshLib = MeshLib.new()
	var fur: Color = MeshLib.matte(Color(0.47, 0.32, 0.23))
	var pink: Color = MeshLib.matte(Color(0.95, 0.62, 0.62))
	var claw: Color = MeshLib.matte(Color(0.98, 0.93, 0.80))
	var s: float = 1.0 if left else -1.0
	var fwd: Vector3 = Vector3(0, -0.72, -0.69)
	var side: Vector3 = fwd.cross(Vector3.RIGHT)
	var b: Basis = Basis(Vector3.RIGHT, side, -fwd)
	m.tube(-fwd * 0.17, -fwd * 0.03, 0.034, 0.045, 7, fur)
	m.blob(Transform3D(b * Basis.from_scale(Vector3(0.034, 0.066, 0.062)), Vector3.ZERO), 0.06, 4, fur)
	m.blob(Transform3D(b * Basis.from_scale(Vector3(0.018, 0.045, 0.044)), Vector3(0.021 * s, 0, 0)), 0.04, 9, pink)
	for i: int in 4:
		var k: float = (float(i) - 1.5) * 0.033
		var o: Vector3 = side * k + fwd * (0.052 - absf(k) * 0.25)
		m.blob(Transform3D(b * Basis.from_scale(Vector3(0.020, 0.018, 0.026)), o), 0.04, i, fur, 0)
		m.tube(o + fwd * 0.012, o + fwd * 0.075 + Vector3(0.012 * s, 0, 0), 0.013, 0.002, 5, claw)
	return m.node()


func _rebuild_pick() -> void:
	_pick_level = Game.level("pick")
	if _pick:
		_pick.queue_free()
	var m: MeshLib = MeshLib.new()
	var wood: Color = MeshLib.matte(Color(0.62, 0.42, 0.24))
	var heads: Array[Color] = [MeshLib.matte(Color.GRAY), MeshLib.matte(Color(0.62, 0.60, 0.58)), MeshLib.matte(Color(0.72, 0.80, 0.88)), MeshLib.glow(Color(0.55, 0.95, 0.95), 0.6)]
	var c: Color = heads[_pick_level]
	m.tube(Vector3(0, 0, 0.12), Vector3(0, 0, -0.52), 0.016, 0.019, 6, wood)
	m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.46)), Vector3(0.05, 0.10, 0.07), c.darkened(0.15))
	for s: float in [-1.0, 1.0]:
		m.tube(Vector3(0, 0.04 * s, -0.47), Vector3(0, 0.17 * s, -0.475), 0.032, 0.024, 6, c)
		m.tube(Vector3(0, 0.17 * s, -0.475), Vector3(0, 0.28 * s, -0.45), 0.024, 0.003, 6, c)
	_pick = m.node()
	add_child(_pick)
	_pick.visible = false
