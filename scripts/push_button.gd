class_name PushButton
extends Node3D
## A chunky button you push with a paw. Its front faces +Z. Round, or a plate if you give it a size.

signal pressed

var radius: float = 0.075
var plate: Vector2 = Vector2.ZERO   ## half width and height of a rectangular button
var label: Label3D
var held: float = 0.0               ## how long a paw has been resting on it
var on: bool = true
var _cap: Node3D
var _mesh: MeshInstance3D
var _inside: bool = false
var _cool: float = 0.0
var _down: float = 0.0
var _rest: float = 0.0
var _was: Dictionary = {}           # where each paw was a moment ago
static var _mats: Dictionary = {}


static func make(r: float, c: Color, sign_text: String = "") -> PushButton:
	var b: PushButton = PushButton.new()
	b.radius = r
	b._cap = Node3D.new()
	b.add_child(b._cap)
	b._mesh = MeshLib.new().tube(Vector3.ZERO, Vector3(0, 0, 0.032), r, r, 12, c.darkened(0.25)).tube(Vector3(0, 0, 0.032), Vector3(0, 0, 0.050), r, r * 0.82, 12, MeshLib.glow(c, 0.12)).ink(0.004).node()
	b._cap.add_child(b._mesh)
	b._sign(sign_text, r * (0.62 if sign_text.length() > 1 else 1.3), 0.055)
	return b


## A flat plate, coloured with tint().
static func make_plate(w: float, h: float, c: Color, sign_text: String, size: float) -> PushButton:
	var b: PushButton = PushButton.new()
	b.plate = Vector2(w, h) * 0.5
	b.radius = maxf(w, h) * 0.5
	b._cap = Node3D.new()
	b.add_child(b._cap)
	b._mesh = MeshInstance3D.new()
	b._mesh.mesh = MeshLib.new().box(MeshLib.at(Vector3(0, 0, 0.016)), Vector3(w, h, 0.032), Color.WHITE).ink(0.004).mesh()
	b._cap.add_child(b._mesh)
	b._sign(sign_text, size, 0.036)
	b.tint(c)
	return b


func _sign(t: String, size: float, z: float) -> void:
	add_to_group("push_buttons")
	label = MeshLib.text(t, size)
	label.position.z = z
	_cap.add_child(label)


## Colours the plate. Buttons of the same colour share one material.
func tint(c: Color) -> void:
	if not _mats.has(c):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		_mats[c] = m
	_mesh.material_override = _mats[c]


func set_on(v: bool) -> void:
	on = v
	_cap.scale.z = 1.0 if v else 0.35


func press() -> void:
	if _cool > 0.0:
		return
	_cool = 0.30
	_down = 1.0
	Sfx.play("click", global_position, -2.0)
	pressed.emit()


func _physics_process(dt: float) -> void:
	_cool -= dt
	_down = maxf(1.0 if _inside else 0.0, _down - dt * 5.0)
	_cap.position.z = -0.022 * _down
	if not is_visible_in_tree():
		_inside = false
		held = 0.0
		return
	var now: bool = false
	var over_any: bool = false
	for n: Node in get_tree().get_nodes_in_group("paws"):
		var paw: Paw = n
		var l: Vector3 = to_local(paw.pos)
		var from: Vector3 = _was.get(paw, l)
		_was[paw] = l
		var over: bool = (absf(l.x) < plate.x + 0.012 and absf(l.y) < plate.y + 0.012) if plate != Vector2.ZERO else Vector2(l.x, l.y).length() < radius + 0.03
		if over and l.z < 0.045 + Paw.RADIUS and l.z > -0.15:
			# only a push from the front counts, or resting on it for a moment; brushing over it sideways doesn't
			over_any = true
			if not _inside and _rest < 0.3 and from.z - l.z < 0.5 * Vector2(from.x - l.x, from.y - l.y).length() + 0.0005:
				continue
			now = true
			if not _inside and _cool <= 0.0:
				paw.buzz(0.6, 0.05)
	_rest = _rest + dt if over_any else 0.0
	if now and not _inside:
		press()
	_inside = now
	held = held + dt if now else 0.0
