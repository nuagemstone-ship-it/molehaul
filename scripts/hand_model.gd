class_name HandModel
extends Node3D
## A mole hand with five fingers that bend with your buttons:
## trigger = index, grip = middle, ring and little, resting on A/B or the stick = thumb.
## Controller grip pose: palm looks along +X (left hand), index finger side is -Z.

var left: bool = true
var curl: Array[float] = [0.1, 0.1, 0.1, 0.1, 0.1]   # thumb, index, middle, ring, little
var _joints: Array = []
var _axis: Vector3
var _thumb_axis: Vector3
const FWD: Vector3 = Vector3(0, -0.92, -0.39)
const SIDE: Vector3 = Vector3(0, 0.39, -0.92)


func build(is_left: bool) -> void:
	left = is_left
	var s: float = 1.0 if left else -1.0
	var palm_n: Vector3 = Vector3(s, 0, 0)
	_axis = FWD.cross(palm_n).normalized()
	var fur: Color = MeshLib.matte(Color(0.47, 0.32, 0.23))
	var pink: Color = MeshLib.matte(Color(0.95, 0.62, 0.62))
	var b: Basis = Basis(Vector3.RIGHT, SIDE, Vector3.RIGHT.cross(SIDE))
	var c: Vector3 = palm_n * -0.028 - FWD * 0.012
	var m: MeshLib = MeshLib.new()
	m.tube(c - FWD * 0.17, c - FWD * 0.035, 0.036, 0.031, 8, fur)
	m.blob(Transform3D(b * Basis.from_scale(Vector3(0.021, 0.046, 0.053)), c), 0.05, 4, fur)
	m.blob(Transform3D(b * Basis.from_scale(Vector3(0.012, 0.036, 0.041)), c + palm_n * 0.013), 0.04, 9, pink)
	add_child(m.node())
	# thumb: starts at the index side of the palm and folds across it
	var t_dir: Vector3 = (FWD * 0.55 + SIDE * 0.80 + palm_n * 0.22).normalized()
	_thumb_axis = t_dir.cross((palm_n * 0.75 - SIDE * 0.65 + FWD * 0.2).normalized()).normalized()
	_finger(c + SIDE * 0.036 - FWD * 0.018 + palm_n * 0.004, t_dir, 0.040, 0.030, 0.0135, fur, pink, palm_n)
	for i: int in 4:
		var k: float = 0.034 - 0.0225 * i
		var length: float = [0.040, 0.045, 0.042, 0.033][i]
		var spread: Vector3 = (FWD + SIDE * k * 1.6).normalized()
		_finger(c + SIDE * k + FWD * (0.044 - absf(k) * 0.12), spread, length, length * 0.72, 0.0115, fur, pink, palm_n)


func _finger(at: Vector3, dir: Vector3, l1: float, l2: float, r: float, fur: Color, pink: Color, palm_n: Vector3) -> void:
	var claw: Color = MeshLib.matte(Color(0.98, 0.93, 0.80))
	var j1: Node3D = Node3D.new()
	j1.position = at
	add_child(j1)
	j1.add_child(MeshLib.new().tube(-dir * 0.006, dir * l1, r * 1.08, r, 6, fur).node())
	var j2: Node3D = Node3D.new()
	j2.position = dir * l1
	j1.add_child(j2)
	var m: MeshLib = MeshLib.new()
	m.tube(-dir * 0.004, dir * l2, r, r * 0.86, 6, fur)
	m.blob(MeshLib.at(dir * l2 * 0.72 + palm_n * r * 0.45, Vector3.ONE * r * 0.75), 0.0, 2, pink, 0)
	m.tube(dir * l2 * 0.92, dir * (l2 + 0.020), r * 0.62, 0.0015, 5, claw)
	j2.add_child(m.node())
	_joints.append([j1, j2])


## want = five values from 0 (straight) to 1 (fully bent).
func pose(want: Array[float], dt: float) -> void:
	var k: float = 1.0 - exp(-22.0 * dt)
	for i: int in 5:
		curl[i] = lerpf(curl[i], want[i], k)
		var ax: Vector3 = _thumb_axis if i == 0 else _axis
		var full: Vector2 = Vector2(0.75, 0.85) if i == 0 else Vector2(1.45, 1.65)
		(_joints[i][0] as Node3D).basis = Basis(ax, curl[i] * full.x)
		(_joints[i][1] as Node3D).basis = Basis(ax, curl[i] * full.y)
