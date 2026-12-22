class_name Station
extends Node3D
## Things in camp you can use: the lost-and-found chest, the start-over button and the bell.

var kind: String = "chest"
var world: World
var _btn: PushButton
var _text: Label3D
var _lid: Node3D
var _swing: float = 0.0
var _swing_v: float = 0.0
var _cool: float = 0.0
var _done: bool = false


static func make(k: String, w: World) -> Station:
	var s: Station = Station.new()
	s.kind = k
	s.world = w
	return s


func _ready() -> void:
	match kind:
		"chest":
			add_child(Models.node("chest"))
			Boards.solid(self, Vector3(1.0, 0.7, 0.62), Vector3(0, 0.35, 0))
			_btn = PushButton.make(0.085, Color(0.95, 0.70, 0.25))
			_btn.position = Vector3(0.0, 0.23, 0.315)
			_btn.name = "CallGear"
			add_child(_btn)
			_btn.pressed.connect(_call)
			_text = MeshLib.text("LOST + FOUND", 0.090, Color(1, 0.90, 0.62))
			_text.position = Vector3(0, 0.90, 0.05)
			add_child(_text)
			var t2: Label3D = MeshLib.text("push: brings everything you left lying around", 0.050)
			t2.position = Vector3(0, 0.80, 0.05)
			add_child(t2)
		"reset":
			add_child(Models.node("reset_stand"))
			Boards.solid(self, Vector3(0.30, 0.34, 0.30), Vector3(0, 0.17, 0))
			_btn = PushButton.make(0.150, Color(0.9, 0.2, 0.16))
			_btn.get_child(0).get_child(0).visible = false
			_btn.get_child(0).add_child(Models.node("big_button", Vector3.ZERO, Vector3(PI * 0.5, 0, 0)))
			_btn.position = Vector3(0, 0.47, 0)
			_btn.rotation.x = -PI * 0.5
			_btn.name = "Restart"
			add_child(_btn)
			_text = MeshLib.text("", 0.075, Color(1.0, 0.66, 0.56))
			_text.position = Vector3(0, 0.84, -0.10)
			_text.line_spacing = -8.0
			add_child(_text)
		"bell":
			add_child(Models.node("bell_post"))
			Boards.solid(self, Vector3(0.14, 1.3, 0.14), Vector3(0, 0.65, 0))
			_lid = Models.node("bell", Vector3(0.40, 1.18, 0))
			add_child(_lid)


## Everything you left somewhere comes flying out next to the chest.
func _call() -> void:
	var n: int = 0
	for g: Node in get_tree().get_nodes_in_group("gear"):
		var it: Gear = g
		if it.state != Gear.LOOSE or it.is_queued_for_deletion() or it.global_position.distance_to(global_position) < 4.0:
			continue
		it.freeze = false
		it.global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), global_transform * Vector3(-0.5 + 0.25 * (n % 5), 1.0 + 0.25 * (n / 5), 0.7))
		it.linear_velocity = global_basis * Vector3(randf_range(-0.8, 0.8), 2.6, 1.6)
		n += 1
	Game.dirty()
	if n == 0:
		Sfx.play("no", global_position)
	else:
		Sfx.play("ok", global_position)
		MeshLib.burst(world, global_transform * Vector3(0, 0.8, 0.2), Vector3.UP, 20, Color(1.0, 0.85, 0.4), 0.03, 3.4, 5.0, 1.0)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_cool -= dt
	if kind == "reset":
		if _btn.held <= 0.0:
			_done = false
			_text.text = "START OVER\nhold 3 seconds"
		elif not _done:
			_text.text = "START OVER?\n%d..." % ceili(3.0 - _btn.held)
			if fmod(_btn.held, 0.5) < dt:
				Sfx.play("click", global_position, -4.0, 0.0, 0.8 + 0.2 * _btn.held)
			if _btn.held > 3.0:
				_done = true
				_text.text = "FRESH START!"
				Game.restart()
	elif kind == "bell":
		_swing_v += (-_swing * 42.0 - _swing_v * 1.1) * dt
		_swing += _swing_v * dt
		_lid.rotation.x = _swing
		for n: Node in get_tree().get_nodes_in_group("paws"):
			var p: Paw = n
			if _cool <= 0.0 and p.speed > 1.0 and p.pos.distance_to(_lid.global_position + Vector3.DOWN * 0.18) < 0.26:
				_cool = 0.35
				_swing_v += 3.2 * signf((global_basis.inverse() * p.hand_vel).z + 0.01)
				p.buzz(0.8, 0.08)
				Sfx.play("bell", _lid.global_position, 2.0, 0.01)
