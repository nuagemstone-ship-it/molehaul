class_name Paw
extends Node3D
## One hand: works out what it touches and how that pushes your body.
##   FREE   in the air
##   TOUCH  planted on rock: your body moves opposite to your hand
##   GRAB   holding on with grip
##   GLIDE  just pushed off: brushes over rock without catching on it

enum { FREE, TOUCH, GRAB, GLIDE }

const RADIUS: float = 0.075
const STICK: float = 0.012        ## lift off this far and the paw lets go
const GRAB_REACH: float = 0.09    ## extra reach when squeezing grip
const GRAB_WINDOW: float = 0.22   ## squeeze this long before touching and it still catches
const BREAK_DIST: float = 0.65    ## paw lets go if your hand gets this far away
const FLOOR_Y: float = 0.65       ## surfaces flatter than this count as ground

var player: Node3D
var ctrl: XRController3D
var other: Paw
var left: bool = false

# filled in by the player (or by tests)
var grip: bool = false
var trigger: bool = false
var grip_edge: bool = false
var trigger_edge: bool = false

var state: int = FREE
var pos: Vector3 = Vector3.ZERO      ## where the paw really is
var normal: Vector3 = Vector3.UP
var push: Vector3 = Vector3.ZERO     ## how far this paw wants to move the body
var speed: float = 0.0               ## how fast you are moving this hand, m/s
var hand_vel: Vector3 = Vector3.ZERO ## the hand's movement relative to your body
var held: Loose = null
var bag: Pouch = null            ## the mining pouch, when this hand holds it
var pick_out: bool = false

var touching: bool:
	get: return state == TOUCH
var grabbed: bool:
	get: return state == GRAB

var _last_local: Vector3 = Vector3.ZERO
var _last_pos: Vector3 = Vector3.ZERO
var world_vel: Vector3 = Vector3.ZERO
var _sag: float = 0.0
var _glide_t: float = 0.0
var _since_grip: float = 9.0
var _held_xf: Transform3D = Transform3D.IDENTITY
var _tips: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _hit_cool: float = 0.0
var _tink_cool: float = 0.0
var _touch_cool: float = 0.0
var _shape: SphereShape3D = SphereShape3D.new()
var _pick: Node3D
var _pick_xf: Transform3D = Transform3D.IDENTITY
var _pick_level: int = -1
var _hand: HandModel
var _say: Label3D
var fake: Dictionary = {}            ## tests and pictures can press buttons here
var _say_t: float = 0.0
var _sign: String = ""
var _sign_t: float = 0.0


func setup(p: Node3D, c: XRController3D, is_left: bool) -> void:
	player = p
	ctrl = c
	left = is_left
	top_level = true
	_shape.radius = RADIUS
	_hand = HandModel.new()
	_hand.build(is_left)
	add_child(_hand)
	_say = MeshLib.text("", 0.03, Color(1, 0.85, 0.4))
	_say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_say.no_depth_test = true
	_say.visible = false
	add_child(_say)
	reset()


func target() -> Vector3:
	var chest: Vector3 = player.head_pos() + Vector3.DOWN * 0.22
	var off: Vector3 = (ctrl.global_position - chest) * Game.t("arm")
	return chest + off.limit_length(1.25)


func reset() -> void:
	state = FREE
	push = Vector3.ZERO
	pos = target()
	_last_local = pos - player.head_pos()
	if is_inside_tree() and player.is_inside_tree():
		pos = _sweep(player.head_pos() + Vector3.DOWN * 0.1, pos)[0]   # never start behind a wall
	_last_pos = pos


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


## The rock within reach of p, or an empty dictionary.
func _rock(p: Vector3, extra: float) -> Dictionary:
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = RADIUS + extra
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.collision_mask = 1
	q.transform.origin = p
	return _space().get_rest_info(q)


## You can grip walls, roofs and ledges, but not the ground you stand on.
func _can_grab() -> bool:
	if held != null or bag != null:
		return false
	var r: Dictionary = _rock(pos, GRAB_REACH)
	if r.is_empty():
		return false
	var n: Vector3 = r["normal"]
	return n.y < FLOOR_Y or pos.y > player.head_pos().y - 0.40


func solve(dt: float) -> void:
	var to: Vector3 = target()
	var local: Vector3 = to - player.head_pos()
	hand_vel = hand_vel.lerp((local - _last_local) / dt, 0.5)
	_last_local = local
	speed = hand_vel.length()
	push = Vector3.ZERO
	_touch_cool -= dt
	_glide_t += dt
	_since_grip = 0.0 if grip_edge else _since_grip + dt

	if state == GRAB:
		if grip and pos.distance_to(to) < BREAK_DIST * 1.6 and not _rock(pos, GRAB_REACH + 0.08).is_empty():
			push = pos - to
			return
		state = FREE
	if grip and _since_grip < GRAB_WINDOW and _can_grab():
		state = GRAB
		_since_grip = 9.0
		push = pos - to
		Sfx.play("grab", pos, -4.0)
		buzz(0.5, 0.05)
		return

	if state == TOUCH:
		var off: Vector3 = to - pos
		var way: Array = _sweep(pos, to)
		var blocked: bool = way[1] and (way[0] as Vector3).distance_to(pos) < 0.05
		if off.length() < BREAK_DIST and (blocked or (off.length() < 0.16 and not _rock(to, STICK).is_empty())):
			if normal.y < FLOOR_Y:   # a bare paw can push off a wall, but slides down if you just lean on it
				_sag = minf(_sag + 16.0 * dt, 6.0)
				if _sag > 1.0:
					pos = _sweep(pos, pos + Vector3.DOWN * (_sag - 1.0) * dt)[0]
			push = pos - to
			return
		state = FREE

	if pos.distance_to(to) > BREAK_DIST:
		pos = player.head_pos() + Vector3.DOWN * 0.15
	var r: Array = _sweep(pos, to)
	pos = r[0]
	if not r[1]:
		if state == GLIDE and _glide_t > 0.05 and _rock(pos, 0.03).is_empty():
			state = FREE
		return
	normal = r[2]
	if (pick_out or bag != null) and normal.y < FLOOR_Y:
		return   # the hand with the pickaxe or pouch never catches on walls, so you can swing freely
	if state == GLIDE:
		# still brushing along after a push: only catch again if you clearly push again
		if _glide_t < 0.10 or hand_vel.dot(-normal) < 0.9:
			var rest: Vector3 = to - pos
			pos = _sweep(pos, pos + rest - normal * rest.dot(normal))[0]
			push = normal * maxf(0.0, (pos - to).dot(normal))
			return
	state = TOUCH
	_sag = 0.0
	push = pos - to
	if _touch_cool <= 0.0:
		_touch_cool = 0.12
		var hard: float = clampf(speed / 4.0, 0.1, 1.0)
		Sfx.play("tap", pos, linear_to_db(hard) - 3.0)
		buzz(0.15 + 0.5 * hard, 0.03)


## Called when you push off: stop holding, and don't catch again straight away.
func let_go_of_rock() -> void:
	if state == TOUCH:
		state = GLIDE
		_glide_t = 0.0


func buzz(amp: float, secs: float) -> void:
	ctrl.trigger_haptic_pulse("haptic", 0.0, amp, secs, 0.0)


func hand_xf() -> Transform3D:
	return Transform3D(ctrl.global_basis.orthonormalized(), pos)


func palm() -> Vector3:
	return hand_xf() * Vector3(0.012 if left else -0.012, -0.03, -0.012)


# --- things you hold ------------------------------------------------------

func handle_items(dt: float) -> void:
	world_vel = world_vel.lerp((pos - _last_pos) / dt, 0.4)
	_last_pos = pos
	if held != null and not is_instance_valid(held):
		held = null
	if bag != null and not grip:
		bag.let_go()
		bag = null
	if grip_edge and held == null and bag == null and state != GRAB:
		if other != null and other.pick_out and not pick_out and other.handle_dist(palm()) < 0.13:
			_take_pick_from(other)
		else:
			var it: Loose = Loose.nearest(get_tree(), palm(), 0.2)
			if it != null and not it.in_hand:
				held = it
				it.take()
				# keep the exact angle you picked it up at; only its position snaps into your palm
				_held_xf = hand_xf().affine_inverse() * it.global_transform
				Sfx.play("click", pos, -6.0)
				buzz(0.4, 0.04)
			elif not pick_out and player.pouch.can_grab(palm()) and speed < 2.5:
				bag = player.pouch
				bag.grab(self)
	if trigger_edge and bag == null:
		var it2: Loose = held if held != null else Loose.nearest(get_tree(), pos, 0.38)
		if it2 != null and (it2 == held or not it2.in_hand):
			_sign_t = -0.6
			if Game.pocket(it2.id):
				held = null
				it2.collect()
				player.pouch.added()
				Sfx.play("pocket", pos)
				buzz(0.5, 0.05)
			else:
				player.pouch.bounce_full()
				buzz(0.8, 0.12)
	if held != null:
		var goal: Vector3 = Vector3(0.05 if left else -0.05, -0.035, -0.012)
		_held_xf.origin = _held_xf.origin.lerp(goal, 1.0 - exp(-25.0 * dt))
		held.global_transform = hand_xf() * _held_xf
		if not grip:
			# letting go right over the pouch drops it in
			if held.global_position.distance_to(player.pouch.mouth()) < 0.17 * player.pouch.size() and world_vel.length() < 2.5 and Game.pocket(held.id):
				held.collect()
				player.pouch.added()
				Sfx.play("pocket", pos)
			else:
				held.let_go(world_vel.limit_length(14.0))
			held = null


func toggle_pick() -> void:
	if Game.level("pick") == 0:
		Sfx.play("no", pos)
		return
	if bag != null:
		return
	pick_out = not pick_out
	_pick_xf = Transform3D.IDENTITY
	Sfx.play("click", pos)
	buzz(0.3, 0.04)


## How far p is from this hand's pickaxe handle.
func handle_dist(p: Vector3) -> float:
	if _pick == null or not pick_out:
		return 9.0
	var l: Vector3 = _pick.global_transform.affine_inverse() * p
	return Vector3(l.x, l.y, l.z - clampf(l.z, -0.42, 0.12)).length()


## Passing the pickaxe to the other hand keeps the angle you grab it at.
func _take_pick_from(o: Paw) -> void:
	var xf: Transform3D = o._pick.global_transform
	var along: float = clampf((xf.affine_inverse() * palm()).z, -0.36, 0.10)
	xf.origin += palm() - xf * Vector3(0, 0, along)   # slide the handle into the palm
	_pick_xf = hand_xf().affine_inverse() * xf
	o.pick_out = false
	pick_out = true
	Sfx.play("click", pos)
	buzz(0.5, 0.05)


## Pickaxe hits count when the tip is moving fast enough and is close to an ore.
func swing(dt: float) -> void:
	_hit_cool -= dt
	_tink_cool -= dt
	if Game.level("pick") != _pick_level:
		_rebuild_pick()
	_pick.visible = pick_out and held == null
	if not _pick.visible:
		return
	_pick.transform = _pick_xf
	var world: Transform3D = hand_xf() * _pick_xf
	for i: int in 2:
		var tip: Vector3 = world * Vector3(0, 0.27 if i == 0 else -0.27, -0.46)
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


# --- looks ------------------------------------------------------------------

func _process(dt: float) -> void:
	if player == null:
		return
	var to: Vector3 = target()
	global_position = to if state == FREE and pos.distance_to(to) < 0.15 else pos
	global_basis = ctrl.global_basis.orthonormalized()
	_fingers(dt)


func _fingers(dt: float) -> void:
	var g: float = fake.get("grip", ctrl.get_float("grip"))
	var t: float = fake.get("trigger", ctrl.get_float("trigger"))
	var t_near: bool = ctrl.is_button_pressed("trigger_touch") or t > 0.05
	var th_near: bool = fake.has("thumb") or ctrl.is_button_pressed("ax_touch") or ctrl.is_button_pressed("by_touch") or ctrl.is_button_pressed("primary_touch")
	var want: Array[float] = [0.55 if th_near else 0.0, maxf(0.22 if t_near else 0.0, t), g]
	var thumb_up: bool = not th_near and g > 0.7 and t > 0.6
	var ok_sign: bool = t > 0.7 and g < 0.2
	if ok_sign:
		want = [0.80, 0.62, 0.0]   # pointer meets thumb, the other stays up
	if pick_out or held != null or bag != null:
		var k: float = 0.86 if pick_out else 0.52
		want = [0.6, maxf(k, t * 0.95), k]
	elif state == GRAB:
		want = [0.25, 0.5, 0.5]
	elif state == TOUCH:
		want = [0.0, 0.04, 0.04]
	_hand.pose(want, dt)

	# hold a sign for a moment and the hand says it
	var now: String = ""
	if state == FREE and held == null and bag == null and not pick_out:
		if thumb_up and (global_basis * HandModel.SIDE).y > 0.55:
			now = "Done!"
		elif ok_sign:
			now = "OK!"
	_sign_t = _sign_t + dt if now != "" and now == _sign else minf(_sign_t, 0.0)
	_sign = now
	if _sign_t > 0.35 and _sign_t < 50.0:
		_sign_t = 99.0
		_say.text = now
		_say_t = 1.1
		Sfx.play("coin" if now == "Done!" else "pocket", pos, -8.0)
		buzz(0.3, 0.05)
	_say_t -= dt
	_say.visible = _say_t > 0.0
	_say.global_position = global_position + Vector3.UP * (0.15 + 0.05 * (1.1 - maxf(_say_t, 0.0)))


func _rebuild_pick() -> void:
	_pick_level = Game.level("pick")
	if _pick:
		_pick.queue_free()
	var m: MeshLib = MeshLib.new()
	var wood: Color = MeshLib.matte(Color(0.62, 0.42, 0.24))
	var heads: Array[Color] = [MeshLib.matte(Color.GRAY), MeshLib.matte(Color(0.60, 0.56, 0.54)), MeshLib.matte(Color(0.68, 0.76, 0.86)), MeshLib.glow(Color(0.50, 0.95, 0.95), 0.4), MeshLib.glow(Color(1.0, 0.52, 0.88), 0.6)]
	var c: Color = heads[_pick_level]
	m.tube(Vector3(0, 0, 0.12), Vector3(0, 0, -0.52), 0.016, 0.019, 7, wood)
	for i: int in 4:   # leather grip
		m.tube(Vector3(0, 0, 0.10 - 0.035 * i), Vector3(0, 0, 0.078 - 0.035 * i), 0.0205, 0.0205, 7, MeshLib.matte(Color(0.36, 0.22, 0.17)))
	m.gloss([0.0, 0.1, 1.0, 1.0, 1.0][_pick_level])
	m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.46)), Vector3(0.055, 0.11, 0.075), c.darkened(0.2))
	for s: float in [-1.0, 1.0]:
		m.tube(Vector3(0, 0.04 * s, -0.47), Vector3(0, 0.17 * s, -0.475), 0.034, 0.025, 6, c)
		m.tube(Vector3(0, 0.17 * s, -0.475), Vector3(0, 0.29 * s, -0.445), 0.025, 0.003, 6, c.lightened(0.08))
	if _pick_level >= 3:
		for s: float in [-1.0, 1.0]:
			m.crystal(Vector3(0.02 * s, 0, -0.50), Vector3(0.3 * s, 0, -1), 0.11, 0.022, c.lightened(0.2))
	m.ink(0.0035)
	_pick = m.node()
	add_child(_pick)
	_pick.visible = false
