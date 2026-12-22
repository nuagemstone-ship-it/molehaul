class_name HandModel
extends Node3D
## A chunky three-fingered mole hand that bends with your buttons:
## trigger = pointing finger, grip = the big outer finger, resting on A/B or the stick = thumb.
## Controller grip pose: palm looks along +X (left hand), index finger side is -Z.

const FWD: Vector3 = Vector3(0, -0.92, -0.39)
const SIDE: Vector3 = Vector3(0, 0.39, -0.92)
var left: bool = true
var curl: Array[float] = [0.1, 0.1, 0.1]   # thumb, pointer, outer
var watch: Label3D                         ## the little counter on your sleeve
var _joints: Array = []
var _axis: Vector3
var _thumb_axis: Vector3


func build(is_left: bool) -> void:
	left = is_left
	var s: float = 1.0 if left else -1.0
	var tag: String = "hand_l_" if left else "hand_r_"
	var palm_n: Vector3 = Vector3(s, 0, 0)
	_axis = FWD.cross(palm_n).normalized()
	var t_dir: Vector3 = (FWD * 0.60 + SIDE * 0.74 + palm_n * 0.26).normalized()
	_thumb_axis = t_dir.cross((palm_n * 0.75 - SIDE * 0.65 + FWD * 0.2).normalized()).normalized()
	_piece(self, tag + "0", Vector3.ZERO)
	var j: Dictionary = Models.json("hand_joints")
	var names: Array[String] = ["th", "ix", "ou"]
	for i: int in 3:
		var a: Array = j[names[i]]["j1"]
		var b: Array = j[names[i]]["j2"]
		var p1: Vector3 = Vector3(float(a[0]) * s, a[1], a[2])
		var p2: Vector3 = Vector3(float(b[0]) * s, b[1], b[2])
		var j1: Node3D = Node3D.new()
		j1.position = p1
		add_child(j1)
		_piece(j1, tag + str(1 + i * 2), -p1)
		var j2: Node3D = Node3D.new()
		j2.position = p2 - p1
		j1.add_child(j2)
		_piece(j2, tag + str(2 + i * 2), -p2)
		_joints.append([j1, j2])
	# back of the sleeve, like a wrist watch
	var x: Vector3 = FWD * s
	var z: Vector3 = -palm_n
	watch = MeshLib.text("", 0.0130)
	watch.transform = Transform3D(Basis(x, z.cross(x), z), palm_n * -0.028 - FWD * 0.012 - FWD * 0.106 + z * 0.0342)
	watch.line_spacing = -6.0
	watch.layers = Models.HANDS
	add_child(watch)


func _piece(parent: Node3D, n: String, p: Vector3) -> void:
	var mi: MeshInstance3D = Models.node(n, p)
	mi.layers = Models.HANDS
	parent.add_child(mi)


## want = three values from 0 (straight) to 1 (fully bent).
func pose(want: Array[float], dt: float) -> void:
	var k: float = 1.0 - exp(-22.0 * dt)
	for i: int in 3:
		curl[i] = lerpf(curl[i], want[i], k)
		var ax: Vector3 = _thumb_axis if i == 0 else _axis
		var full: Vector2 = Vector2(0.75, 0.85) if i == 0 else Vector2(1.35, 1.55)
		(_joints[i][0] as Node3D).basis = Basis(ax, curl[i] * full.x)
		(_joints[i][1] as Node3D).basis = Basis(ax, curl[i] * full.y)
