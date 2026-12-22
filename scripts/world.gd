class_name World
extends Node3D
## Puts everything in the cave: ore, stones, lanterns, mushrooms and the camp.

const STONE_RESPAWN: float = 120.0
const SIGNS: Dictionary = {"pebble": "PEBBLE HOLLOW", "nook": "MOSSY NOOK", "amber": "AMBER FALLS", "grotto": "GLOW GROTTO", "star": "STAR VAULT"}

var data: Dictionary
var player: Player
var env: Environment
var _zone: String = ""
var _keeper: Node3D
var _time: float = 0.0
var _fog: Dictionary = {
	"camp": Color(0.34, 0.24, 0.20), "pebble": Color(0.27, 0.25, 0.17), "nook": Color(0.24, 0.26, 0.18),
	"amber": Color(0.32, 0.17, 0.12), "grotto": Color(0.12, 0.32, 0.38), "star": Color(0.36, 0.22, 0.44),
}


func v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _ready() -> void:
	data = (load("res://cave/props.json") as JSON).data
	add_child((load("res://cave/cave.scn") as PackedScene).instantiate())
	_environment()
	for o: Dictionary in data["ores"]:
		var ore: Ore = Ore.new()
		ore.id = o["t"]
		ore.out = v3(o["n"])
		add_child(ore)
		ore.global_transform = Transform3D(MeshLib.up_basis(ore.out, randf() * TAU), v3(o["p"]) + ore.out * 0.03)
	for s: Dictionary in data["stones"]:
		_stone(s["t"], v3(s["p"]))
	_lanterns()
	_shrooms()
	_roof_crystals()
	_camp()


func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.07, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.9, 0.8)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_density = 0.014
	env.fog_light_color = _fog["camp"]
	env.fog_sky_affect = 0.0
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _stone(id: String, p: Vector3) -> void:
	var l: Loose = Loose.make(id)
	l.freeze = true
	add_child(l)
	l.global_position = p + Vector3.UP * 0.05
	l.rotation.y = randf() * TAU
	l.gone.connect(func() -> void:
		get_tree().create_timer(STONE_RESPAWN).timeout.connect(_stone.bind(id, p)))


func _multi(m: ArrayMesh, xfs: Array[Transform3D]) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)


func _lanterns() -> void:
	var m: MeshLib = MeshLib.new()
	var iron: Color = MeshLib.matte(Color(0.32, 0.27, 0.27))
	m.tube(Vector3(0, 0, 0.0), Vector3(0, 0.02, 0.42), 0.03, 0.022, 5, iron)
	m.tube(Vector3(0, 0, 0.40), Vector3(0, -0.12, 0.40), 0.008, 0.008, 4, iron)
	m.tube(Vector3(0, -0.12, 0.40), Vector3(0, -0.19, 0.40), 0.03, 0.11, 6, iron)
	m.tube(Vector3(0, -0.19, 0.40), Vector3(0, -0.40, 0.40), 0.085, 0.075, 6, Color(1.0, 0.76, 0.36, 1.6))
	m.tube(Vector3(0, -0.40, 0.40), Vector3(0, -0.44, 0.40), 0.10, 0.09, 6, iron)
	var xfs: Array[Transform3D] = []
	for l: Dictionary in data["lanterns"]:
		var n: Vector3 = v3(l["n"])
		var z: Vector3 = Vector3(n.x, 0, n.z).normalized()
		xfs.append(Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), v3(l["p"]) - z * 0.05))
	_multi(m.mesh(), xfs)


func _shrooms() -> void:
	var m: MeshLib = MeshLib.new()
	var cap: Color = Color(0.25, 0.88, 0.80, 0.55)
	m.tube(Vector3(0, -0.15, 0), Vector3(0.03, 0.78, 0), 0.13, 0.085, 7, Color(0.90, 0.93, 0.82, 0.25))
	for r: Array in [[0.74, 0.50, 0.86, 0.40], [0.86, 0.40, 0.97, 0.22], [0.97, 0.22, 1.02, 0.02]]:
		m.tube(Vector3(0.03, r[0], 0), Vector3(0.03, r[2], 0), r[1], r[3], 9, cap.lightened(float(r[0]) - 0.74))
	for i: int in 5:
		var a: float = TAU * i / 5.0 + 0.3
		m.blob(MeshLib.at(Vector3(0.03 + cos(a) * 0.33, 0.90, sin(a) * 0.33), Vector3(0.06, 0.03, 0.06)), 0.05, i, Color(1, 1, 0.9, 0.8), 0)
	var xfs: Array[Transform3D] = []
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	for s: Dictionary in data["shrooms"]:
		var k: float = float(s["s"])
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * k), v3(s["p"]))
		xfs.append(xf)
		if k > 0.8:   # big ones are solid, so you can climb and jump on them
			for part: Array in [[0.5, 0.26, 0.88], [0.11, 0.8, 0.38]]:
				var cs: CollisionShape3D = CollisionShape3D.new()
				var cy: CylinderShape3D = CylinderShape3D.new()
				cy.radius = float(part[0]) * k * 0.92
				cy.height = float(part[1]) * k
				cs.shape = cy
				body.add_child(cs)
				cs.global_position = xf.origin + Vector3.UP * float(part[2]) * k
	_multi(m.mesh(), xfs)


func _roof_crystals() -> void:
	for kind: String in ["star", "amber"]:
		var c: Color = Game.ITEMS[kind]["color"]
		var m: MeshLib = MeshLib.new()
		for i: int in 6:
			var a: float = TAU * i / 6.0
			var k: float = 0.0 if i == 0 else 0.22
			m.crystal(Vector3(cos(a) * k, -0.2, sin(a) * k), Vector3(cos(a) * k * 2.0, 1, sin(a) * k * 2.0), 1.0 if i == 0 else 0.45 + 0.09 * i, 0.13 if i == 0 else 0.08, MeshLib.glow(c, 0.7))
		var xfs: Array[Transform3D] = []
		for d: Dictionary in data["crystals"]:
			if d["c"] == kind:
				xfs.append(Transform3D(MeshLib.up_basis(v3(d["n"]), randf() * TAU).scaled(Vector3.ONE * float(d["s"])), v3(d["p"])))
		if not xfs.is_empty():
			_multi(m.mesh(), xfs)


func ground(p: Vector3, down: float = 8.0) -> Vector3:
	var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * down, 1))
	return h["position"] if not h.is_empty() else p


func _camp() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	_put(Boards.shop(), Vector3(-5.2, 0, -1.6), Vector3(0, 0, 1.2))
	_put(Boards.seller(), Vector3(5.2, 0, -1.6), Vector3(0, 0, 1.2))
	_put(Boards.tuning(), Vector3(-4.0, 0, 5.0), Vector3(0, 0, 1.2))
	_keeper = _mole()
	_put(_keeper, Vector3(-6.0, 0, 0.6), Vector3(0, 0, 1.5))
	var help: Node3D = Boards._board(2.3, 1.2, "HOW TO DIG")
	var how: Label3D = MeshLib.text("PUSH the ground and walls to move\nSqueeze GRIP to hold on, pull up to climb\nTRIGGER puts nearby stones in your pouch\nA or X: pickaxe      Hold B or Y: back to camp\n\nFind stones, sell them, buy a pickaxe!", 0.09)
	how.position = Vector3(0, 0.95, 0.045)
	help.add_child(how)
	_put(help, Vector3(2.7, 0, -2.4), Vector3(0, 0, 3.0))
	var sky: MeshInstance3D = MeshLib.new().tube(Vector3(0, 9.0, 1.5), Vector3(0, 9.1, 1.5), 3.2, 3.2, 14, Color(0.62, 0.86, 1.0, 1.2)).node()
	add_child(sky)
	var arch: MeshLib = MeshLib.new()
	for z: float in [-9.4, -12.2, -15.0]:
		var y: float = -1.0 - maxf(0.0, (-z - 6.0)) * 0.345
		for s: float in [-1.0, 1.0]:
			arch.box(MeshLib.at(Vector3(s * 1.55, y - 0.1, z), Vector3.ONE, Vector3(0, 0, s * 0.10)), Vector3(0.22, 3.2, 0.24), Boards.WOOD)
		arch.box(MeshLib.at(Vector3(0, y + 1.40, z)), Vector3(3.5, 0.26, 0.28), Boards.DARK)
	add_child(arch.node())
	var crates: MeshLib = MeshLib.new()
	for c: Array in [[Vector3(6.4, 0, 1.0), 0.7, 0.3], [Vector3(6.6, 0, 1.9), 0.55, 1.0], [Vector3(-2.2, 0, 6.6), 0.6, 0.5]]:
		var g: Vector3 = ground(c[0])
		var k: float = c[1]
		crates.box(MeshLib.at(g + Vector3.UP * k * 0.45, Vector3.ONE, Vector3(0, c[2], 0)), Vector3.ONE * k, Boards.WOOD)
		crates.box(MeshLib.at(g + Vector3.UP * k * 0.45, Vector3.ONE, Vector3(0, c[2], 0)), Vector3(k * 1.04, k * 0.16, k * 1.04), Boards.DARK)
		Boards._solid(self, Vector3.ONE * k, g + Vector3.UP * k * 0.45)
	add_child(crates.node())


## Stands n on the cave floor below p, facing the camp centre.
func _put(n: Node3D, p: Vector3, look: Vector3) -> void:
	var g: Vector3 = ground(p)
	add_child(n)
	var z: Vector3 = Vector3(look.x - g.x, 0, look.z - g.z).normalized()
	n.global_transform = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), g - Vector3.UP * 0.04)


## The shopkeeper. An original character: a mole in a mining hat.
func _mole() -> Node3D:
	var root: Node3D = Node3D.new()
	var m: MeshLib = MeshLib.new()
	var fur: Color = MeshLib.matte(Color(0.47, 0.32, 0.23))
	var belly: Color = MeshLib.matte(Color(0.80, 0.62, 0.45))
	var pink: Color = MeshLib.matte(Color(0.96, 0.60, 0.62))
	var ink: Color = MeshLib.matte(Color(0.10, 0.07, 0.09))
	m.blob(MeshLib.at(Vector3(0, 0.46, 0), Vector3(0.40, 0.48, 0.36)), 0.04, 3, fur)
	m.blob(MeshLib.at(Vector3(0, 0.42, 0.13), Vector3(0.28, 0.34, 0.27)), 0.03, 6, belly)
	m.blob(MeshLib.at(Vector3(0, 1.00, 0.04), Vector3(0.32, 0.29, 0.31)), 0.04, 8, fur)
	m.tube(Vector3(0, 0.95, 0.26), Vector3(0, 0.92, 0.48), 0.17, 0.08, 8, belly)
	m.blob(MeshLib.at(Vector3(0, 0.93, 0.49), Vector3(0.085, 0.07, 0.06)), 0.03, 2, pink)
	m.box(MeshLib.at(Vector3(0, 0.845, 0.36)), Vector3(0.07, 0.07, 0.02), MeshLib.matte(Color(1, 0.97, 0.9)))
	m.tube(Vector3(0, 1.10, 0.03), Vector3(0, 1.19, 0.02), 0.37, 0.33, 10, MeshLib.matte(Color(0.96, 0.72, 0.18)))
	m.tube(Vector3(0, 1.19, 0.02), Vector3(0, 1.36, 0.0), 0.32, 0.16, 10, MeshLib.matte(Color(0.96, 0.72, 0.18)))
	m.tube(Vector3(0, 1.23, 0.29), Vector3(0, 1.23, 0.36), 0.075, 0.065, 8, Color(1.0, 0.95, 0.75, 1.3))
	for s: float in [-1.0, 1.0]:
		m.blob(MeshLib.at(Vector3(s * 0.135, 1.04, 0.315), Vector3(0.036, 0.045, 0.026)), 0.0, 1, ink)
		m.blob(MeshLib.at(Vector3(s * 0.125, 1.055, 0.337), Vector3(0.012, 0.012, 0.008)), 0.0, 1, Color(1, 1, 1, 0.8), 0)
		m.tube(Vector3(s * 0.32, 0.68, 0.05), Vector3(s * 0.50, 0.46, 0.20), 0.10, 0.09, 7, fur)
		m.blob(MeshLib.at(Vector3(s * 0.53, 0.41, 0.24), Vector3(0.13, 0.13, 0.07)), 0.04, 4, pink)
		for i: int in 4:
			var o: Vector3 = Vector3(s * (0.44 + 0.055 * i), 0.33 + 0.012 * i, 0.25)
			m.tube(o, o + Vector3(s * 0.015 * (i - 1), -0.12, 0.05), 0.022, 0.003, 5, MeshLib.matte(Color(0.98, 0.93, 0.8)))
		m.blob(MeshLib.at(Vector3(s * 0.19, 0.05, 0.12), Vector3(0.14, 0.07, 0.20)), 0.04, 7, pink)
	root.add_child(m.node())
	var l: Label3D = MeshLib.text("Rubble", 0.09, Color(1, 0.8, 0.35))
	l.position = Vector3(0, 1.52, 0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(l)
	return root


func zone_at(p: Vector3) -> String:
	var best: String = "camp"
	var d: float = 1e9
	var rooms: Dictionary = data["rooms"]
	for k: String in rooms.keys():
		var r: Vector3 = v3(rooms[k]["r"])
		var e: float = ((p - v3(rooms[k]["c"])) / r).length() * minf(r.x, r.y)
		if e < d:
			d = e
			best = k
	return best


func _process(dt: float) -> void:
	_time += dt
	if _keeper:
		_keeper.scale = Vector3(1, 1.0 + 0.018 * sin(_time * 2.6), 1)
	if player == null:
		return
	var z: String = zone_at(player.head_pos())
	if z != _zone:
		if _zone != "" and SIGNS.has(z):
			Game.toast.emit(SIGNS[z])
		_zone = z
	env.fog_light_color = env.fog_light_color.lerp(_fog[z], minf(1.0, dt * 1.5))
