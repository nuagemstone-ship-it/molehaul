class_name Chute
extends Node3D
## The selling station: a big open barrel. Whatever falls in gets counted and paid for.
## Throw a whole backpack in and it empties it and spits it back out.

const RIM: float = 0.62       ## inside radius
const HEIGHT: float = 0.40    ## low enough to tip a backpack over

var _count: Label3D
var _shown: float = 0.0
var _streak: int = 0
var _since: float = 9.0
var _gem: MeshInstance3D
var _pulse: float = 0.0
var _coins: MultiMeshInstance3D
var _wheel: MeshInstance3D
var _bag: Gear = null
var _bag_t: float = 0.0


func _ready() -> void:
	add_child(Models.node("sell_barrel"))
	add_child(Models.node("sell_machine"))
	_gem = Models.node("lamp_gem", Vector3(0.36, 1.47, -0.98))
	add_child(_gem)
	_wheel = Models.node("cog", Vector3(-0.36, 0.42, -0.71))
	add_child(_wheel)
	var t: Label3D = MeshLib.text("YOUR COINS", 0.085, Color(0.86, 0.92, 0.84))
	t.position = Vector3(0, 0.975, -0.700)
	add_child(t)
	_count = MeshLib.text("0", 0.19, Color(1, 0.86, 0.42))
	_count.position = Vector3(0, 0.805, -0.700)
	add_child(_count)
	var s: Label3D = MeshLib.text("SELL HERE", 0.10, Color(1, 0.92, 0.72))
	s.position = Vector3(0.10, 0.60, -0.732)
	add_child(s)
	Boards.near_only(self, 14.0)
	for i: int in 2:
		(get_child(i) as GeometryInstance3D).visibility_range_end = 0.0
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
	var lip: Area3D = Area3D.new()   # a backpack only has to come close to the rim, the barrel pulls it in
	lip.collision_layer = 0
	lip.collision_mask = 2
	var cs2: CollisionShape3D = CollisionShape3D.new()
	var cy2: CylinderShape3D = CylinderShape3D.new()
	cy2.radius = RIM
	cy2.height = 0.60
	cs2.shape = cy2
	lip.add_child(cs2)
	lip.position.y = 0.55
	add_child(lip)
	lip.body_entered.connect(func(o: Node3D) -> void:
		if o is Gear and (o as Gear).kind == "bag":
			_took(o))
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
	for d: Array in [[Vector3(1.2, 1.32, 0.52), Vector3(0, 0.66, -0.98)], [Vector3(0.58, 0.24, 0.5), Vector3(0.88, 0.12, -0.44)], [Vector3(RIM * 2.0, 0.06, RIM * 2.0), Vector3(0, 0.0, 0)]]:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var b: BoxShape3D = BoxShape3D.new()
		b.size = d[0]
		cs.shape = b
		cs.position = d[1]
		sb.add_child(cs)


func _coin_pile() -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Models.get_mesh("coin")
	mm.instance_count = 80
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 4
	for i: int in 80:
		var h: float = 0.255 + 0.0021 * i
		var w: float = 0.19 * (1.0 - i / 120.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.5, 0.5), r.randf() * TAU, r.randf_range(-0.5, 0.5))), Vector3(0.88 + r.randf_range(-w, w) * 1.1, h, -0.44 + r.randf_range(-w, w))))
	_coins = MultiMeshInstance3D.new()
	_coins.multimesh = mm
	add_child(_coins)


func _took(o: Node3D) -> void:
	if o.is_queued_for_deletion():
		return
	if o is Gear:
		var g: Gear = o
		if g.state == Gear.LOOSE and _bag == null and g != _bag:
			_bag = g
			_bag_t = 0.25
			g.freeze = true
		return
	if not o is Loose or (o as Loose).in_hand:
		return
	var l: Loose = o
	_pay(l.id, l.count, l.global_position)
	l.collect()


func _pay(id: String, count: int, at: Vector3) -> void:
	_streak = _streak + 1 if _since < 0.9 else 0
	_since = 0.0
	_pulse = 1.0
	var c: Color = Game.color_of(id)
	MeshLib.burst(get_parent(), at + Vector3.UP * 0.06, Vector3.UP, 8, c, 0.024, 2.6, 6.0, 0.6)
	MeshLib.burst(get_parent(), to_global(Vector3(0.82, 0.44, -0.62)), to_global(Vector3(0.9, 0.0, -0.3)) - to_global(Vector3(0.8, 0.46, -0.66)), clampi(1 + Game.value_of(id) * count / 12, 1, 8), Color(1.0, 0.82, 0.3), 0.045, 1.6, 7.0, 0.55)
	Sfx.play("sell", at, 0.0, 0.0, pow(2.0, minf(float([0, 2, 4, 7, 9][_streak % 5] + 12 * (_streak / 5)), 19.0) / 12.0) * 0.8)   # climbs a happy scale while you pour
	if Game.value_of(id) * count >= 24:
		Sfx.play("coin_drop", to_global(Vector3(0.8, 0.4, -0.6)), -3.0)
	Game.sell_one(id, count)


func _empty_bag(dt: float) -> void:
	if not is_instance_valid(_bag) or _bag.state != Gear.LOOSE:
		_bag = null
		return
	_bag.global_position = _bag.global_position.lerp(to_global(Vector3(0, 0.32, 0)), 1.0 - exp(-8.0 * dt))
	_bag.global_basis = _bag.global_basis.orthonormalized().slerp(global_basis * Basis(Vector3.RIGHT, PI), 1.0 - exp(-7.0 * dt))
	_bag_t -= dt
	if _bag_t > 0.0:
		return
	if not _bag.stuff.is_empty():
		_bag_t = 0.05
		var got: Array = _bag.take_out(maxi(1, ceili(_bag.count() / 45.0)))
		_pay(got[0], got[1], to_global(Vector3(0, 0.1, 0)))
		return
	var g: Gear = _bag   # empty: back out it comes, towards you
	_bag = null
	g.freeze = false
	g.linear_velocity = global_basis * Vector3(randf_range(-0.4, 0.4), 4.6, 2.3)
	g.angular_velocity = Vector3(3, 1, 0)
	Sfx.play("pop", to_global(Vector3(0, 0.4, 0)), 0.0, 0.05, 0.8)


func _changed() -> void:
	_coins.multimesh.visible_instance_count = clampi(int(sqrt(float(Game.coins)) * 1.6), 0, 80)


func _process(dt: float) -> void:
	_since += dt
	if _bag != null:
		_empty_bag(dt)
	_pulse = maxf(0.0, _pulse - dt * 2.5)
	_gem.scale = Vector3.ONE * (1.0 + 0.45 * _pulse)
	_gem.rotation.y += dt * (0.4 + 9.0 * _pulse)
	_wheel.rotation.z += dt * (0.15 + 10.0 * _pulse)
	if absf(_shown - Game.coins) > 0.5:   # the number rolls up like a counter
		_shown = move_toward(lerpf(_shown, float(Game.coins), 1.0 - exp(-6.0 * dt)), float(Game.coins), dt * 8.0)
	else:
		_shown = float(Game.coins)
	_count.text = str(roundi(_shown))
