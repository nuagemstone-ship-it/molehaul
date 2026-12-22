class_name PushButton
extends Node3D
## A chunky button you push with a paw. Its front faces +Z.

signal pressed

var radius: float = 0.075
var color: Color = Color(0.95, 0.70, 0.25)
var _cap: MeshInstance3D
var _inside: bool = false
var _cool: float = 0.0
var _down: float = 0.0


static func make(r: float, c: Color, sign_text: String = "") -> PushButton:
	var b: PushButton = PushButton.new()
	b.radius = r
	b.color = c
	b._cap = MeshLib.new().tube(Vector3.ZERO, Vector3(0, 0, 0.05), r, r * 0.86, 10, MeshLib.glow(c, 0.25)).ink(0.005).node()
	b.add_child(b._cap)
	if sign_text != "":
		var l: Label3D = MeshLib.text(sign_text, r * (0.62 if sign_text.length() > 1 else 1.3))
		l.position.z = 0.056
		b._cap.add_child(l)
	b.add_to_group("push_buttons")
	return b


func set_enabled_look(on: bool) -> void:
	_cap.transparency = 0.0
	_cap.scale = Vector3.ONE if on else Vector3(0.8, 0.8, 0.4)


func press() -> void:
	if _cool > 0.0:
		return
	_cool = 0.35
	_down = 1.0
	Sfx.play("click", global_position)
	pressed.emit()


func _physics_process(dt: float) -> void:
	_cool -= dt
	_down = maxf(0.0, _down - dt * 5.0)
	_cap.position.z = -0.03 * _down
	var now: bool = false
	for n: Node in get_tree().get_nodes_in_group("paws"):
		var paw: Paw = n
		var l: Vector3 = to_local(paw.pos)
		if Vector2(l.x, l.y).length() < radius + 0.03 and l.z < 0.06 + Paw.RADIUS and l.z > -0.15:
			now = true
			if not _inside and _cool <= 0.0:
				paw.buzz(0.6, 0.05)
	if now and not _inside:
		press()
	_inside = now
