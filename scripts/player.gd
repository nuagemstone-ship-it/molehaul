class_name Player
extends Node3D
## The body: moved by the paws, by momentum, and by you really walking about.

const PUSH_MEMORY: float = 0.18   ## a push counts for this long, so you don't need perfect timing
const PUSH_MIN: float = 1.1       ## slower than this just moves you, without launching
const HOME_HOLD: float = 1.2

var origin: XROrigin3D
var cam: XRCamera3D
var body: CharacterBody3D
var paws: Array[Paw] = []
var lamp: SpotLight3D
var velocity: Vector3 = Vector3.ZERO
var on_ground: bool = false
var spawn: Vector3 = Vector3(0, -2.0, 2.5)
var flat: bool = false      ## true = no headset, keyboard and mouse
var frozen: bool = false    ## true = pictures: nothing moves
var scripted: bool = false  ## true = tests drive the paws

var _hist: Array[Vector3] = []   # body speed on each recent tick of a push
var _contact: bool = false
var _contact_t: float = 0.0
var _grab_launch: bool = false
var _travel: Vector3 = Vector3.ZERO  # how far this push has moved you
var _carry: Vector3 = Vector3.ZERO  # speed you had when your hand came down
var _turn_ready: bool = true
var _home_t: float = 0.0
var _fade: MeshInstance3D
var _fade_mat: StandardMaterial3D
var _fade_a: float = 1.0
var pouch: Pouch
var world: World
var in_water: bool = false
var _powered: bool = false          # true while sliding on speed your hands made
var _wind: float = 0.0
var _magnet_t: float = 0.0
var _splash_t: float = 0.0
var _leaf: Node3D
var gliding: bool = false
var _hud: Label
var _pitch: float = 0.0
var _swing_t: float = 0.0
var _flat_pick: Node3D


func _ready() -> void:
	origin = XROrigin3D.new()
	add_child(origin)
	cam = XRCamera3D.new()
	cam.near = 0.04
	cam.far = 90.0
	origin.add_child(cam)
	cam.position = Vector3(0, 1.6, 0)
	body = CharacterBody3D.new()
	body.top_level = true
	body.collision_layer = 4
	body.collision_mask = 1
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.2
	cap.height = 0.72
	cs.shape = cap
	cs.position.y = -0.2
	body.add_child(cs)
	add_child(body)
	for l: bool in [true, false]:
		var c: XRController3D = XRController3D.new()
		c.tracker = &"left_hand" if l else &"right_hand"
		c.pose = &"grip"
		origin.add_child(c)
		c.position = Vector3(-0.25 if l else 0.25, 1.1, -0.3)
		c.button_pressed.connect(_on_button.bind(0 if l else 1))
		var p: Paw = Paw.new()
		add_child(p)
		p.setup(self, c, l)
		paws.append(p)
	paws[0].other = paws[1]
	paws[1].other = paws[0]
	lamp = SpotLight3D.new()
	lamp.spot_angle = 52.0
	lamp.spot_attenuation = 0.8
	lamp.light_color = Color(1.0, 0.94, 0.82)
	cam.add_child(lamp)
	pouch = Pouch.new()
	add_child(pouch)
	pouch.setup(self)
	_build_fade()
	_build_leaf()
	Game.changed.connect(_refresh)
	_refresh()
	teleport(spawn)


func head_pos() -> Vector3:
	return cam.global_position


func teleport(p: Vector3) -> void:
	origin.global_position += p - cam.global_position
	body.global_position = p
	velocity = Vector3.ZERO
	_hist.clear()
	_contact = false
	for w: Paw in paws:
		w.reset()


func go_home() -> void:
	_fade_a = 1.0
	Sfx.play("whoosh", spawn)
	teleport(spawn)


func enter_flat() -> void:
	flat = true
	for p: Paw in paws:
		p.visible = false
	pouch.visible = false
	_hud = Label.new()
	_hud.position = Vector2(18, 14)
	_hud.add_theme_font_size_override("font_size", 20)
	_hud.add_theme_constant_override("outline_size", 6)
	_hud.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.08))
	add_child(_hud)
	var dot: Label = Label.new()
	dot.text = "+"
	dot.set_anchors_preset(Control.PRESET_CENTER)
	add_child(dot)
	_refresh()


## Runs once per picture the headset shows, so what you see never stutters against your hands.
func _process(dt: float) -> void:
	_fade_a = maxf(0.0, _fade_a - dt * 2.0)
	_fade.visible = _fade_a > 0.01
	_fade_mat.albedo_color.a = clampf(_fade_a, 0.0, 1.0)
	if frozen:
		return
	dt = minf(dt, 0.05)
	if flat:
		_flat_move(dt)
	else:
		_vr_move(dt)
	pouch.step(dt)
	_magnet(dt)
	_late(dt)
	if body.global_position.y < -95.0:
		go_home()


# --- VR ---------------------------------------------------------------

func _vr_move(dt: float) -> void:
	if not scripted:
		_read_input(dt)
	# your head moved in the real room: the body follows, or rock pushes you back
	var want: Vector3 = cam.global_position - body.global_position
	if want.length() > 2.0:
		body.global_position = cam.global_position - want.limit_length(0.01)
		want = Vector3.ZERO
	var moved: Vector3 = _slide(want, false)
	origin.global_position += moved - want

	var grabs: Array[Paw] = []
	var plants: Array[Paw] = []
	var lift: Vector3 = Vector3.ZERO
	for p: Paw in paws:
		p.solve(dt)
		p.handle_items(dt)
		if p.state == Paw.GRAB:
			grabs.append(p)
		elif p.state == Paw.TOUCH:
			plants.append(p)
		elif p.state == Paw.GLIDE:
			lift += p.push
	# a hand that is only resting on the ground must not hold back the one that pushes
	if plants.size() == 2 and grabs.is_empty():
		if plants[0].speed > 0.5 and plants[1].speed < plants[0].speed * 0.4:
			plants.remove_at(1)
		elif plants[1].speed > 0.5 and plants[0].speed < plants[1].speed * 0.4:
			plants.remove_at(0)
	var use: Array[Paw] = grabs if not grabs.is_empty() else plants

	if not use.is_empty():
		if not _contact:
			_contact = true
			_contact_t = 0.0
			_carry = velocity
			_travel = Vector3.ZERO
			_hist.clear()
		_contact_t += dt
		_grab_launch = not grabs.is_empty()
		var total: Vector3 = Vector3.ZERO
		for p: Paw in use:
			total += p.push
		var step: Vector3 = _slide((total / use.size() * (1.0 if not grabs.is_empty() else Game.t("push"))).limit_length(0.4), false)
		origin.global_position += step
		if _contact_t > dt * 2.5:   # the first moment only cancels your landing speed
			_hist.append(step / dt)
			_travel += step
		while _hist.size() > int(ceilf(PUSH_MEMORY / dt)):
			_hist.pop_front()
		velocity = Vector3.ZERO
		# snap off: your push peaked and is slowing down, so fly
		if grabs.is_empty():
			var best: Vector3 = _best_push()
			var now: float = _recent(3).length()
			if best.length() > PUSH_MIN and _travel.length() > 0.14 and now < best.length() * Game.t("snap"):
				_launch(best)
				for p: Paw in paws:
					p.let_go_of_rock()
	else:
		if _contact:
			_launch(_best_push())
		if on_ground and not _powered and lift.length() < 0.001 and velocity.length() < 0.01 and body.move_and_collide(Vector3.DOWN * 0.03, true, 0.002) != null:
			velocity = Vector3.ZERO   # sitting still: really still, even on a slope
		else:
			_fly(dt)
			origin.global_position += _slide(velocity * dt + lift, true)
	for p: Paw in paws:
		p.swing(dt)
		p.grip_edge = false
		p.trigger_edge = false


## Everything that happens while no hand is holding you.
func _fly(dt: float) -> void:
	var before: float = Vector2(velocity.x, velocity.z).length()
	var level: float = world.water_level(body.global_position) if world else -INF
	var deep: float = clampf((level - (body.global_position.y - 0.42)) / 0.50, 0.0, 1.0)
	if (deep > 0.25) != in_water:
		in_water = deep > 0.25
		if absf(velocity.y) > 1.2 and _splash_t <= 0.0:
			_splash_t = 0.5
			var at: Vector3 = Vector3(body.global_position.x, level, body.global_position.z)
			Sfx.play("splash", at, clampf(absf(velocity.y) - 6.0, -8.0, 2.0))
			MeshLib.burst(get_parent(), at, Vector3.UP, 18, Color(0.80, 0.97, 1.0), 0.05, 1.5 + absf(velocity.y) * 0.45, 9.0, 0.8)
	_splash_t -= dt
	gliding = false
	velocity.y -= Game.t("gravity") * dt * (1.0 - 1.55 * deep)
	if deep > 0.0:
		velocity *= exp(-1.7 * deep * dt)
		for p: Paw in paws:   # swim: pull the water back and you go forward
			if p.pos.y < level and p.state != Paw.GRAB and p.speed > 0.4:
				velocity += -p.hand_vel.limit_length(4.0) * minf(p.speed, 2.5) * 1.9 * dt
				if p.speed > 1.5 and _splash_t <= 0.0:
					_splash_t = 0.45
					Sfx.play("paddle", p.pos, -5.0)
		velocity = velocity.limit_length(5.5 if deep > 0.6 else 22.0)
	elif not on_ground:
		_steer(dt)
	if on_ground:
		var f: float = exp(-Game.t("friction") * dt)
		velocity.x *= f
		velocity.z *= f
		var now: float = Vector2(velocity.x, velocity.z).length()
		if now > before and now > 0.001:   # a slope never speeds you up, only your hands do
			velocity.x *= before / now
			velocity.z *= before / now
	velocity = velocity.limit_length(22.0)


## In the air your path bends gently towards where you look. It never adds speed.
func _steer(dt: float) -> void:
	var look: Vector3 = -cam.global_basis.z
	look.y = 0.0
	var flat_v: Vector3 = Vector3(velocity.x, 0, velocity.z)
	var speed: float = flat_v.length()
	if look.length() < 0.3:
		return
	look = look.normalized()
	var l: Paw = paws[0]
	var r: Paw = paws[1]
	var wide: bool = Vector2(l.pos.x - r.pos.x, l.pos.z - r.pos.z).length() > 0.85
	if Game.level("glider") > 0 and l.grip and r.grip and wide and velocity.y < 0.5 and l.state == Paw.FREE and r.state == Paw.FREE and l.held == null and r.held == null and l.bag == null and r.bag == null:
		gliding = true
		velocity.y = move_toward(velocity.y, -1.5, 20.0 * dt)
		flat_v = flat_v.move_toward(look * maxf(5.5, speed * 0.995), 6.0 * dt)
	elif speed > 1.5 and flat_v.normalized().dot(look) > -0.2:
		var ang: float = flat_v.signed_angle_to(look, Vector3.UP)
		flat_v = flat_v.rotated(Vector3.UP, clampf(ang, -1.0, 1.0) * Game.t("air") * 1.6 * dt)
	velocity.x = flat_v.x
	velocity.z = flat_v.z


func _magnet(dt: float) -> void:
	var lv: int = Game.level("magnet")
	_magnet_t -= dt
	if lv == 0 or Game.is_full() or pouch.holder != null:
		return
	var reach: float = 2.2 if lv == 1 else 4.0
	var to: Vector3 = pouch.global_position
	for n: Node in get_tree().get_nodes_in_group("loose"):
		var l: Loose = n
		if l.in_hand or l.freeze or l.free_t < 3.0:
			continue
		var d: float = l.global_position.distance_to(to)
		if d < 0.35:
			if Game.pocket(l.id):
				l.collect()
				pouch.added()
				Sfx.play("pocket", to, -3.0, 0.15)
				return
		elif d < reach:
			l.linear_velocity = l.linear_velocity.lerp((to - l.global_position).normalized() * 5.5, 1.0 - exp(-7.0 * dt))


func _recent(n: int) -> Vector3:
	var v: Vector3 = Vector3.ZERO
	var k: int = mini(n, _hist.size())
	for i: int in k:
		v += _hist[_hist.size() - 1 - i]
	return v / maxf(1.0, float(k))


## The fastest stretch of the push you just made (about 45 ms of it).
func _best_push() -> Vector3:
	var w: int = 4
	if _hist.size() < w:
		return _recent(w)
	var best: Vector3 = Vector3.ZERO
	for i: int in _hist.size() - w + 1:
		var v: Vector3 = Vector3.ZERO
		for j: int in w:
			v += _hist[i + j]
		v /= float(w)
		if v.length_squared() > best.length_squared():
			best = v
	return best


func _launch(v: Vector3) -> void:
	_contact = false
	_hist.clear()
	if v.length() < 0.5 or (_travel.length() < 0.10 and _contact_t < 0.2):   # just planting a hand stops you
		velocity = Vector3.ZERO
		return
	_powered = true
	var spring: float = Game.spring()
	if _grab_launch and Game.level("claws") > 0:
		spring *= 1.25
	velocity = v * Game.t("jump") * spring
	# quick pushes while running add to the speed you already had
	if _contact_t < 0.30 and v.length() > PUSH_MIN:
		velocity += v.normalized() * maxf(0.0, _carry.dot(v.normalized())) * Game.t("keep")
	velocity = velocity.limit_length(Game.t("max_speed") * spring)
	velocity.y = minf(velocity.y, 7.2 * spring)   # about 3 m straight up at most


## Moves the body, sliding along rock. Returns how far it really went.
func _slide(motion: Vector3, momentum: bool) -> Vector3:
	var from: Vector3 = body.global_position
	var left_over: Vector3 = motion
	if momentum:
		on_ground = false
	for _i: int in 4:
		if left_over.length_squared() < 1e-10:
			break
		var hit: KinematicCollision3D = body.move_and_collide(left_over, false, 0.002)
		if hit == null:
			break
		var n: Vector3 = hit.get_normal()
		left_over = hit.get_remainder().slide(n)
		if momentum:
			velocity = velocity.slide(n)
			if n.y > 0.5:
				on_ground = true
				# you only slide if your hands gave you speed; sitting down on a slope holds
				if not _powered or velocity.length() < 0.45:
					_powered = false
					velocity = Vector3.ZERO
					break
	return body.global_position - from


func _read_input(dt: float) -> void:
	var home: bool = false
	for p: Paw in paws:
		var g: float = p.ctrl.get_float("grip")
		var t: float = p.ctrl.get_float("trigger")
		var g2: bool = g > (0.40 if p.grip else 0.70)
		var t2: bool = t > (0.35 if p.trigger else 0.55)
		p.grip_edge = g2 and not p.grip
		p.trigger_edge = t2 and not p.trigger
		p.grip = g2
		p.trigger = t2
		home = home or p.ctrl.is_button_pressed("by_button")
	if home:
		_home_t += dt
		_fade_a = maxf(_fade_a, _home_t / HOME_HOLD)
		if _home_t > HOME_HOLD:
			_home_t = -999.0
			go_home()
	else:
		_home_t = 0.0
	var x: float = paws[1].ctrl.get_vector2("primary").x
	if Game.t("turn") < 0.5:
		if absf(x) > 0.7 and _turn_ready:
			_turn_ready = false
			turn(-signf(x) * PI / 4.0)
		elif absf(x) < 0.3:
			_turn_ready = true
	elif absf(x) > 0.2:
		turn(-x * 2.2 * dt)


func turn(angle: float) -> void:
	var pivot: Vector3 = cam.global_position
	origin.global_transform = Transform3D(Basis(Vector3.UP, angle), pivot) * Transform3D(Basis.IDENTITY, -pivot) * origin.global_transform
	for p: Paw in paws:
		p.reset()


func _on_button(b: String, i: int) -> void:
	if b == "ax_button":
		var other: Paw = paws[1 - i]
		if other.pick_out:
			other.pick_out = false
		paws[i].toggle_pick()


# --- keyboard and mouse preview -----------------------------------------

func _flat_move(dt: float) -> void:
	var f: Vector2 = Vector2.ZERO
	if not scripted:
		f = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var yaw: Basis = Basis(Vector3.UP, cam.global_rotation.y)
	var dir: Vector3 = yaw * Vector3(f.x, 0, f.y).normalized()
	var run: float = 7.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 4.0
	velocity.x = dir.x * run
	velocity.z = dir.z * run
	if Input.is_physical_key_pressed(KEY_SPACE) and not scripted:
		velocity.y = 4.0   # hold to climb and hover
	else:
		velocity.y -= Game.t("gravity") * dt
	origin.global_position += _slide(velocity * dt, true)
	_swing_t = maxf(0.0, _swing_t - dt)


func _unhandled_input(e: InputEvent) -> void:
	if not flat:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m: InputEventMouseMotion = e
		origin.global_transform = Transform3D(Basis(Vector3.UP, -m.relative.x * 0.003), cam.global_position) * Transform3D(Basis.IDENTITY, -cam.global_position) * origin.global_transform
		_pitch = clampf(_pitch - m.relative.y * 0.003, -1.45, 1.45)
		cam.rotation.x = _pitch
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif _swing_t <= 0.0:
			_swing_t = 0.35
			flat_mine()
	elif e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo:
		match (e as InputEventKey).physical_keycode:
			KEY_E: flat_use()
			KEY_H: go_home()
			KEY_Q: flat_tip()
			KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func flat_tip() -> void:
	pouch.global_transform = Transform3D(Basis(Vector3.RIGHT, PI), cam.global_position - cam.global_basis.z * 1.1 + Vector3.DOWN * 0.1)
	for i: int in Game.pouch.size():
		pouch.spill(Vector3.DOWN)
		await get_tree().create_timer(0.06).timeout


func flat_mine() -> void:
	var fwd: Vector3 = -cam.global_basis.z
	for i: int in 9:
		var p: Vector3 = cam.global_position + fwd * (0.4 + 0.25 * i)
		var ore: Ore = Ore.touching(get_tree(), p, 0.25)
		if ore != null:
			ore.hit(1.0, p)
			return


func flat_use() -> void:
	var fwd: Vector3 = -cam.global_basis.z
	var best: PushButton = null
	var score: float = 0.965
	for b: Node in get_tree().get_nodes_in_group("push_buttons"):
		var d: Vector3 = (b as PushButton).global_position - cam.global_position
		if d.length() < 3.2 and d.normalized().dot(fwd) > score:
			score = d.normalized().dot(fwd)
			best = b
	if best != null:
		best.press()
		return
	var it: Loose = Loose.nearest(get_tree(), cam.global_position + fwd * 1.0 + Vector3.DOWN * 0.4, 1.3)
	if it != null and Game.pocket(it.id):
		Sfx.play("pocket", it.global_position)
		it.collect()


# --- extras ---------------------------------------------------------------

func _build_fade() -> void:
	_fade = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(1, 1)
	_fade.mesh = q
	_fade.position.z = -0.1
	_fade_mat = StandardMaterial3D.new()
	_fade_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fade_mat.no_depth_test = true
	_fade_mat.render_priority = 100
	_fade_mat.albedo_color = Color(0.08, 0.05, 0.08, 1)
	_fade.material_override = _fade_mat
	cam.add_child(_fade)


## The leaf glider: a big leaf that opens between your hands.
func _build_leaf() -> void:
	var m: MeshLib = MeshLib.new()
	var g: Color = MeshLib.matte(Color(0.42, 0.74, 0.32))
	for i: int in 6:
		for s: float in [-1.0, 1.0]:
			var x0: float = i / 6.0
			var x1: float = (i + 1) / 6.0
			var w0: float = 0.42 * sin(PI * (0.12 + 0.84 * x0))
			var w1: float = 0.42 * sin(PI * (0.12 + 0.84 * x1))
			var y0: float = 0.16 * sin(PI * x0)
			var y1: float = 0.16 * sin(PI * x1)
			for up: float in [-1.0, 1.0]:
				m.quad(Vector3(x0 - 0.5, y0, 0), Vector3(x1 - 0.5, y1, 0), Vector3(x1 - 0.5, y1 - 0.07, s * w1), Vector3(x0 - 0.5, y0 - 0.07, s * w0), Vector3(0, -9.0 * up, 0), g if up > 0.0 else g.darkened(0.2))
	m.tube(Vector3(-0.5, 0.0, 0), Vector3(0, 0.16, 0), 0.014, 0.017, 5, MeshLib.matte(Color(0.72, 0.84, 0.46)))
	m.tube(Vector3(0, 0.16, 0), Vector3(0.5, 0.0, 0), 0.017, 0.012, 5, MeshLib.matte(Color(0.72, 0.84, 0.46)))
	_leaf = m.node()
	_leaf.top_level = true
	_leaf.visible = false
	add_child(_leaf)


func _refresh() -> void:
	var lv: int = Game.level("lamp")
	lamp.light_energy = [1.0, 1.9, 3.0][lv]
	lamp.spot_range = [12.0, 20.0, 32.0][lv]
	lamp.spot_angle = [48.0, 54.0, 64.0][lv]
	if _hud:
		_hud.text = "%d shinies   pouch %d/%d   %s\nPreview mode (no headset): WASD, Space climb, E pick up / press, click mine, Q tip pouch, H home" % [Game.coins, Game.pouch.size(), Game.slots(), Game.PICKS[Game.level("pick")]["name"]]


func _late(dt: float) -> void:
	_leaf.visible = gliding
	if gliding:
		var a: Vector3 = paws[0].pos
		var b: Vector3 = paws[1].pos
		var x: Vector3 = (b - a).normalized()
		var z: Vector3 = x.cross(Vector3.UP).normalized()
		_leaf.global_transform = Transform3D(Basis(x * a.distance_to(b) * 1.15, z.cross(x).normalized() * 1.2, z * 1.25), (a + b) * 0.5 + Vector3.UP * 0.10)
	_wind -= dt
	if _wind <= 0.0 and velocity.length() > 7.0 and not on_ground:
		_wind = 0.8
		Sfx.play("whoosh", head_pos() + velocity.normalized() * 0.8, -14.0)
