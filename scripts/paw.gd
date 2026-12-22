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
var held: Loose = null               ## a stone or piece of ore in this hand
var gear: Gear = null                ## a tool or backpack in this hand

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
var _hand: HandModel
var watch: Label3D
var _say: Label3D
var fake: Dictionary = {}            ## tests and pictures can press buttons here
var _say_t: float = 0.0
var _sign: String = ""
var _sign_t: float = 0.0
var _behind: bool = false
var _spin: Vector3 = Vector3.ZERO
var _last_basis: Basis = Basis.IDENTITY


func setup(p: Node3D, c: XRController3D, is_left: bool) -> void:
	player = p
	ctrl = c
	left = is_left
	top_level = true
	_shape.radius = RADIUS
	_hand = HandModel.new()
	_hand.build(is_left)
	add_child(_hand)
	watch = _hand.watch
	_say = MeshLib.text("", 0.036, Color(1, 0.85, 0.4))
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
	if held != null or (gear != null and not gear.locked):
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
	if grip_edge and _thing_near():
		_since_grip = 9.0   # reaching for a tool or stone on a ledge takes the thing, not the ledge

	if state == GRAB:
		if grip and pos.distance_to(to) < BREAK_DIST * 1.6 and not _rock(pos, GRAB_REACH + 0.08).is_empty():
			push = pos - to
			return
		state = FREE
	if grip and _since_grip < GRAB_WINDOW and _can_grab():
		state = GRAB
		_since_grip = 9.0
		push = pos - to
		Sfx.play("grab", pos, -3.0)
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
	if gear != null and normal.y < FLOOR_Y:
		return   # the hand with a tool or backpack never catches on walls, so you can swing freely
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
		Sfx.play(player.ground_sound(pos), pos, linear_to_db(hard) - 2.0, 0.10)
		buzz(0.15 + 0.5 * hard, 0.03)


## Called when you push off: stop holding, and don't catch again straight away.
func let_go_of_rock() -> void:
	if state == TOUCH:
		state = GLIDE
		_glide_t = 0.0


func buzz(amp: float, secs: float) -> void:
	ctrl.trigger_haptic_pulse("haptic", 0.0, amp, secs, 0.0)


## Where the hand is drawn: free hands follow the controller exactly, planted ones stay on the rock.
func shown() -> Vector3:
	var to: Vector3 = target()
	return to if state == FREE and pos.distance_to(to) < 0.25 else pos


func hand_xf() -> Transform3D:
	return Transform3D(ctrl.global_basis.orthonormalized(), shown())


func palm() -> Vector3:
	return hand_xf() * Vector3(0.012 if left else -0.012, -0.03, -0.012)


func say(s: String, secs: float = 1.1) -> void:
	_say.text = s
	_say_t = secs


# --- things you hold ------------------------------------------------------

func handle_items(dt: float) -> void:
	world_vel = world_vel.lerp((pos - _last_pos) / dt, 0.4)
	_last_pos = pos
	var turned: Basis = ctrl.global_basis.orthonormalized() * _last_basis.inverse()
	_spin = _spin.lerp(turned.get_rotation_quaternion().get_axis() * turned.get_rotation_quaternion().get_angle() / dt if turned.get_rotation_quaternion().get_angle() > 0.001 else Vector3.ZERO, 0.4)
	_last_basis = ctrl.global_basis.orthonormalized()
	if held != null and not is_instance_valid(held):
		held = null
	var behind: bool = player.is_behind(pos)
	if behind and not _behind and state == FREE and speed < 4.0 and ((gear != null and gear.kind == "bag") or (gear == null and held == null and Game.worn != null)):
		buzz(0.25, 0.03)   # a little tick: your backpack is right here
	_behind = behind
	if gear != null and not gear.locked and not grip:
		_let_go_of_gear()
	if grip_edge and held == null and gear == null and state != GRAB:
		_pick_up()
	if trigger_edge:
		if gear != null and gear.kind in ["boom", "hook", "drill"]:
			gear.use_start()
		elif gear == null or gear.kind != "bag":
			_pocket()
	elif gear != null and not trigger and gear.kind == "hook":
		gear.use_end()
	if held != null and not grip:
		_let_go_of_stone()


func _thing_near() -> bool:
	if held != null or gear != null:
		return false
	if _bag_behind():
		return true
	var g: Gear = Gear.nearest(get_tree(), palm(), 0.16)
	return g != null or Loose.nearest(get_tree(), palm(), 0.20) != null


## Is this hand reaching for the backpack? Not while you hang on a wall, and not if there is rock to hold on to right there.
func _bag_behind() -> bool:
	return Game.worn != null and player.is_behind(pos) and other.state != GRAB and (player.is_behind(pos, 0.15) or _rock(pos, GRAB_REACH).is_empty())


## Grip picks up whatever is closest: your backpack over your shoulder, a tool, or a stone.
func _pick_up() -> void:
	if speed > 3.5:
		return
	if _bag_behind():
		Game.worn.hold(self, false)
		return
	var it: Loose = Loose.nearest(get_tree(), palm(), 0.20)
	var g: Gear = Gear.nearest(get_tree(), palm(), 0.16)
	if g != null and g.state == Gear.HAND and g.paw == self:
		g = null
	if it != null and not it.in_hand and (g == null or it.global_position.distance_to(palm()) < g.dist(palm()) + 0.06):
		held = it
		it.take()
		# keep the exact angle you picked it up at; only its position snaps into your palm
		_held_xf = hand_xf().affine_inverse() * it.global_transform
		Sfx.play("grab_stone", pos, -5.0)
		buzz(0.4, 0.04)
	elif g != null:
		g.hold(self, false)


func _let_go_of_gear() -> void:
	var g: Gear = gear
	if g.kind == "bag" and _behind and Game.worn == null:
		g.to_back()
		buzz(0.6, 0.08)
		return
	if g.kind != "bag" and world_vel.length() < 2.0:   # letting go of a tool at your hip hangs it there
		for i: int in 2:
			if player.belt(i) == null and player.belt_pos(i).distance_to(pos) < 0.17:
				g.to_belt(i)
				buzz(0.4, 0.05)
				return
	g.drop(world_vel.limit_length(14.0) * 1.05, _spin.limit_length(18.0))
	if world_vel.length() > 3.0:
		Sfx.play("whoosh", pos, -8.0)


func _let_go_of_stone() -> void:
	var into: Gear = Gear.bag_near(get_tree(), held.global_position, 0.26, self)
	if into == null and _behind and Game.worn != null:   # dropped over your shoulder
		into = Game.worn
	if into != null and world_vel.length() < 3.5 and into.put_in(held.id, held.count) == 0:
		held.collect()
		Sfx.play("pocket", pos, -2.0)
		buzz(0.5, 0.05)
	else:
		held.let_go(world_vel.limit_length(14.0))
	held = null


## Trigger: straight into your backpack.
func _pocket() -> void:
	var it: Loose = held if held != null else Loose.nearest(get_tree(), palm(), 0.38)
	if it == null or (it != held and it.in_hand):
		return
	_sign_t = -0.6
	var into: Gear = Game.worn
	if into == null and other != null and other.gear != null and other.gear.kind == "bag":
		into = other.gear
	if into == null:
		into = Gear.bag_near(get_tree(), pos, 0.9)
	if into == null:
		say("No backpack!")
		Sfx.play("no", pos, -4.0)
		buzz(0.8, 0.12)
	elif into.put_in(it.id, it.count) == 0:
		held = null
		it.collect()
		Sfx.play("pocket", pos, -2.0)
		buzz(0.5, 0.05)
		if into.room() == 0:
			say("Full!")
	else:
		into.full_bounce()
		say("Full!")
		Sfx.play("no", pos, -4.0)
		buzz(0.8, 0.12)


## Everything in the hand follows it. Runs after your body has moved, so nothing lags behind.
func carry(dt: float) -> void:
	if held != null and is_instance_valid(held):
		var goal: Vector3 = Vector3(0.05 if left else -0.05, -0.035, -0.012)
		_held_xf.origin = _held_xf.origin.lerp(goal, 1.0 - exp(-25.0 * dt))
		held.global_transform = hand_xf() * _held_xf


## A or X: puts the tool in this hand on your belt, or takes one out. A tool taken out this way stays in your hand by itself.
func quick() -> void:
	if gear != null:
		if gear.kind == "bag":
			if Game.worn == null:
				gear.to_back()
				buzz(0.6, 0.08)
			else:
				Sfx.play("no", pos, -6.0)
			return
		var s: int = 0 if left else 1
		for i: int in [s, 1 - s]:
			if player.belt(i) == null:
				gear.to_belt(i)
				buzz(0.4, 0.05)
				return
		say("Belt is full!")
		Sfx.play("no", pos, -6.0)
		return
	if held != null:
		return
	var from: Gear = player.belt(0 if left else 1)
	if from == null:
		from = player.belt(1 if left else 0)
	if from == null and other.gear != null and other.gear.kind != "bag":
		from = other.gear   # hand it over
	if from == null:
		Sfx.play("no", pos, -8.0)
		return
	from.hold(self, true)


## Pickaxe hits count when the tip is moving fast enough and is close to an ore.
func swing(dt: float) -> void:
	_hit_cool -= dt
	_tink_cool -= dt
	if gear == null or gear.kind != "pick":
		return
	for i: int in 2:
		var tip: Vector3 = gear.global_transform * Vector3(0, 0.27 if i == 0 else -0.27, -0.44)
		var v: Vector3 = (tip - _tips[i]) / dt - (player.velocity as Vector3)
		_tips[i] = tip
		if v.length() < 1.8 or v.length() > 60.0 or _hit_cool > 0.0:
			continue
		var ore: Ore = Ore.touching(get_tree(), tip)
		if ore != null:
			_hit_cool = 0.20
			ore.hit(float(gear.info["damage"]) * clampf(v.length() / 4.5, 0.85, 1.05), int(gear.info["tier"]), tip)
			buzz(1.0, 0.09)
		elif _tink_cool <= 0.0:
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(pos, tip, 1)
			var h: Dictionary = _space().intersect_ray(q)
			if not h.is_empty():
				_tink_cool = 0.28
				Sfx.play("tink", tip, -5.0)
				MeshLib.burst(get_tree().current_scene, h["position"], h["normal"], 4, Color(0.62, 0.56, 0.52), 0.018, 2.2, 8.0, 0.4)
				buzz(0.45, 0.04)


# --- looks ------------------------------------------------------------------

func _process(dt: float) -> void:
	if player == null:
		return
	global_position = shown()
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
	if gear != null or held != null:
		var k: float = 0.86 if gear != null and gear.kind != "boom" else 0.52
		want = [0.6, maxf(0.30 + 0.6 * t if gear != null and gear.kind in ["hook", "drill"] else k, t * 0.95), k]
	elif state == GRAB:
		want = [0.25, 0.5, 0.5]
	elif state == TOUCH:
		want = [0.0, 0.04, 0.04]
	_hand.pose(want, dt)

	# hold a sign for a moment and the hand says it
	var now: String = ""
	if state == FREE and held == null and gear == null:
		if thumb_up and (global_basis * HandModel.SIDE).y > 0.55:
			now = "Done!"
		elif ok_sign:
			now = "OK!"
	_sign_t = _sign_t + dt if now != "" and now == _sign else minf(_sign_t, 0.0)
	_sign = now
	if _sign_t > 0.35 and _sign_t < 50.0:
		_sign_t = 99.0
		say(now)
		Sfx.play("done" if now == "Done!" else "ok", pos, -6.0)
		buzz(0.3, 0.05)
	_say_t -= dt
	_say.visible = _say_t > 0.0
	_say.global_position = global_position + Vector3.UP * (0.15 + 0.05 * (1.1 - maxf(_say_t, 0.0)))
