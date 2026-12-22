class_name Npc
extends Node3D
## A friendly mole. Breathes, blinks, looks at you, waves, celebrates and gives high fives.

var player: Player
var who: String = "rubble"      ## which model: rubble, pip, moss, ...
var title: String = ""
var fat: float = 1.0
var _head: Node3D
var _arms: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _body: Node3D
var _t: float = randf() * 9.0
var _blink: float = 2.0
var _wave: float = 0.0
var _hop: float = 0.0
var _met: bool = false
var _five_cool: float = 0.0
var _look: Vector2 = Vector2.ZERO


static func make(model: String, name_board: String, p: Player, pudgy: float = 1.0) -> Npc:
	var n: Npc = Npc.new()
	n.who = model
	n.title = name_board
	n.player = p
	n.fat = pudgy
	return n


func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	_body.add_child(Models.node("mole_%s_body" % who))
	_head = Models.node("mole_%s_head" % who, Vector3(0, 0.78, 0.02))
	_body.add_child(_head)
	for s: float in [-1.0, 1.0]:
		var e: MeshInstance3D = Models.node("mole_eye", Vector3(s * 0.115, 0.165, 0.285))
		_head.add_child(e)
		_eyes.append(e)
		var a: MeshInstance3D = Models.node("mole_%s_arm_%s" % [who, "l" if s > 0.0 else "r"], Vector3(s * 0.30 * fat, 0.60, 0.04))
		_body.add_child(a)
		_arms.append(a)
	if title != "":   # a real wooden name board by its feet, not a floating name
		var b: Node3D = Node3D.new()
		b.position = Vector3(0.62, 0.14, 0.34)
		b.rotation.x = -0.35
		b.add_child(MeshLib.new().box(Transform3D.IDENTITY, Vector3(0.62, 0.27, 0.03), Color(0.36, 0.17, 0.06)).ink(0.007).node())
		var l: Label3D = MeshLib.text(title, 0.062)
		l.position.z = 0.020
		l.line_spacing = -8.0
		b.add_child(l)
		add_child(b)
	Game.sold.connect(func(_id: String, _v: int) -> void: _hop = maxf(_hop, 0.7))
	Game.bought.connect(func(_k: String) -> void: cheer())
	Game.leveled.connect(func(_l: int) -> void: cheer())


func cheer() -> void:
	_hop = 1.4
	_wave = 1.4
	if player and player.head_pos().distance_to(global_position) < 14.0:
		Sfx.play("mole_happy", global_position + Vector3.UP, -5.0, 0.12)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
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
		Sfx.play("mole_hi", global_position + Vector3.UP, -5.0, 0.12)
	elif dist > 9.0:
		_met = false
	_wave = maxf(0.0, _wave - dt)
	_hop = maxf(0.0, _hop - dt)
	_body.position.y = absf(sin(_hop * 11.0)) * 0.10 * minf(1.0, _hop * 2.0)
	var breathe: float = sin(_t * 2.3)
	_body.scale = Vector3(1.0 - 0.008 * breathe, 1.0 + 0.014 * breathe, 1.0 - 0.008 * breathe)
	# right arm waves; it also lifts when you come close, ready for a high five
	var near: float = clampf((1.7 - dist) * 1.6, 0.0, 1.0)
	var up: float = maxf(near, minf(1.0, _wave * 2.5))
	var sway: float = sin(_t * 1.7) * 0.06
	_arms[1].rotation = Vector3(-2.35 * up + sway, 0, 0.25 * up + (sin(_t * 11.0) * 0.32 if _wave > 0.0 else 0.0))
	_arms[0].rotation = Vector3(-0.15 - sway - (1.9 * minf(1.0, _hop)), 0, 0)
	if near > 0.3 and _five_cool <= 0.0 and player:
		var palm: Vector3 = _arms[1].global_transform * Vector3(0.06, -0.33, 0.08)
		for p: Paw in player.paws:
			if p.pos.distance_to(palm) < 0.24 and p.speed > 0.5:
				_five_cool = 1.2
				p.buzz(1.0, 0.10)
				Sfx.play("clap", palm)
				MeshLib.burst(get_parent(), palm, Vector3.UP, 10, Color(1.0, 0.85, 0.4), 0.025, 2.4, 5.0)
				cheer()
