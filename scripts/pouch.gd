class_name Pouch
extends Node3D
## The mining pouch on your belt. Grab it with grip, hold it over the chute and tip it:
## the pieces really fall out, one after another.

const HIP: Vector3 = Vector3(-0.20, -0.40, -0.12)   ## from your head, in the direction your body faces
const REACH: float = 0.22
const SHOWN: int = 16
const SIZES: Array[float] = [0.80, 1.0, 1.18, 1.38, 1.62]

var player: Player
var holder: Paw = null
var poured: int = 0          ## pieces tipped out since you grabbed it
var _xf: Transform3D = Transform3D.IDENTITY
var _yaw: float = 0.0
var _next: float = 0.0
var _squash: float = 0.0
var _bag: MeshInstance3D
var _pieces: Array[MeshInstance3D] = []
var _tag: Label3D
var _level: int = -1
var _shown_n: int = -1
var _shown_top: String = ""


func setup(p: Player) -> void:
	player = p
	top_level = true
	_bag = MeshInstance3D.new()
	add_child(_bag)
	for i: int in SHOWN:
		var mi: MeshInstance3D = MeshInstance3D.new()
		var a: float = i * 2.4
		var r: float = 0.055 * sqrt(float(i % 6) / 5.0)
		mi.position = Vector3(cos(a) * r, 0.020 + 0.0050 * i, sin(a) * r)
		mi.rotation = Vector3(i * 1.7, i * 2.3, i * 0.9)
		mi.scale = Vector3.ONE * 0.60
		add_child(mi)
		_pieces.append(mi)
	_tag = MeshLib.text("", 0.030)
	_tag.position = Vector3(0, -0.035, 0.118)
	add_child(_tag)
	Game.changed.connect(refresh)
	refresh()
	global_transform = hip()


func size() -> float:
	return SIZES[Game.level("pouch")]


func hip() -> Transform3D:
	var b: Basis = Basis(Vector3.UP, _yaw)
	return Transform3D(b, player.head_pos() + b * HIP)


func mouth() -> Vector3:
	return global_transform * Vector3(0, 0.105, 0)


func can_grab(p: Vector3) -> bool:
	return holder == null and player.visible and p.distance_to(global_position) < REACH


func grab(p: Paw) -> void:
	holder = p
	poured = 0
	_next = 0.15
	_xf = p.hand_xf().affine_inverse() * global_transform.orthonormalized()
	Sfx.play("leather", global_position, -2.0)
	p.buzz(0.5, 0.06)


func let_go() -> void:
	holder = null
	Sfx.play("leather", global_position, -6.0)


## Called when something won't fit.
func bounce_full() -> void:
	_squash = 1.0
	Sfx.play("no", global_position, -4.0)


func added() -> void:
	_squash = 0.5


func step(dt: float) -> void:
	var f: Vector3 = -player.cam.global_basis.z
	if absf(f.y) > 0.8:
		f = player.cam.global_basis.y * (-1.0 if f.y > 0.0 else 1.0)
	_yaw = lerp_angle(_yaw, atan2(-f.x, -f.z), 1.0 - exp(-5.0 * dt))
	var s: float = size()
	if holder != null:
		var goal: Vector3 = Vector3(0.03 if holder.left else -0.03, -0.02, -0.01) - _xf.basis * Vector3(0, 0.10 * s, 0.09 * s)
		_xf.origin = _xf.origin.lerp(goal, 1.0 - exp(-22.0 * dt))
		var g: Transform3D = holder.hand_xf() * _xf
		global_transform = Transform3D(g.basis * Basis.from_scale(Vector3.ONE * s), g.origin)
		_pour(dt)
	else:
		var h: Transform3D = hip()
		var k: float = 1.0 - exp(-(30.0 if global_position.distance_to(h.origin) < 0.12 else 11.0) * dt)
		var b: Basis = global_basis.orthonormalized().slerp(h.basis, k)
		global_transform = Transform3D(b * Basis.from_scale(Vector3.ONE * s), global_position.lerp(h.origin, k) if global_position.distance_to(h.origin) < 3.0 else h.origin)
	_squash = maxf(0.0, _squash - dt * 3.5)
	var w: float = sin(_squash * 18.0) * _squash * 0.14
	_bag.scale = Vector3(1.0 + w, 1.0 - w, 1.0 + w)


func _pour(dt: float) -> void:
	var up: float = global_basis.y.normalized().y
	if up > 0.05 or Game.pouch.is_empty():   # still above level
		_next = minf(_next, 0.10)
		return
	_next -= dt
	if _next > 0.0:
		return
	_next = lerpf(0.15, 0.045, clampf(-up * 1.2, 0.0, 1.0))   # steeper tips out faster
	spill(global_basis.y.normalized() * 0.9 + holder.world_vel * 0.6)


func spill(v: Vector3) -> Loose:
	var id: String = Game.unpocket()
	if id == "":
		return null
	var l: Loose = Loose.make(id)
	player.get_parent().add_child(l)
	var r: Vector3 = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.045
	l.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), global_transform * (Vector3(0, 0.13, 0) + r))
	l.linear_velocity = v
	l.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7))
	l.free_t = 0.0
	poured += 1
	Sfx.play("rattle", l.global_position, -4.0, 0.2)
	if holder:
		holder.buzz(0.2, 0.02)
	return l


func refresh() -> void:
	var n: int = Game.pouch.size()
	if Game.level("pouch") != _level:
		_level = Game.level("pouch")
		_bag.mesh = _build(_level)
		_shown_n = -1
	var top: String = "" if n == 0 else Game.pouch[n - 1]
	if n == _shown_n and top == _shown_top:
		return
	_shown_n = n
	_shown_top = top
	_tag.text = "%d/%d" % [n, Game.slots()]
	_tag.modulate = Color(1.0, 0.62, 0.35) if Game.is_full() else Color(1, 0.96, 0.86)
	# show the newest pieces, and fill higher the fuller it is
	var show_n: int = 0 if n == 0 else clampi(ceili(float(n) / Game.slots() * SHOWN), 1, mini(n, SHOWN))
	for i: int in SHOWN:
		_pieces[i].visible = i < show_n
		if i < show_n:
			_pieces[i].mesh = Loose.mesh_for(Game.pouch[clampi(n - show_n + i, 0, n - 1)])


func _build(lv: int) -> ArrayMesh:
	var m: MeshLib = MeshLib.new()
	var leather: Color = MeshLib.matte([Color(0.62, 0.42, 0.26), Color(0.58, 0.36, 0.22), Color(0.36, 0.44, 0.30), Color(0.34, 0.34, 0.52), Color(0.52, 0.26, 0.40)][lv])
	var trim: Color = MeshLib.matte([Color(0.42, 0.28, 0.18), Color(0.86, 0.68, 0.40), Color(0.86, 0.68, 0.40), Color(0.80, 0.84, 0.92), Color(1.0, 0.80, 0.35)][lv])
	m.tube(Vector3(0, -0.125, 0), Vector3(0, -0.095, 0), 0.055, 0.096, 10, leather.darkened(0.15))
	m.tube(Vector3(0, -0.095, 0), Vector3(0, 0.0, 0), 0.096, 0.108, 10, leather)
	m.gloss(0.6 if lv > 0 else 0.0)
	for i: int in 10:   # rim, so the top stays open
		var a: float = TAU * i / 10.0
		var b: float = TAU * (i + 1) / 10.0
		m.tube(Vector3(cos(a) * 0.092, 0.098, sin(a) * 0.092), Vector3(cos(b) * 0.092, 0.098, sin(b) * 0.092), 0.014, 0.014, 5, trim)
	m.gloss(0.0)
	m.ink(0.005)
	for i: int in 10:   # flared collar and dark inside, both one-sided
		var a: float = TAU * i / 10.0
		var b: float = TAU * (i + 1) / 10.0
		var da: Vector3 = Vector3(cos(a), 0, sin(a))
		var db: Vector3 = Vector3(cos(b), 0, sin(b))
		m.quad(da * 0.108, db * 0.108, db * 0.088 + Vector3.UP * 0.07, da * 0.088 + Vector3.UP * 0.07, Vector3(0, 0.03, 0), leather.lightened(0.05))
		m.quad(da * 0.088 + Vector3.UP * 0.07, db * 0.088 + Vector3.UP * 0.07, db * 0.094 + Vector3.UP * 0.098, da * 0.094 + Vector3.UP * 0.098, Vector3(0, 0.08, 0), leather)
		m.quad(da * 0.096 + Vector3.UP * 0.004, db * 0.096 + Vector3.UP * 0.004, db * 0.087 + Vector3.UP * 0.1, da * 0.087 + Vector3.UP * 0.1, (da + db) * 0.2 + Vector3.UP * 0.05, leather.darkened(0.45))
	m.tube(Vector3(0, 0.002, 0), Vector3(0, 0.005, 0), 0.096, 0.096, 10, MeshLib.matte(Color(0.12, 0.07, 0.08)))
	m.box(MeshLib.at(Vector3(0, -0.035, 0.108)), Vector3(0.105, 0.05, 0.012), trim)   # tag
	if lv >= 2:
		for s: float in [-1.0, 1.0]:
			m.box(MeshLib.at(Vector3(s * 0.098, -0.03, 0.0)), Vector3(0.03, 0.08, 0.09), leather.darkened(0.12))
	return m.mesh()
