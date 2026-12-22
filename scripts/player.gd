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
var scripted: bool = false  ## true = tests drive the paws

var _hist: Array[Vector3] = []   # body speed on each recent tick of a push
var _contact: bool = false
var _contact_t: float = 0.0
var _travel: Vector3 = Vector3.ZERO  # how far this push has moved you
var _carry: Vector3 = Vector3.ZERO  # speed you had when your hand came down
var _turn_ready: bool = true
var _home_t: float = 0.0
var _fade: MeshInstance3D
var _fade_mat: StandardMaterial3D
var _fade_a: float = 1.0
var _wrist: Label3D
var _toast: Label3D
var _toast_t: float = 0.0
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
	_build_labels()
	Game.changed.connect(_refresh)
	Game.toast.connect(show_toast)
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
	_wrist.visible = false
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


func _physics_process(dt: float) -> void:
	if flat:
		_flat_move(dt)
	else:
		_vr_move(dt)
	if body.global_position.y < -90.0:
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
		var total: Vector3 = Vector3.ZERO
		for p: Paw in use:
			total += p.push
		var step: Vector3 = _slide((total / use.size()).limit_length(0.4), false)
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
		velocity.y -= Game.t("gravity") * dt
		if on_ground:
			var f: float = exp(-4.0 * dt)
			velocity.x *= f
			velocity.z *= f
		velocity = velocity.limit_length(22.0)
		origin.global_position += _slide(velocity * dt + lift, true)
	for p: Paw in paws:
		p.swing(dt)
		p.grip_edge = false
		p.trigger_edge = false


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
	var spring: float = 1.15 if Game.level("spring") > 0 else 1.0
	velocity = v * Game.t("jump") * spring
	# quick pushes while running add to the speed you already had
	if _contact_t < 0.30 and v.length() > PUSH_MIN:
		velocity += v.normalized() * maxf(0.0, _carry.dot(v.normalized())) * 0.35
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
			if n.y > 0.6:
				on_ground = true
				if velocity.length() < 0.45:   # standing still: don't creep down slopes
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
			KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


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


# --- labels -------------------------------------------------------------

func _build_labels() -> void:
	_wrist = MeshLib.text("", 0.022)
	_wrist.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_wrist.position = Vector3(0, 0.10, 0.02)
	_wrist.no_depth_test = true
	paws[0].add_child(_wrist)
	_toast = MeshLib.text("", 0.045, Color(1, 0.85, 0.4))
	_toast.position = Vector3(0, -0.12, -0.9)
	_toast.no_depth_test = true
	_toast.visible = false
	cam.add_child(_toast)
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


func show_toast(s: String) -> void:
	_toast.text = s
	_toast.visible = true
	_toast_t = 1.8


func _refresh() -> void:
	var s: String = "%d shinies\npouch %d / %d" % [Game.coins, Game.pouch.size(), Game.slots()]
	_wrist.text = s
	_wrist.modulate = Color(1, 0.75, 0.4) if Game.pouch.size() >= Game.slots() else Color(1, 0.96, 0.86)
	var bright: bool = Game.level("lamp") > 0
	lamp.light_energy = 2.0 if bright else 0.9
	lamp.spot_range = 18.0 if bright else 11.0
	if _hud:
		_hud.text = s.replace("\n", "   ") + "   " + str(Game.PICKS[Game.level("pick")]["name"]) + "\nPreview mode (no headset): WASD, Space climb, E pick up / press, click mine, H home"


func _process(dt: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= dt
		if _toast_t <= 0.0:
			_toast.visible = false
	_fade_a = maxf(0.0, _fade_a - dt * 2.0)
	_fade.visible = _fade_a > 0.01
	_fade_mat.albedo_color.a = clampf(_fade_a, 0.0, 1.0)
