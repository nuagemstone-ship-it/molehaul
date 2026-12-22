class_name World
extends Node3D
## Puts everything in the caves: ore, stones, light, water, plants, ropes and the camp.

const STONE_RESPAWN: float = 120.0

var data: Dictionary
var player: Player
var env: Environment
var chute: Chute
var _zone: String = ""
var _under: bool = false
var _specks: CPUParticles3D
var _speck_mat: StandardMaterial3D
var _hz: Label3D
var _camp_buttons: Array[Node] = []
var _camp_root: Node3D
var _fog_now: Color = Color(0.4, 0.28, 0.22)
var _key: Vector3 = Vector3(1.05, 0.86, 0.66)
var _shade: Vector3 = Vector3(0.36, 0.28, 0.34)
## fog, lit side, shaded side, speck colour, how the specks move (+ up, - down)
const MOOD: Dictionary = {
	"camp": [Color(0.46, 0.30, 0.22), Vector3(1.10, 0.86, 0.62), Vector3(0.50, 0.37, 0.40), Color(1.0, 0.82, 0.50), -0.03],
	"hollow": [Color(0.38, 0.32, 0.20), Vector3(1.05, 0.90, 0.64), Vector3(0.44, 0.40, 0.38), Color(1.0, 0.90, 0.60), -0.03],
	"lake": [Color(0.32, 0.60, 0.66), Vector3(0.86, 1.02, 1.02), Vector3(0.32, 0.50, 0.62), Color(0.70, 1.0, 1.0), 0.02],
	"falls": [Color(0.22, 0.46, 0.52), Vector3(0.90, 1.02, 0.98), Vector3(0.34, 0.50, 0.58), Color(0.80, 1.0, 1.0), 0.02],
	"grotto": [Color(0.18, 0.48, 0.52), Vector3(0.66, 1.02, 0.94), Vector3(0.26, 0.46, 0.60), Color(0.40, 1.0, 0.80), 0.10],
	"crystal": [Color(0.46, 0.38, 0.66), Vector3(0.98, 0.88, 1.08), Vector3(0.44, 0.38, 0.66), Color(0.90, 0.75, 1.0), 0.04],
	"deep": [Color(0.56, 0.34, 0.42), Vector3(1.06, 0.82, 0.78), Vector3(0.50, 0.35, 0.50), Color(1.0, 0.72, 0.62), 0.03],
	"vault": [Color(0.46, 0.30, 0.34), Vector3(1.10, 0.90, 0.72), Vector3(0.36, 0.26, 0.36), Color(1.0, 0.86, 0.50), 0.02],
	"loft": [Color(0.48, 0.32, 0.22), Vector3(1.10, 0.90, 0.66), Vector3(0.38, 0.28, 0.32), Color(1.0, 0.86, 0.55), -0.02],
}


func v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _ready() -> void:
	data = (load("res://cave/props.json") as JSON).data
	var cave: Node = (load("res://cave/cave.scn") as PackedScene).instantiate()
	var rock: ShaderMaterial = ShaderMaterial.new()
	rock.shader = load("res://scripts/cave.gdshader")
	rock.set_shader_parameter("paint", load("res://cave/paint.res"))
	for c: Node in cave.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = rock
	add_child(cave)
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
	_crystals()
	_plants()
	_ropes()
	_water()
	_shaft(Vector3(0, 15.0, 2.5), 17.0, 1.5, 3.4, Vector3(1.0, 0.90, 0.68))
	_shaft(Vector3(38, 15.0, -42), 30.0, 2.0, 4.6, Vector3(0.62, 0.90, 1.0))
	_camp()


func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _fog_now
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_density = 0.012
	env.fog_light_color = _fog_now
	env.fog_sky_affect = 1.0
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# a few drifting specks around you: dust, spores or crystal glitter
	_specks = CPUParticles3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.022, 0.022)
	_speck_mat = StandardMaterial3D.new()
	_speck_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_speck_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_speck_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_speck_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_speck_mat.albedo_color = Color(1, 0.85, 0.5, 0.7)
	q.material = _speck_mat
	_specks.mesh = q
	_specks.amount = 46
	_specks.lifetime = 7.0
	_specks.preprocess = 6.0
	_specks.local_coords = false
	_specks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_specks.emission_box_extents = Vector3(6, 3, 6)
	_specks.gravity = Vector3.ZERO
	_specks.direction = Vector3(1, 0.3, 0)
	_specks.spread = 180.0
	_specks.initial_velocity_min = 0.04
	_specks.initial_velocity_max = 0.16
	var grow: Curve = Curve.new()
	for p: Vector2 in [Vector2(0, 0), Vector2(0.2, 1), Vector2(0.8, 1), Vector2(1, 0)]:
		grow.add_point(p)
	_specks.scale_amount_curve = grow
	add_child(_specks)


func _stone(id: String, p: Vector3) -> void:
	var l: Loose = Loose.make(id)
	l.freeze = true
	add_child(l)
	l.global_position = p + Vector3.UP * 0.05
	l.rotation.y = randf() * TAU
	l.gone.connect(func() -> void:
		get_tree().create_timer(STONE_RESPAWN).timeout.connect(_stone.bind(id, p)))


## Many copies in few draw calls. Split into areas so far-away ones are skipped.
func _multi(m: ArrayMesh, xfs: Array[Transform3D], reach: float = 48.0) -> void:
	var cells: Dictionary = {}
	for xf: Transform3D in xfs:
		var k: Vector3i = Vector3i((xf.origin / 22.0).floor())
		if not cells.has(k):
			cells[k] = []
		(cells[k] as Array).append(xf)
	for k: Vector3i in cells.keys():
		var list: Array = cells[k]
		var mid: Vector3 = Vector3.ZERO
		for xf: Transform3D in list:
			mid += xf.origin / list.size()
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = list.size()
		for i: int in list.size():
			var xf: Transform3D = list[i]
			xf.origin -= mid
			mm.set_instance_transform(i, xf)
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = mid
		mi.visibility_range_end = reach
		add_child(mi)


func _lanterns() -> void:
	var m: MeshLib = MeshLib.new()
	var iron: Color = MeshLib.matte(Color(0.36, 0.28, 0.28))
	m.box(MeshLib.at(Vector3(0, 0, 0.03)), Vector3(0.14, 0.26, 0.08), Boards.DARK)
	m.box(MeshLib.at(Vector3(0, 0.05, 0.24), Vector3.ONE, Vector3(-0.08, 0, 0)), Vector3(0.06, 0.06, 0.42), Boards.WOOD)
	m.tube(Vector3(0, 0.05, 0.40), Vector3(0, -0.10, 0.40), 0.007, 0.007, 4, iron)
	m.gloss(0.8)
	m.tube(Vector3(0, -0.10, 0.40), Vector3(0, -0.18, 0.40), 0.03, 0.12, 6, iron)
	m.tube(Vector3(0, -0.39, 0.40), Vector3(0, -0.44, 0.40), 0.11, 0.095, 6, iron)
	for i: int in 6:
		var a: float = TAU * i / 6.0
		m.tube(Vector3(cos(a) * 0.09, -0.18, 0.40 + sin(a) * 0.09), Vector3(cos(a) * 0.085, -0.39, 0.40 + sin(a) * 0.085), 0.009, 0.009, 4, iron)
	m.ink(0.006)
	m.gloss(0.0).tube(Vector3(0, -0.18, 0.40), Vector3(0, -0.39, 0.40), 0.078, 0.070, 6, Color(1.0, 0.74, 0.34, 1.5))
	var xfs: Array[Transform3D] = []
	for l: Dictionary in data["lanterns"]:
		var n: Vector3 = v3(l["n"])
		var z: Vector3 = Vector3(n.x, 0, n.z).normalized()
		xfs.append(Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), v3(l["p"]) - z * 0.05))
	_multi(m.mesh(), xfs)


func _shrooms() -> void:
	var caps: Array[Color] = [Color(0.18, 0.80, 0.70, 0.40), Color(0.26, 0.56, 0.95, 0.40), Color(0.62, 0.40, 0.95, 0.40)]
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	for kind: int in 3:
		var m: MeshLib = MeshLib.new()
		var c: Color = caps[kind]
		var tall: float = [1.0, 0.82, 1.15][kind]
		var wide: float = [1.0, 1.2, 0.8][kind]
		var stem: Color = Color(0.88, 0.90, 0.80, 0.10)
		m.tube(Vector3(0, -0.15, 0), Vector3(0.02, 0.35 * tall, 0.01), 0.15, 0.085, 9, stem)
		m.tube(Vector3(0.02, 0.35 * tall, 0.01), Vector3(0.05, 0.76 * tall, 0), 0.085, 0.075, 9, stem.lightened(0.05))
		m.tube(Vector3(0.04, 0.50 * tall, 0), Vector3(0.04, 0.54 * tall, 0), 0.10, 0.15, 9, stem.darkened(0.08))   # ring
		m.gloss(0.25)
		var y: float = 0.70 * tall
		for r: Array in [[0.0, 0.46, 0.07, 0.50], [0.07, 0.50, 0.17, 0.43], [0.17, 0.43, 0.26, 0.28], [0.26, 0.28, 0.32, 0.03]]:
			m.tube(Vector3(0.05, y + float(r[0]), 0), Vector3(0.05, y + float(r[2]), 0), float(r[1]) * wide, float(r[3]) * wide, 12, c.lightened(float(r[0]) * 0.7))
		m.ink(0.008)
		m.gloss(0.0).tube(Vector3(0.05, y - 0.010, 0), Vector3(0.05, y - 0.004, 0), 0.40 * wide, 0.44 * wide, 12, Color(0.75, 1.0, 0.90, 0.65))   # glowing gills
		for i: int in 8:
			var a: float = TAU * i / 8.0 * 1.6
			var k: float = (0.20 + 0.16 * (i % 3) * 0.5) * wide
			m.blob(MeshLib.at(Vector3(0.05 + cos(a) * k, y + 0.285 - k * k * 0.75 / wide, sin(a) * k), Vector3(0.055, 0.022, 0.055) * (0.7 + 0.2 * (i % 3))), 0.05, i, Color(1, 1, 0.92, 0.75), 0)
		var xfs: Array[Transform3D] = []
		for s: Dictionary in data["shrooms"]:
			if int(s["k"]) != kind:
				continue
			var k: float = float(s["s"])
			var xf: Transform3D = Transform3D(Basis.from_euler(Vector3(randf_range(-0.08, 0.08), randf() * TAU, randf_range(-0.08, 0.08))).scaled(Vector3.ONE * k), v3(s["p"]))
			xfs.append(xf)
			if k > 0.8:   # solid: climb the stems, jump on the caps
				for part: Array in [[0.48 * wide, 0.26, 0.83 * tall], [0.10, 0.8 * tall, 0.36 * tall]]:
					var cs: CollisionShape3D = CollisionShape3D.new()
					var cy: CylinderShape3D = CylinderShape3D.new()
					cy.radius = float(part[0]) * k
					cy.height = float(part[1]) * k
					cs.shape = cy
					body.add_child(cs)
					cs.global_transform = Transform3D(xf.basis.orthonormalized(), xf * Vector3(0.03, float(part[2]), 0))
		if not xfs.is_empty():
			_multi(m.mesh(), xfs)


func _crystals() -> void:
	var cols: Dictionary = {"frost": Color(0.42, 0.76, 1.0), "opal": Color(0.48, 0.96, 0.74), "star": Color(1.0, 0.52, 0.86), "violet": Color(0.66, 0.46, 1.0)}
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	for kind: String in cols.keys():
		var c: Color = cols[kind]
		var m: MeshLib = MeshLib.new()
		m.gloss(1.0)
		var r: RandomNumberGenerator = RandomNumberGenerator.new()
		r.seed = hash(kind)
		m.crystal(Vector3(0, -0.2, 0), Vector3(0.05, 1, 0.02), 1.35, 0.17, MeshLib.glow(c, 0.42))
		for i: int in 8:
			var a: float = TAU * i / 8.0 * 1.62
			var k: float = r.randf_range(0.12, 0.34)
			m.crystal(Vector3(cos(a) * k, -0.16, sin(a) * k), Vector3(cos(a) * (0.35 + k * 1.6), 1, sin(a) * (0.35 + k * 1.6)), r.randf_range(0.42, 0.98), r.randf_range(0.055, 0.11), MeshLib.glow(c.lerp(Color.WHITE, r.randf() * 0.25).darkened(r.randf() * 0.15), 0.42))
		m.ink(0.010, Color(0.20, 0.12, 0.30, 0.0))
		var xfs: Array[Transform3D] = []
		for d: Dictionary in data["crystals"]:
			if d["c"] == kind:
				var k: float = float(d["s"])
				var xf: Transform3D = Transform3D(MeshLib.up_basis(v3(d["n"]), randf() * TAU).scaled(Vector3.ONE * k), v3(d["p"]))
				xfs.append(xf)
				if k > 0.8:
					var cs: CollisionShape3D = CollisionShape3D.new()
					var cy: CylinderShape3D = CylinderShape3D.new()
					cy.radius = 0.17 * k
					cy.height = 1.15 * k
					cs.shape = cy
					body.add_child(cs)
					cs.global_transform = Transform3D(xf.basis.orthonormalized(), xf * Vector3(0, 0.45, 0))
		if not xfs.is_empty():
			_multi(m.mesh(), xfs)


func _plants() -> void:
	for kind: int in 2:
		var m: MeshLib = MeshLib.new()
		if kind == 0:   # grass tuft
			for i: int in 9:
				var a: float = TAU * i / 9.0
				var l: float = 0.20 + 0.07 * (i % 3)
				m.tube(Vector3(cos(a) * 0.03, -0.02, sin(a) * 0.03), Vector3(cos(a) * 0.11, l, sin(a) * 0.11), 0.015, 0.0, 3, Color(0.42, 0.66, 0.26, 0.05).lightened(0.05 * (i % 4)))
		else:           # curled fern
			for i: int in 6:
				var a: float = TAU * i / 6.0
				var d: Vector3 = Vector3(cos(a), 0, sin(a))
				var g: Color = Color(0.26, 0.58, 0.40, 0.08).lightened(0.05 * (i % 3))
				m.box(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.95), d * 0.10 + Vector3.UP * 0.11), Vector3(0.24, 0.012, 0.055), g)
				m.box(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.10), d * 0.25 + Vector3.UP * 0.215), Vector3(0.18, 0.010, 0.040), g.lightened(0.08))
		var xfs: Array[Transform3D] = []
		for d: Dictionary in data["plants"]:
			if int(d["k"]) == kind:
				xfs.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * float(d["s"])), v3(d["p"])))
		_multi(m.mesh(), xfs, 26.0)


## Ropes and vines hanging from the roof. Grip them to climb.
func _ropes() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	for kind: int in 2:
		var m: MeshLib = MeshLib.new()
		if kind == 0:
			m.tube(Vector3(0, 0, 0), Vector3(0, -1.0, 0), 0.030, 0.030, 6, MeshLib.matte(Color(0.80, 0.64, 0.40)))
			for i: int in 2:
				m.blob(MeshLib.at(Vector3(0, -0.25 - 0.5 * i, 0), Vector3(0.058, 0.045, 0.058)), 0.08, i, MeshLib.matte(Color(0.72, 0.54, 0.32)), 0)
		else:
			m.tube(Vector3(0, 0, 0), Vector3(0.025, -0.5, 0.01), 0.030, 0.032, 6, MeshLib.matte(Color(0.34, 0.54, 0.28)))
			m.tube(Vector3(0.025, -0.5, 0.01), Vector3(0, -1.0, 0), 0.032, 0.030, 6, MeshLib.matte(Color(0.34, 0.54, 0.28)))
			for i: int in 4:
				var a: float = 2.1 * i
				m.box(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.55), Vector3(cos(a) * 0.085, -0.14 - 0.24 * i, sin(a) * 0.085)), Vector3(0.13, 0.010, 0.075), Color(0.44, 0.72, 0.34, 0.08))
		m.ink(0.005)
		var xfs: Array[Transform3D] = []
		for r: Dictionary in data["ropes"]:
			if int(r["v"]) != kind:
				continue
			var top: Vector3 = v3(r["t"])
			var h: float = float(r["h"])
			for i: int in int(ceilf(h)):
				var part: float = minf(1.0, h - i)
				xfs.append(Transform3D(Basis(Vector3.UP, i * 1.3) * Basis.from_scale(Vector3(1, part, 1)), top + Vector3.DOWN * i))
			var cs: CollisionShape3D = CollisionShape3D.new()
			var cy: CylinderShape3D = CylinderShape3D.new()
			cy.radius = 0.035
			cy.height = h
			cs.shape = cy
			cs.position = top + Vector3.DOWN * h * 0.5
			body.add_child(cs)
		_multi(m.mesh(), xfs)


func _water() -> void:
	var paint: Texture2D = load("res://cave/paint.res")
	var tint: Dictionary = {"lake": [Vector3(0.36, 0.90, 0.84), Vector3(0.05, 0.32, 0.54)], "camp": [Vector3(0.50, 0.90, 0.92), Vector3(0.16, 0.48, 0.62)],
		"grotto": [Vector3(0.30, 0.95, 0.72), Vector3(0.05, 0.36, 0.42)], "deep": [Vector3(0.50, 0.98, 0.66), Vector3(0.10, 0.40, 0.36)], "hollow": [Vector3(0.52, 0.86, 0.74), Vector3(0.18, 0.42, 0.44)]}
	for i: int in (data["water"] as Array).size():
		var w: Dictionary = data["water"][i]
		var mt: ShaderMaterial = ShaderMaterial.new()
		mt.shader = load("res://scripts/water.gdshader")
		mt.set_shader_parameter("paint", paint)
		mt.set_shader_parameter("shallow", tint[w["name"]][0])
		mt.set_shader_parameter("deep", tint[w["name"]][1])
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = load("res://cave/water%d.res" % i)
		mi.material_override = mt
		mi.visibility_range_end = 60.0
		add_child(mi)
	for f: Dictionary in data["falls"]:
		var top: Vector3 = v3(f["p"])
		var h: float = top.y - float(f["b"])
		var d: Vector3 = v3(f["d"]).normalized()
		var wide: float = float(f["w"])
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var side: Vector3 = Vector3.UP.cross(d).normalized()
		for y: int in 14:
			for x: int in 5:
				for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
					var u: float = (x + c.x) / 5.0
					var v: float = (y + c.y) / 14.0
					st.set_uv(Vector2(u, v))
					st.set_normal(d)
					st.add_vertex(side * (u - 0.5) * wide * (0.82 + 0.3 * v) + d * (sqrt(v) * 0.55 + 0.16 * cos((u - 0.5) * 2.6)) + Vector3.DOWN * h * v)
		var mt: ShaderMaterial = ShaderMaterial.new()
		mt.shader = load("res://scripts/waterfall.gdshader")
		mt.set_shader_parameter("paint", paint)
		mt.set_shader_parameter("height", h)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mt
		mi.position = top
		mi.visibility_range_end = 60.0
		add_child(mi)
		var spray: CPUParticles3D = CPUParticles3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.09
		sm.height = 0.18
		sm.radial_segments = 6
		sm.rings = 3
		var spm: StandardMaterial3D = StandardMaterial3D.new()
		spm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spm.albedo_color = Color(0.90, 1.0, 1.0)
		sm.material = spm
		spray.mesh = sm
		spray.amount = int(8 + wide * 5)
		spray.lifetime = 0.8
		spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		spray.emission_box_extents = Vector3(absf(side.x) * wide * 0.5 + 0.1, 0.03, absf(side.z) * wide * 0.5 + 0.1)
		spray.direction = Vector3.UP + d * 0.5
		spray.spread = 40.0
		spray.initial_velocity_min = 0.7
		spray.initial_velocity_max = 1.9
		spray.gravity = Vector3(0, -6, 0)
		var shrink: Curve = Curve.new()
		shrink.add_point(Vector2(0, 0.4))
		shrink.add_point(Vector2(0.3, 1))
		shrink.add_point(Vector2(1, 0))
		spray.scale_amount_curve = shrink
		spray.visibility_range_end = 40.0
		spray.position = Vector3(top.x, float(f["b"]) + 0.03, top.z) + d * 0.6
		add_child(spray)
		Sfx.place_loop(self, "loop_fall", spray.position + Vector3.UP * 0.5, -4.0 if wide > 1.5 else -14.0, 26.0 if wide > 1.5 else 10.0)


## How high the water stands at p, or -INF where there is none.
func water_level(p: Vector3) -> float:
	for w: Dictionary in data["water"]:
		var y: float = w["y"]
		if p.y > y + 1.2 or p.y < y - 8.0:
			continue
		var i: int = roundi((p.x - float(w["x0"])) / float(w["st"]))
		var j: int = roundi((p.z - float(w["z0"])) / float(w["st"]))
		if i < 0 or j < 0 or i >= int(w["nx"]) or j >= int(w["nz"]):
			continue
		var d: float = w["d"][i * int(w["nz"]) + j]
		if d > 0.05 and p.y > y - d - 0.8:
			return y
	return -INF


func _shaft(top: Vector3, h: float, r0: float, r1: float, tint: Vector3) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 16:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var a: float = TAU * (i + c.x) / 16.0
			var r: float = lerpf(r0, r1, c.y)
			st.set_uv(Vector2((i + c.x) / 16.0, c.y))
			st.set_normal(Vector3(cos(a), 0, sin(a)))
			st.add_vertex(Vector3(cos(a) * r, -h * c.y, sin(a) * r))
	var mt: ShaderMaterial = ShaderMaterial.new()
	mt.shader = load("res://scripts/shaft.gdshader")
	mt.set_shader_parameter("tint", tint)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mt
	mi.position = top
	mi.visibility_range_end = 45.0
	add_child(mi)
	var sky: MeshInstance3D = MeshLib.new().tube(top, top + Vector3.UP * 0.1, r0 * 2.2, r0 * 2.2, 14, Color(0.60, 0.86, 1.0, 1.3)).node()
	add_child(sky)


func ground(p: Vector3, down: float = 8.0) -> Vector3:
	var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * down, 1))
	return h["position"] if not h.is_empty() else p


## Stands n on the floor below p, facing look.
func _put(n: Node3D, p: Vector3, look: Vector3) -> void:
	var g: Vector3 = ground(p)
	if Vector2(p.x, p.z).length() < 10.5:
		_camp_root.add_child(n)
	else:
		add_child(n)
	var z: Vector3 = Vector3(look.x - g.x, 0, look.z - g.z).normalized()
	n.global_transform = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), g - Vector3.UP * 0.05)


func add_child_camp(n: Node3D) -> void:
	_camp_root.add_child(n)


func _camp() -> void:
	_camp_root = Node3D.new()
	add_child(_camp_root)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var fire: Vector3 = ground(Vector3(-2.2, 0, 2.2))
	chute = Chute.new()
	_put(chute, Vector3(4.6, 0, -2.2), Vector3(0, 0, 2.5))
	_put(Boards.shop("TOOL SHOP", ["pick", "pouch", "lamp", "magnet"]), Vector3(-5.4, 0, -3.2), Vector3(-0.5, 0, 1.6))
	_put(Boards.shop("GEAR SHOP", ["spring", "claws", "glider"]), Vector3(-7.0, 0, -0.9), Vector3(-0.5, 0, 1.2))
	_put(Boards.help(), Vector3(2.2, 0, -4.9), Vector3(0, 0, 2.5))
	_put(Boards.ore_chart(), Vector3(7.0, 0, 0.4), Vector3(0, 0, 1.6))
	var tune: Node3D = Boards.tuning()
	_put(tune, Vector3(-5.2, 0, 5.6), Vector3(0, 0, 2.0))
	_hz = tune.find_child("Hz", true, false)
	var rubble: Npc = Npc.new()
	rubble.title = "Rubble\nshopkeeper"
	rubble.player = player
	_put(rubble, Vector3(-6.7, 0, -2.6), Vector3(0, 0, 1.8))
	var pip: Npc = Npc.new()
	pip.title = "Pip\nhigh five?"
	pip.player = player
	pip.coat = Color(0.62, 0.48, 0.36)
	pip.hat = Color(0.36, 0.66, 0.86)
	pip.pudgy = 0.84
	_put(pip, Vector3(-3.6, 0, 3.6), Vector3(0, 0, 2.2))
	pip.scale = Vector3.ONE * 0.80
	var moss: Npc = Npc.new()
	moss.title = "Moss\nlikes mushrooms"
	moss.player = player
	moss.coat = Color(0.40, 0.42, 0.40)
	moss.hat = Color(0.44, 0.74, 0.40)
	moss.pudgy = 1.12
	_put(moss, Vector3(-27, -20, -42), Vector3(-20, 0, -40))
	for s: Array in [[Vector3(1.9, 0, -8.6), Vector3(0.6, 0, 0), [["Pebble Hollow", -1.0]]],
			[Vector3(3.2, -5, -25.5), Vector3(0, 0, -20), [["Turquoise Lake", 1.0], ["Glow Grotto", -1.0], ["Long Drop", -1.0]]],
			[Vector3(27.5, -10, -53.5), Vector3(34, 0, -48), [["Crystal Caverns", 1.0]]],
			[Vector3(-28, -20, -54), Vector3(-32, 0, -48), [["Crystal Caverns", 1.0]]],
			[Vector3(6.5, -46, -66), Vector3(0, 0, -72), [["Star Mines", 1.0]]]]:
		_put(Boards.signpost(s[2]), s[0], s[1])
	_decor(fire)
	Sfx.place_loop(self, "loop_fire", fire + Vector3.UP * 0.3, -9.0, 9.0)
	var flame: SurfaceTool = SurfaceTool.new()
	flame.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 3:
		var o: Vector3 = Vector3(cos(k * 2.1) * 0.08, 0, sin(k * 2.1) * 0.08) * float(k > 0)
		var big: float = [1.0, 0.62, 0.5][k]
		for i: int in 7:
			for y: int in 4:
				var r: Array[float] = [0.13, 0.17, 0.12, 0.055, 0.0]
				for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
					var a: float = TAU * (i + c.x) / 7.0
					var yy: int = y + int(c.y)
					flame.set_color(Color(yy / 4.0, 0, 0))
					flame.add_vertex((Vector3(cos(a) * r[yy], yy * 0.16, sin(a) * r[yy])) * big + o)
	var fm: ShaderMaterial = ShaderMaterial.new()
	fm.shader = load("res://scripts/flame.gdshader")
	var fi: MeshInstance3D = MeshInstance3D.new()
	fi.mesh = flame.commit()
	fi.material_override = fm
	fi.position = fire + Vector3.UP * 0.06
	add_child(fi)
	_camp_buttons = get_tree().get_nodes_in_group("push_buttons")


## Tents, crates, rails and all the bits that make camp feel lived in.
func _decor(fire: Vector3) -> void:
	var m: MeshLib = MeshLib.new()
	var log_c: Color = MeshLib.matte(Color(0.50, 0.32, 0.20))
	for i: int in 9:
		var a: float = TAU * i / 9.0
		m.blob(MeshLib.at(fire + Vector3(cos(a) * 0.34, 0.03, sin(a) * 0.34), Vector3(0.11, 0.08, 0.10)), 0.2, i, MeshLib.matte(Color(0.46, 0.40, 0.40)), 0)
	for i: int in 4:
		var a: float = TAU * i / 4.0 + 0.4
		m.tube(fire + Vector3(cos(a) * 0.24, 0.03, sin(a) * 0.24), fire + Vector3(-cos(a) * 0.05, 0.20, -sin(a) * 0.05), 0.042, 0.036, 6, log_c)
	for a: float in [0.6, 2.5, 4.3]:   # seats
		var c: Vector3 = ground(fire + Vector3(cos(a) * 1.35, 1.0, sin(a) * 1.35))
		var d: Vector3 = Vector3(-sin(a), 0, cos(a)) * 0.45
		m.tube(c - d + Vector3.UP * 0.11, c + d + Vector3.UP * 0.11, 0.13, 0.13, 8, log_c.lightened(0.05))
		Boards.solid(self, Vector3(0.24, 0.24, 0.95), c + Vector3.UP * 0.11, -a)
	for t: Array in [[Vector3(-8.2, 0, 3.4), 0.9, Color(0.86, 0.46, 0.30)], [Vector3(-3.6, 0, 7.6), 2.5, Color(0.32, 0.58, 0.62)], [Vector3(3.2, 0, 7.8), 3.5, Color(0.88, 0.70, 0.36)]]:
		var g: Vector3 = ground(t[0])
		var b: Basis = Basis(Vector3.UP, t[1])
		var c: Color = MeshLib.matte(t[2])
		for s: float in [-1.0, 1.0]:
			for i: int in 4:
				m.box(Transform3D(b * Basis(Vector3.BACK, s * 0.62), g + b * Vector3(s * 0.50, 0.62, -0.75 + 0.5 * i)), Vector3(0.045, 1.55, 0.49), c if i % 2 == 0 else c.lightened(0.28))
		m.box(Transform3D(b * Basis(Vector3.UP, PI / 4), g + b * Vector3(0, 0.02, 0.1)), Vector3(0.7, 0.05, 0.7), MeshLib.matte(Color(0.70, 0.60, 0.46)))
		m.tube(g + b * Vector3(0, 1.22, -1.1), g + b * Vector3(0, 1.22, 1.1), 0.035, 0.035, 6, Boards.DARK)
		Boards.solid(self, Vector3(1.5, 0.9, 1.9), g + Vector3.UP * 0.45, t[1])
	for c: Array in [[Vector3(7.4, 0, -2.4), 0.62, 0.3], [Vector3(7.9, 0, -1.6), 0.50, 1.0], [Vector3(7.5, 0.6, -2.2), 0.42, 0.9], [Vector3(-7.9, 0, -2.0), 0.55, 0.4], [Vector3(-3.9, 0, -4.6), 0.5, 0.7]]:
		var g: Vector3 = ground(Vector3((c[0] as Vector3).x, 0, (c[0] as Vector3).z))
		var k: float = c[1]
		var up: float = k * 0.46 + float((c[0] as Vector3).y) * 0.95
		for y: int in 3:
			m.box(MeshLib.at(g + Vector3.UP * (up - k / 3.0 + y * k / 3.0), Vector3.ONE, Vector3(0, c[2], 0)), Vector3(k, k / 3.0 - 0.02, k), Boards.WOOD.darkened(0.06 * y))
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			m.box(MeshLib.at(g + Vector3.UP * up + Basis(Vector3.UP, c[2]) * Vector3(q.x, 0, q.y) * k * 0.48, Vector3.ONE, Vector3(0, c[2], 0)), Vector3(0.09, k * 1.05, 0.09), Boards.DARK)
		Boards.solid(self, Vector3.ONE * k, g + Vector3.UP * up, c[2])
	for p: Vector3 in [Vector3(6.7, 0, -3.6), Vector3(-6.2, 0, 4.2)]:   # barrels
		var g: Vector3 = ground(p)
		m.tube(g, g + Vector3.UP * 0.32, 0.23, 0.28, 10, Boards.WOOD)
		m.tube(g + Vector3.UP * 0.32, g + Vector3.UP * 0.64, 0.28, 0.23, 10, Boards.WOOD.lightened(0.05))
		for y: float in [0.12, 0.50]:
			m.tube(g + Vector3.UP * y, g + Vector3.UP * (y + 0.05), 0.275, 0.28, 10, MeshLib.matte(Color(0.40, 0.36, 0.38)))
		Boards.solid(self, Vector3(0.48, 0.64, 0.48), g + Vector3.UP * 0.32)
	for z: float in [-11.0, -13.8, -16.6]:   # timber frames in the first tunnel
		var y: float = -1.0 - (-z - 10.0) * 0.38
		for s: float in [-1.0, 1.0]:
			m.box(MeshLib.at(Vector3(s * 1.75, y - 0.1, z), Vector3.ONE, Vector3(0, 0, s * 0.10)), Vector3(0.24, 3.7, 0.26), Boards.WOOD)
			m.box(MeshLib.at(Vector3(s * 1.25, y + 1.25, z), Vector3.ONE, Vector3(0, 0, s * 0.85)), Vector3(0.14, 0.95, 0.16), Boards.DARK)
		m.box(MeshLib.at(Vector3(0, y + 1.65, z)), Vector3(4.1, 0.28, 0.30), Boards.DARK)
	var prev: Vector3 = Vector3.ZERO
	for i: int in 16:   # mine rails
		var g: Vector3 = ground(Vector3(0.15, -0.2 - 0.30 * i, -7.6 - 0.72 * i), 6.0) + Vector3.UP * 0.03
		m.box(MeshLib.at(g, Vector3.ONE, Vector3(0, 0.05 * (i % 3), 0)), Vector3(1.0, 0.06, 0.15), Boards.DARK)
		if i > 0:
			for s: float in [-1.0, 1.0]:
				m.gloss(1.0).tube(prev + Vector3(s * 0.32, 0.05, 0), g + Vector3(s * 0.32, 0.05, 0), 0.024, 0.024, 4, MeshLib.matte(Color(0.50, 0.46, 0.50)))
			m.gloss(0.0)
		prev = g
	var cart: Vector3 = ground(Vector3(0.15, -0.2, -7.9)) + Vector3.UP * 0.12   # minecart with ore in it
	m.gloss(0.6)
	for s: float in [-1.0, 1.0]:
		m.box(MeshLib.at(cart + Vector3(s * 0.36, 0.33, 0), Vector3.ONE, Vector3(0, 0, -s * 0.16)), Vector3(0.05, 0.46, 0.94), MeshLib.matte(Color(0.44, 0.42, 0.48)))
		m.box(MeshLib.at(cart + Vector3(0, 0.33, s * 0.46), Vector3.ONE, Vector3(s * 0.12, 0, 0)), Vector3(0.74, 0.46, 0.05), MeshLib.matte(Color(0.48, 0.45, 0.50)))
		for z: float in [-0.28, 0.28]:
			m.tube(cart + Vector3(s * 0.29, 0.06, z), cart + Vector3(s * 0.35, 0.06, z), 0.13, 0.13, 9, MeshLib.matte(Color(0.34, 0.32, 0.36)))
	m.box(MeshLib.at(cart + Vector3(0, 0.12, 0)), Vector3(0.62, 0.06, 0.86), MeshLib.matte(Color(0.36, 0.34, 0.38)))
	var ids: Array[Color] = [Color(0.96, 0.48, 0.28, 0.12), Color(1.0, 0.78, 0.26, 0.2), Color(0.45, 0.80, 1.0, 0.35), Color(0.46, 0.40, 0.42, 0.0)]
	for i: int in 14:
		m.blob(MeshLib.at(cart + Vector3(0.24 * cos(i * 2.4) * (i % 3) * 0.5, 0.44 + 0.03 * (i % 4), 0.32 * sin(i * 2.4) * ((i + 1) % 3) * 0.5), Vector3.ONE * 0.12), 0.25, i, ids[i % 4], 0)
	Boards.solid(self, Vector3(0.8, 0.55, 1.0), cart + Vector3.UP * 0.3)
	m.gloss(0.0)
	add_child_camp(m.ink(0.008).node())
	m = MeshLib.new()
	var flags: Array[Color] = [Color(0.92, 0.42, 0.32), Color(1.0, 0.80, 0.36), Color(0.42, 0.76, 0.66), Color(0.50, 0.62, 0.92)]
	for f: Array in [[Vector3(-7.6, 1.5, -3.4), Vector3(4.8, 1.7, -4.0)], [Vector3(4.8, 1.7, -4.0), Vector3(7.4, 1.4, 3.6)], [Vector3(-7.6, 1.5, -3.4), Vector3(-6.4, 1.4, 6.0)]]:
		var a: Vector3 = f[0]
		var b: Vector3 = f[1]
		var last: Vector3 = a
		for i: int in range(1, 15):   # bunting
			var u: float = i / 14.0
			var q: Vector3 = a.lerp(b, u) + Vector3.DOWN * 0.8 * sin(PI * u)
			m.tube(last, q, 0.010, 0.010, 4, Boards.DARK)
			var mid: Vector3 = (last + q) * 0.5
			var dx: Vector3 = (q - last).normalized() * 0.13
			m.tri(mid - dx, mid + dx, mid + Vector3.DOWN * 0.26, mid + (b - a).cross(Vector3.UP), MeshLib.matte(flags[i % 4]))
			m.tri(mid - dx, mid + dx, mid + Vector3.DOWN * 0.26, mid - (b - a).cross(Vector3.UP), MeshLib.matte(flags[i % 4]))
			last = q
	for p: Vector3 in [Vector3(-7.6, 1.5, -3.4), Vector3(4.8, 1.7, -4.0), Vector3(7.4, 1.4, 3.6), Vector3(-6.4, 1.4, 6.0)]:
		var g: Vector3 = ground(p)
		m.tube(g, p + Vector3.UP * 0.1, 0.055, 0.045, 7, Boards.WOOD)
		Boards.solid(self, Vector3(0.12, p.y - g.y, 0.12), (p + g) * 0.5)
	add_child_camp(m.node())


func zone_at(p: Vector3) -> String:
	var best: String = "camp"
	var d: float = 1e9
	var rooms: Dictionary = data["rooms"]
	for k: String in rooms.keys():
		var r: Vector3 = v3(rooms[k]["r"])
		var e: float = (((p - v3(rooms[k]["c"])) / r).length() - 1.0) * minf(r.x, r.y)
		if e < d:
			d = e
			best = k
	return best


func _process(dt: float) -> void:
	if player == null:
		return
	var head: Vector3 = player.head_pos()
	var z: String = zone_at(head)
	if z != _zone:
		_zone = z
		Sfx.area(z)
		var here: bool = z == "camp"
		for b: Node in _camp_buttons:
			b.set_physics_process(here)
		if _hz:
			_hz.text = "screen: %d Hz" % Engine.physics_ticks_per_second
	_camp_root.visible = head.distance_to(Vector3(0, -2, 0)) < 34.0
	var level: float = water_level(head)
	var under: bool = head.y < level - 0.02
	var mood: Array = MOOD[z]
	var goal: Color = Color(0.10, 0.46, 0.56) if under else mood[0]
	var k: float = 1.0 if under != _under else minf(1.0, dt * 1.6)
	_under = under
	_fog_now = _fog_now.lerp(goal, k)
	env.fog_light_color = _fog_now
	env.background_color = _fog_now
	env.fog_density = 0.10 if under else 0.012
	_key = _key.lerp(mood[1] * (Vector3(0.55, 0.95, 1.05) if under else Vector3.ONE), k)
	_shade = _shade.lerp(mood[2], k)
	MeshLib.material().set_shader_parameter("key_color", _key)
	MeshLib.material().set_shader_parameter("shade_color", _shade)
	_specks.global_position = head
	_speck_mat.albedo_color = _speck_mat.albedo_color.lerp(Color((mood[3] as Color).r, (mood[3] as Color).g, (mood[3] as Color).b, 0.75), minf(1.0, dt))
	_specks.gravity = Vector3(0, float(mood[4]) * 0.5, 0)
