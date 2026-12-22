class_name Chute
extends Node3D
## The selling station: a big open hopper. Whatever falls in gets counted and paid for.

const RIM: float = 0.62       ## inside radius
const HEIGHT: float = 0.40    ## low enough to tip a pouch over

var _count: Label3D
var _shown: float = 0.0
var _streak: int = 0
var _since: float = 9.0
var _gem: MeshInstance3D
var _pulse: float = 0.0
var _coins: MultiMeshInstance3D
var _wheel: Node3D


func _ready() -> void:
	var wood: Color = MeshLib.matte(Color(0.58, 0.37, 0.22))
	var brass: Color = MeshLib.glow(Color(0.94, 0.70, 0.30), 0.06)
	var dark: Color = MeshLib.matte(Color(0.10, 0.06, 0.09))
	var m: MeshLib = MeshLib.new()
	for i: int in 14:   # barrel staves around the hole
		var a: float = TAU * i / 14.0
		var b: Basis = Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, -0.10)
		m.box(Transform3D(b, Vector3(cos(a) * (RIM + 0.07), HEIGHT * 0.46, sin(a) * (RIM + 0.07))), Vector3(0.09, HEIGHT + 0.06, 0.29), wood.darkened(0.10 * (i % 3)))
	m.gloss(0.9)
	for i: int in 14:
		var a: float = TAU * i / 14.0
		var c: float = TAU * (i + 1) / 14.0
		for ring: Vector2 in [Vector2(RIM + 0.10, HEIGHT + 0.01), Vector2(RIM + 0.125, 0.12)]:
			m.tube(Vector3(cos(a) * ring.x, ring.y, sin(a) * ring.x), Vector3(cos(c) * ring.x, ring.y, sin(c) * ring.x), 0.045 if ring.y > 0.2 else 0.028, 0.045 if ring.y > 0.2 else 0.028, 6, brass)
	# counting machine behind the hole
	m.gloss(0.0)
	m.box(MeshLib.at(Vector3(0, 0.62, -0.98)), Vector3(1.10, 1.24, 0.46), wood.lightened(0.04))
	m.gloss(0.9)
	m.box(MeshLib.at(Vector3(0, 1.27, -0.98)), Vector3(1.22, 0.10, 0.56), brass)
	m.box(MeshLib.at(Vector3(0, 0.06, -0.98)), Vector3(1.22, 0.12, 0.56), brass)
	m.tube(Vector3(-0.40, 1.3, -1.0), Vector3(-0.40, 1.68, -1.0), 0.07, 0.07, 8, brass)
	m.tube(Vector3(-0.40, 1.68, -1.0), Vector3(-0.40, 1.80, -1.0), 0.07, 0.13, 8, brass)
	m.tube(Vector3(0.78, 0.62, -0.86), Vector3(0.78, 0.44, -0.62), 0.09, 0.11, 8, brass)   # coin spout
	m.tube(Vector3(0.52, 0.66, -0.92), Vector3(0.80, 0.64, -0.87), 0.085, 0.09, 8, brass)
	m.gloss(0.0)
	m.box(MeshLib.at(Vector3(0, 0.84, -0.735)), Vector3(0.86, 0.34, 0.03), MeshLib.matte(Color(0.20, 0.25, 0.22)))  # slate
	m.box(MeshLib.at(Vector3(0.86, 0.10, -0.44)), Vector3(0.50, 0.20, 0.44), wood.darkened(0.15))   # coin crate
	m.ink(0.012)
	m.tube(Vector3(0, 0.055, 0), Vector3(0, 0.06, 0), RIM + 0.05, RIM + 0.05, 14, dark)
	m.tube(Vector3(0, 0.058, 0), Vector3(0, 0.066, 0), 0.22, 0.20, 10, MeshLib.glow(Color(1.0, 0.62, 0.22), 0.9))   # warm glow deep inside
	add_child(m.node())
	_gem = MeshLib.new().gloss(1.0).crystal(Vector3.ZERO, Vector3.UP, 0.22, 0.075, MeshLib.glow(Color(0.5, 1.0, 0.7), 0.9)).node()
	_gem.position = Vector3(0.36, 1.32, -0.98)
	add_child(_gem)
	_wheel = Node3D.new()
	var g: MeshLib = MeshLib.new().gloss(0.9)
	g.tube(Vector3(0, 0, -0.02), Vector3(0, 0, 0.02), 0.13, 0.13, 10, brass)
	for i: int in 8:
		var a: float = TAU * i / 8.0
		g.box(Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * 0.15), Vector3(0.07, 0.05, 0.04), brass.darkened(0.1))
	_wheel.add_child(g.ink(0.006).node())
	_wheel.position = Vector3(-0.36, 0.42, -0.73)
	add_child(_wheel)
	var t: Label3D = MeshLib.text("YOUR SHINIES", 0.075, Color(0.80, 0.88, 0.78))
	t.position = Vector3(0, 0.945, -0.715)
	add_child(t)
	_count = MeshLib.text("0", 0.17, Color(1, 0.86, 0.42))
	_count.position = Vector3(0, 0.79, -0.715)
	add_child(_count)
	_solids()
	_coin_pile()
	var hop: Area3D = Area3D.new()
	hop.collision_layer = 0
	hop.collision_mask = 2
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cy: CylinderShape3D = CylinderShape3D.new()
	cy.radius = RIM - 0.02
	cy.height = 0.20
	cs.shape = cy
	hop.add_child(cs)
	hop.position.y = 0.12
	add_child(hop)
	hop.body_entered.connect(_took)
	_shown = float(Game.coins)
	Game.changed.connect(_changed)
	_changed()


func _solids() -> void:
	var sb: StaticBody3D = StaticBody3D.new()
	add_child(sb)
	for i: int in 14:
		var a: float = TAU * i / 14.0
		var cs: CollisionShape3D = CollisionShape3D.new()
		var b: BoxShape3D = BoxShape3D.new()
		b.size = Vector3(0.13, HEIGHT + 0.04, 0.33)
		cs.shape = b
		sb.add_child(cs)
		cs.transform = Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * (RIM + 0.08), HEIGHT * 0.5, sin(a) * (RIM + 0.08)))
	for d: Array in [[Vector3(1.2, 1.32, 0.52), Vector3(0, 0.66, -0.98)], [Vector3(0.5, 0.2, 0.44), Vector3(0.86, 0.10, -0.44)]]:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var b: BoxShape3D = BoxShape3D.new()
		b.size = d[0]
		cs.shape = b
		cs.position = d[1]
		sb.add_child(cs)


func _coin_pile() -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = MeshLib.new().gloss(1.0).tube(Vector3(0, -0.008, 0), Vector3(0, 0.008, 0), 0.040, 0.040, 8, MeshLib.glow(Color(1.0, 0.80, 0.28), 0.18)).mesh()
	mm.instance_count = 90
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 4
	for i: int in 90:
		var h: float = 0.205 + 0.0016 * i
		var w: float = 0.19 * (1.0 - i / 130.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.5, 0.5), r.randf() * TAU, r.randf_range(-0.5, 0.5))), Vector3(0.86 + r.randf_range(-w, w) * 1.1, h, -0.44 + r.randf_range(-w, w))))
	_coins = MultiMeshInstance3D.new()
	_coins.multimesh = mm
	add_child(_coins)


func _took(o: Node3D) -> void:
	if not o is Loose or (o as Loose).in_hand or o.is_queued_for_deletion():
		return
	var l: Loose = o
	_streak = _streak + 1 if _since < 0.9 else 0
	_since = 0.0
	_pulse = 1.0
	var c: Color = Game.ITEMS[l.id]["color"]
	MeshLib.burst(get_parent(), l.global_position + Vector3.UP * 0.06, Vector3.UP, 8, c, 0.022, 2.6, 6.0, 0.6)
	MeshLib.burst(get_parent(), to_global(Vector3(0.80, 0.46, -0.66)), to_global(Vector3(0.9, 0.0, -0.3)) - to_global(Vector3(0.8, 0.46, -0.66)), clampi(1 + Game.value_of(l.id) / 12, 1, 8), Color(1.0, 0.82, 0.3), 0.045, 1.6, 7.0, 0.55)
	Sfx.play("sell", l.global_position, 0.0, 0.0, minf(2.0, 1.0 + 0.045 * _streak))   # climbs like a scale while you pour
	if Game.value_of(l.id) >= 26:
		Sfx.play("coin", to_global(Vector3(0.8, 0.4, -0.6)), -3.0)
	Game.sell_one(l.id)
	l.collect()


func _changed() -> void:
	_coins.multimesh.visible_instance_count = clampi(int(sqrt(float(Game.coins)) * 1.6), 0, 90)


func _process(dt: float) -> void:
	_since += dt
	_pulse = maxf(0.0, _pulse - dt * 2.5)
	_gem.scale = Vector3.ONE * (1.0 + 0.45 * _pulse)
	_gem.rotation.y += dt * (0.4 + 9.0 * _pulse)
	_wheel.rotation.z += dt * 10.0 * _pulse
	if absf(_shown - Game.coins) > 0.5:   # the number rolls up like a counter
		_shown = move_toward(lerpf(_shown, float(Game.coins), 1.0 - exp(-6.0 * dt)), float(Game.coins), dt * 8.0)
	else:
		_shown = float(Game.coins)
	_count.text = str(roundi(_shown))
