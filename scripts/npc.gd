class_name Npc
extends Node3D
## A friendly mole. Breathes, blinks, looks at you, waves, celebrates and gives high fives.

var player: Player
var title: String = ""
var coat: Color = Color(0.47, 0.32, 0.23)
var hat: Color = Color(0.96, 0.72, 0.18)
var pudgy: float = 1.0
var _head: Node3D
var _arms: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _body: Node3D
var _sign: Label3D
var _t: float = randf() * 9.0
var _blink: float = 2.0
var _wave: float = 0.0
var _hop: float = 0.0
var _met: bool = false
var _five_cool: float = 0.0
var _look: Vector2 = Vector2.ZERO


func _ready() -> void:
	var fur: Color = MeshLib.matte(coat)
	var belly: Color = MeshLib.matte(coat.lerp(Color(1.0, 0.86, 0.66), 0.62))
	var pink: Color = MeshLib.matte(Color(0.96, 0.60, 0.62))
	var ink: Color = MeshLib.matte(Color(0.10, 0.07, 0.09))
	var cream: Color = MeshLib.matte(Color(1.0, 0.95, 0.82))
	_body = Node3D.new()
	add_child(_body)
	var m: MeshLib = MeshLib.new()
	m.blob(MeshLib.at(Vector3(0, 0.40, 0), Vector3(0.35 * pudgy, 0.40, 0.32 * pudgy)), 0.03, 3, fur)
	m.blob(MeshLib.at(Vector3(0, 0.36, 0.10), Vector3(0.26 * pudgy, 0.30, 0.255 * pudgy)), 0.02, 6, belly)
	m.box(MeshLib.at(Vector3(0, 0.50, 0.04)), Vector3(0.68 * pudgy, 0.07, 0.66 * pudgy), MeshLib.matte(hat.darkened(0.35)))   # belt
	m.gloss(0.9).box(MeshLib.at(Vector3(0, 0.50, 0.375 * pudgy)), Vector3(0.12, 0.10, 0.03), MeshLib.matte(Color(0.95, 0.75, 0.35)))
	m.gloss(0.0)
	for s: float in [-1.0, 1.0]:
		m.blob(MeshLib.at(Vector3(s * 0.17, 0.05, 0.12), Vector3(0.13, 0.065, 0.19)), 0.03, 7, pink)
	_body.add_child(m.ink(0.010).node())
	_head = Node3D.new()
	_head.position = Vector3(0, 0.78, 0.02)
	_body.add_child(_head)
	m = MeshLib.new()
	m.blob(MeshLib.at(Vector3(0, 0.13, 0), Vector3(0.285, 0.26, 0.275)), 0.03, 8, fur)
	m.tube(Vector3(0, 0.09, 0.18), Vector3(0, 0.065, 0.39), 0.165, 0.085, 9, belly)
	m.gloss(0.5).blob(MeshLib.at(Vector3(0, 0.085, 0.405), Vector3(0.078, 0.062, 0.055)), 0.02, 2, pink)
	m.gloss(0.0)
	for s: float in [-1.0, 1.0]:
		m.blob(MeshLib.at(Vector3(s * 0.255, 0.17, -0.02), Vector3(0.05, 0.07, 0.03)), 0.02, 4, pink)
		m.box(MeshLib.at(Vector3(s * 0.026, -0.022, 0.335)), Vector3(0.045, 0.062, 0.02), cream)
		for w: int in 2:
			m.box(MeshLib.at(Vector3(s * 0.17, 0.07 - 0.035 * w, 0.31), Vector3.ONE, Vector3(0, s * 0.35, s * (0.12 - 0.25 * w))), Vector3(0.17, 0.007, 0.007), cream)
		m.box(MeshLib.at(Vector3(s * 0.115, 0.245, 0.262), Vector3.ONE, Vector3(0, 0, -s * 0.18)), Vector3(0.085, 0.022, 0.03), MeshLib.matte(coat.darkened(0.45)))
	m.gloss(0.4)
	m.tube(Vector3(0, 0.235, 0.0), Vector3(0, 0.30, -0.01), 0.325, 0.30, 11, MeshLib.matte(hat))
	m.tube(Vector3(0, 0.30, -0.01), Vector3(0, 0.40, -0.02), 0.285, 0.235, 11, MeshLib.matte(hat))
	m.tube(Vector3(0, 0.40, -0.02), Vector3(0, 0.455, -0.03), 0.235, 0.12, 11, MeshLib.matte(hat.lightened(0.06)))
	m.tube(Vector3(0, 0.335, 0.25), Vector3(0, 0.335, 0.33), 0.070, 0.062, 9, MeshLib.matte(Color(0.45, 0.42, 0.45)))
	_head.add_child(m.ink(0.009).node())
	_head.add_child(MeshLib.new().tube(Vector3(0, 0.335, 0.325), Vector3(0, 0.335, 0.337), 0.052, 0.046, 9, MeshLib.glow(Color(1.0, 0.94, 0.72), 1.2)).node())
	for s: float in [-1.0, 1.0]:
		var e: Node3D = Node3D.new()
		e.position = Vector3(s * 0.115, 0.165, 0.262)
		var em: MeshLib = MeshLib.new()
		em.gloss(0.6).blob(MeshLib.at(Vector3.ZERO, Vector3(0.038, 0.052, 0.024)), 0.0, 1, ink)
		em.blob(MeshLib.at(Vector3(0.012, 0.020, 0.020), Vector3(0.013, 0.013, 0.008)), 0.0, 1, Color(1, 1, 1, 0.9), 0)
		e.add_child(em.node())
		_head.add_child(e)
		_eyes.append(e)
		var a: Node3D = Node3D.new()
		a.position = Vector3(s * 0.30 * pudgy, 0.60, 0.04)
		var am: MeshLib = MeshLib.new()
		am.tube(Vector3.ZERO, Vector3(s * 0.05, -0.25, 0.05), 0.095, 0.075, 8, fur)
		am.blob(MeshLib.at(Vector3(s * 0.06, -0.31, 0.07), Vector3(0.10, 0.10, 0.055)), 0.03, 4, pink)
		for i: int in 4:
			var o: Vector3 = Vector3(s * 0.06 + (i - 1.5) * 0.042, -0.375 + 0.012 * absf(i - 1.5), 0.08)
			am.tube(o, o + Vector3((i - 1.5) * 0.012, -0.085, 0.025), 0.017, 0.002, 5, cream)
		a.add_child(am.ink(0.008).node())
		_body.add_child(a)
		_arms.append(a)
	var plate: MeshLib = MeshLib.new()   # a real wooden name board by its feet, not a floating name
	plate.box(MeshLib.at(Vector3(0.50, 0.17, 0.30), Vector3.ONE, Vector3(-0.35, 0, 0)), Vector3(0.62, 0.26, 0.03), Boards.WOOD)
	plate.box(MeshLib.at(Vector3(0.50, 0.08, 0.24)), Vector3(0.06, 0.16, 0.06), Boards.DARK)
	add_child(plate.ink(0.007).node())
	_sign = MeshLib.text("", 0.050)
	_sign.position = Vector3(0.50, 0.175, 0.322)
	_sign.rotation.x = -0.35
	add_child(_sign)
	Game.sold.connect(func(_id: String, _v: int) -> void: _hop = maxf(_hop, 0.7))
	Game.bought.connect(func(_k: String) -> void: cheer())
	say(title)


func say(s: String) -> void:
	_sign.text = s


func cheer() -> void:
	_hop = 1.4
	_wave = 1.4
	Sfx.play("mole_happy", global_position + Vector3.UP, -4.0)


func _process(dt: float) -> void:
	_t += dt
	_five_cool -= dt
	_blink -= dt
	if _blink < 0.0:
		_blink = randf_range(1.8, 4.5)
	var lid: float = 0.12 if _blink < 0.11 else 1.0
	for e: Node3D in _eyes:
		e.scale.y = lerpf(e.scale.y, lid, 0.5)
	var to: Vector3 = to_local(player.head_pos()) if player else Vector3(0, 0.6, 3)
	var dist: float = to.length()
	var want: Vector2 = Vector2(sin(_t * 0.4) * 0.5, sin(_t * 0.7) * 0.06)
	if dist < 6.0:
		want = Vector2(clampf(atan2(to.x, maxf(to.z, 0.01)), -1.0, 1.0), clampf(-atan2(to.y - 0.95, Vector2(to.x, to.z).length()), -0.6, 0.6))
	_look = _look.lerp(want, 1.0 - exp(-5.0 * dt))
	_head.rotation = Vector3(_look.y, _look.x, sin(_t * 0.9) * 0.05)
	if dist < 3.2 and not _met:
		_met = true
		_wave = 2.0
		Sfx.play("mole_hi", global_position + Vector3.UP, -5.0)
	elif dist > 9.0:
		_met = false
	_wave = maxf(0.0, _wave - dt)
	_hop = maxf(0.0, _hop - dt)
	_body.position.y = absf(sin(_hop * 11.0)) * 0.10 * minf(1.0, _hop * 2.0)
	var breathe: float = sin(_t * 2.3)
	_body.scale = Vector3(1.0 - 0.008 * breathe, 1.0 + 0.014 * breathe, 1.0 - 0.008 * breathe)
	# right arm waves; both arms lift a little when you come close, ready for a high five
	var near: float = clampf((1.7 - dist) * 1.6, 0.0, 1.0)
	var up: float = maxf(near, minf(1.0, _wave * 2.5))
	var sway: float = sin(_t * 1.7) * 0.06
	_arms[1].rotation = Vector3(-2.35 * up + sway, 0, 0.25 * up + (sin(_t * 11.0) * 0.32 if _wave > 0.0 else 0.0))
	_arms[0].rotation = Vector3(-0.15 - sway - (1.9 * minf(1.0, _hop)), 0, 0)
	if near > 0.3 and _five_cool <= 0.0 and player:
		var palm: Vector3 = _arms[1].global_transform * Vector3(0.06, -0.31, 0.07)
		for p: Paw in player.paws:
			if p.pos.distance_to(palm) < 0.24 and p.speed > 0.5:
				_five_cool = 1.2
				p.buzz(1.0, 0.10)
				Sfx.play("clap", palm)
				MeshLib.burst(get_parent(), palm, Vector3.UP, 10, Color(1.0, 0.85, 0.4), 0.025, 2.4, 5.0)
				cheer()
