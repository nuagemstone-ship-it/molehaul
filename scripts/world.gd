class_name World
extends Node3D
## Puts everything in the caves: ore, stones, light, water, plants, ropes and the camp where you start.

const STONE_RESPAWN: float = 120.0
## Which caves can be seen from which. Everything else is not drawn.
const NEXT: Dictionary = {"camp": ["hollow", "loft"], "hollow": ["camp", "lake", "grotto", "deep"], "lake": ["hollow", "falls", "crystal", "ice"], "grotto": ["hollow", "crystal", "forge"],
	"crystal": ["lake", "grotto", "deep", "ice"], "deep": ["hollow", "crystal", "forge", "vault"], "falls": ["lake"], "loft": ["camp"], "ice": ["lake", "crystal"], "forge": ["grotto", "deep"], "vault": ["deep"]}

var data: Dictionary
var player: Player
var env: Environment
var chute: Chute
var shop: Shop
var _zone: String = ""
var _under: bool = false
var _specks: CPUParticles3D
var _speck_mat: StandardMaterial3D
var _hz: Label3D
var _camp_buttons: Array[Node] = []
var _camp_root: Node3D
var _chunks: Array[MeshInstance3D] = []
var _cull_t: float = 0.0
var _groups: Array = []                # [node, middle, reach, cave]
var _fish: MultiMeshInstance3D
var _fish_home: Vector3
var _t: float = 0.0
var _fog_now: Color = Color(0.40, 0.29, 0.24)
var _fog_k: float = 0.012
var _key: Vector3 = Vector3(1.10, 0.90, 0.68)
var _shade: Vector3 = Vector3(0.46, 0.37, 0.42)
## fog, lit side, shaded side, speck colour, how the specks move (+ up, - down)
const MOOD: Dictionary = {
	"camp": [Color(0.40, 0.29, 0.24), Vector3(1.10, 0.90, 0.68), Vector3(0.46, 0.37, 0.42), Color(1.0, 0.86, 0.58), -0.03],
	"hollow": [Color(0.36, 0.33, 0.20), Vector3(1.05, 0.92, 0.66), Vector3(0.42, 0.40, 0.38), Color(1.0, 0.90, 0.60), -0.03],
	"lake": [Color(0.30, 0.58, 0.66), Vector3(0.86, 1.02, 1.02), Vector3(0.32, 0.50, 0.62), Color(0.70, 1.0, 1.0), 0.02],
	"falls": [Color(0.22, 0.46, 0.52), Vector3(0.90, 1.02, 0.98), Vector3(0.34, 0.50, 0.58), Color(0.80, 1.0, 1.0), 0.02],
	"grotto": [Color(0.16, 0.44, 0.48), Vector3(0.66, 1.02, 0.94), Vector3(0.26, 0.46, 0.60), Color(0.40, 1.0, 0.80), 0.10],
	"crystal": [Color(0.40, 0.33, 0.62), Vector3(0.98, 0.88, 1.08), Vector3(0.44, 0.38, 0.66), Color(0.90, 0.75, 1.0), 0.04],
	"deep": [Color(0.46, 0.28, 0.36), Vector3(1.06, 0.82, 0.78), Vector3(0.48, 0.34, 0.50), Color(1.0, 0.72, 0.62), 0.03],
	"ice": [Color(0.52, 0.72, 0.90), Vector3(0.96, 1.06, 1.20), Vector3(0.44, 0.56, 0.80), Color(0.92, 0.98, 1.0), -0.10],
	"forge": [Color(0.46, 0.20, 0.14), Vector3(1.24, 0.78, 0.52), Vector3(0.50, 0.26, 0.28), Color(1.0, 0.56, 0.18), 0.22],
	"vault": [Color(0.42, 0.28, 0.32), Vector3(1.10, 0.90, 0.72), Vector3(0.36, 0.26, 0.36), Color(1.0, 0.86, 0.50), 0.02],
	"loft": [Color(0.44, 0.31, 0.22), Vector3(1.10, 0.90, 0.66), Vector3(0.38, 0.28, 0.32), Color(1.0, 0.86, 0.55), -0.02],
}


func v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _ready() -> void:
	data = (load("res://cave/props.json") as JSON).data
	_camp_root = Node3D.new()
	add_child(_camp_root)
	var cave: Node = (load("res://cave/cave.scn") as PackedScene).instantiate()
	var rock: ShaderMaterial = ShaderMaterial.new()
	rock.shader = load("res://scripts/cave.gdshader")
	rock.set_shader_parameter("paint", load("res://cave/paint.res"))
	for c: Node in cave.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = rock
			_chunks.append(c)
	add_child(cave)
	_environment()
	for o: Dictionary in data["ores"]:
		var ore: Ore = Ore.new()
		ore.id = o["t"]
		ore.big = int(o["b"]) == 1
		ore.out = v3(o["n"])
		add_child(ore)
		ore.global_transform = Transform3D(MeshLib.up_basis(ore.out, randf() * TAU), v3(o["p"]) - ore.out * 0.03)
	for s: Dictionary in data["stones"]:
		_stone(s["t"], v3(s["p"]))
	_lanterns()
	_scatter("shrooms", ["shroom_0", "shroom_1", "shroom_2"], 48.0)
	_shroom_solids()
	_crystals()
	_scatter("plants", ["plant_0", "plant_1", "plant_2", "plant_3"], 30.0)
	_scatter("icicles", ["icicles"], 48.0)
	_scatter("basalt", ["basalt"], 48.0)
	_solids("basalt", 0.40, 0.80)
	_ropes()
	_water()
	_suns()
	_make_fish()
	Game.restarted.connect(_restart)
	_camp()


func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _fog_now
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_density = _fog_k
	env.fog_light_color = _fog_now
	env.fog_sky_affect = 1.0
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# a few drifting specks around you: pollen, dust, spores, snow or sparks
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
	_specks.amount = 50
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


## Many copies in few draw calls. Split into areas so far-away ones are skipped. lights = the cave light at each copy.
func _multi(m: Mesh, xfs: Array[Transform3D], reach: float = 48.0, lights: Array[Color] = []) -> void:
	var cells: Dictionary = {}
	for i: int in xfs.size():
		var k: Vector3i = Vector3i((xfs[i].origin / 20.0).floor())
		if not cells.has(k):
			cells[k] = []
		(cells[k] as Array).append(i)
	for k: Vector3i in cells.keys():
		var list: Array = cells[k]
		var mid: Vector3 = Vector3.ZERO
		for i: int in list:
			mid += xfs[i].origin / list.size()
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = not lights.is_empty()
		mm.mesh = m
		mm.instance_count = list.size()
		for j: int in list.size():
			var xf: Transform3D = xfs[list[j]]
			xf.origin -= mid
			mm.set_instance_transform(j, xf)
			mm.set_instance_color(j, Color.WHITE)
			if not lights.is_empty():
				mm.set_instance_custom_data(j, lights[list[j]])
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = mid
		add_child(mi)
		_group(mi, mid, reach)


func _group(n: Node3D, mid: Vector3, reach: float) -> void:
	_groups.append([n, mid, reach, zone_at(mid)])


## The big crystals in the roof. They light the camp and the lake, with rays of light under them. No sky anywhere.
func _suns() -> void:
	for d: Dictionary in data["suns"]:
		var p: Vector3 = v3(d["p"])
		var gold: bool = d["c"] == "gold"
		var mi: MeshInstance3D = Models.node("sun_" + str(d["c"]), p + Vector3.DOWN * 0.15)
		add_child(mi)
		_group(mi, p, 60.0)
		_shaft(p + Vector3.DOWN * 1.2, 9.6 if gold else 21.0, 0.7, 4.0 if gold else 4.6, Vector3(1.0, 0.86, 0.56) if gold else Vector3(0.62, 0.90, 1.0))


func _light(d: Dictionary) -> Color:
	var l: Array = d.get("l", [0.8, 0.8, 0.8])
	return Color(float(l[0]), float(l[1]), float(l[2]), 1.0)


func _scatter(list: String, kinds: Array, reach: float) -> void:
	for kind: int in kinds.size():
		if not ResourceLoader.exists("res://models/%s.res" % kinds[kind]):
			continue
		var xfs: Array[Transform3D] = []
		var li: Array[Color] = []
		for d: Dictionary in data[list]:
			if int(d.get("k", 0)) == kind:
				var lean: Vector3 = Vector3(randf_range(-0.07, 0.07), randf() * TAU, randf_range(-0.07, 0.07))
				xfs.append(Transform3D(Basis.from_euler(lean) * Basis.from_scale(Vector3.ONE * float(d["s"])), v3(d["p"])))
				li.append(_light(d))
		if not xfs.is_empty():
			_multi(Models.get_mesh(kinds[kind]), xfs, reach, li)


## Upright things you can bump into and climb.
func _solids(list: String, radius: float, height: float) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	for d: Dictionary in data[list]:
		var k: float = float(d["s"])
		_pillar(body, Transform3D(Basis.IDENTITY, v3(d["p"]) + Vector3.UP * height * 0.5 * k), radius * k, height * k)


func _pillar(body: StaticBody3D, xf: Transform3D, r: float, h: float) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cy: CylinderShape3D = CylinderShape3D.new()
	cy.radius = r
	cy.height = h
	cs.shape = cy
	body.add_child(cs)
	cs.transform = xf


func _lanterns() -> void:
	var xfs: Array[Transform3D] = []
	for l: Dictionary in data["lanterns"]:
		var n: Vector3 = v3(l["n"])
		var z: Vector3 = Vector3(n.x, 0, n.z).normalized()
		xfs.append(Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), v3(l["p"]) - z * 0.05))
	_multi(Models.get_mesh("lantern"), xfs)


func _shroom_solids() -> void:   # climb the stems, jump on the caps
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	for s: Dictionary in data["shrooms"]:
		var k: float = float(s["s"])
		if k > 0.8:
			var tall: float = [1.0, 0.82, 1.15][int(s["k"])]
			var wide: float = [1.0, 1.2, 0.8][int(s["k"])]
			_pillar(body, Transform3D(Basis.IDENTITY, v3(s["p"]) + Vector3(0.03, 0.83 * tall, 0) * k), 0.48 * wide * k, 0.26 * k)
			_pillar(body, Transform3D(Basis.IDENTITY, v3(s["p"]) + Vector3(0.03, 0.36 * tall, 0) * k), 0.10 * k, 0.80 * tall * k)


func _crystals() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	for kind: String in ["frost", "opal", "star", "violet"]:
		var xfs: Array[Transform3D] = []
		var li: Array[Color] = []
		for d: Dictionary in data["crystals"]:
			if d["c"] == kind:
				var k: float = float(d["s"])
				var b: Basis = MeshLib.up_basis(v3(d["n"]), randf() * TAU)
				xfs.append(Transform3D(b * Basis.from_scale(Vector3.ONE * k), v3(d["p"])))
				li.append(_light(d))
				if k > 0.8:
					_pillar(body, Transform3D(b, v3(d["p"]) + b.y * 0.45 * k), 0.17 * k, 1.15 * k)
		if not xfs.is_empty():
			_multi(Models.get_mesh("crys_" + kind), xfs, 48.0, li)


## Ropes and vines hanging from the roof. Grip them to climb.
func _ropes() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)
	for kind: int in 2:
		var part: Array[Transform3D] = []
		var tops: Array[Transform3D] = []
		var ends: Array[Transform3D] = []
		for r: Dictionary in data["ropes"]:
			if int(r["v"]) != kind:
				continue
			var top: Vector3 = v3(r["t"])
			var h: float = float(r["h"])
			for i: int in int(ceilf(h)):
				part.append(Transform3D(Basis(Vector3.UP, i * 1.3) * Basis.from_scale(Vector3(1, minf(1.0, h - i), 1)), top + Vector3.DOWN * i))
			tops.append(Transform3D(Basis(Vector3.UP, randf() * TAU), top))
			ends.append(Transform3D(Basis(Vector3.UP, randf() * TAU), top + Vector3.DOWN * h))
			_pillar(body, Transform3D(Basis.IDENTITY, top + Vector3.DOWN * h * 0.5), 0.035, h)
		var n: String = "rope" if kind == 0 else "vine"
		_multi(Models.get_mesh(n), part)
		_multi(Models.get_mesh(n + "_top"), tops)
		_multi(Models.get_mesh(n + "_end"), ends)


func _water() -> void:
	var paint: Texture2D = load("res://cave/paint.res")
	var tint: Dictionary = {"lake": [Vector3(0.36, 0.90, 0.84), Vector3(0.05, 0.32, 0.54)], "camp": [Vector3(0.50, 0.90, 0.92), Vector3(0.16, 0.48, 0.62)],
		"grotto": [Vector3(0.30, 0.95, 0.72), Vector3(0.05, 0.36, 0.42)], "deep": [Vector3(0.50, 0.98, 0.66), Vector3(0.10, 0.40, 0.36)], "hollow": [Vector3(0.52, 0.86, 0.74), Vector3(0.18, 0.42, 0.44)], "lava": [Vector3(1.0, 0.80, 0.24), Vector3(0.95, 0.30, 0.06)]}
	for i: int in (data["water"] as Array).size():
		var w: Dictionary = data["water"][i]
		var lava: bool = int(w["lava"]) == 1
		var mt: ShaderMaterial = ShaderMaterial.new()
		mt.shader = load("res://scripts/lava.gdshader" if lava else "res://scripts/water.gdshader")
		mt.set_shader_parameter("paint", paint)
		mt.set_shader_parameter("shallow", tint[w["name"]][0])
		mt.set_shader_parameter("deep", tint[w["name"]][1])
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = load("res://cave/water%d.res" % i)
		mi.material_override = mt
		add_child(mi)
		_group(mi, v3(w["c"]), 60.0)
		if lava:
			Sfx.place_loop(self, "loop_lava", Vector3(float(w["c"][0]), float(w["y"]) + 0.5, float(w["c"][2])), -5.0, 18.0)
	for f: Dictionary in data["falls"]:
		_fall(f, paint)


## A waterfall that comes out of the rock, bends over the lip, and ends in a ring of foam.
func _fall(f: Dictionary, paint: Texture2D) -> void:
	var top: Vector3 = v3(f["p"])
	var h: float = top.y - float(f["b"])
	var d: Vector3 = v3(f["d"]).normalized()
	var wide: float = float(f["w"])
	var side: Vector3 = Vector3.UP.cross(d).normalized()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at: Callable = func(u: float, v: float) -> Vector3:
		var bulge: float = 0.20 * cos((u - 0.5) * 2.8)
		if v < 0.0:   # inside the rock, running to the edge
			return side * (u - 0.5) * wide * 1.15 - d * float(f["k"]) * (-v) + Vector3.UP * (0.10 - 0.10 * (1.0 + v)) + d * bulge * (1.0 + v)
		return side * (u - 0.5) * wide * (1.15 - 0.30 * minf(1.0, v * 5.0) + 0.42 * v) + d * (sqrt(v) * 0.60 + bulge) + Vector3.DOWN * h * v
	for y: int in range(-3, 14):
		for x: int in 6:
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var v: float = (y + c.y) / (3.0 if y < 0 else 14.0)
				st.set_uv(Vector2((x + c.x) / 6.0, v if v >= 0.0 else v * 0.10))
				st.set_normal(d)
				st.add_vertex(at.call((x + c.x) / 6.0, v))
	var mt: ShaderMaterial = ShaderMaterial.new()
	mt.shader = load("res://scripts/waterfall.gdshader")
	mt.set_shader_parameter("paint", paint)
	mt.set_shader_parameter("height", h)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mt
	mi.position = top
	add_child(mi)
	_group(mi, top, 60.0)
	var foot: Vector3 = Vector3(top.x, float(f["b"]) + 0.06, top.z) + d * 0.72
	var ring: SurfaceTool = SurfaceTool.new()   # foam
	ring.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 20:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var a: float = TAU * (i + c.x) / 20.0
			ring.set_uv(Vector2((i + c.x) / 20.0, c.y))
			ring.set_normal(Vector3.UP)
			ring.add_vertex((side * cos(a) * (wide * 0.62 + 0.75 * c.y) + d * sin(a) * (0.35 + 0.80 * c.y)) * (0.3 + 0.7 * c.y))
	var fm: ShaderMaterial = ShaderMaterial.new()
	fm.shader = load("res://scripts/foam.gdshader")
	fm.set_shader_parameter("paint", paint)
	var fi: MeshInstance3D = MeshInstance3D.new()
	fi.mesh = ring.commit()
	fi.material_override = fm
	fi.position = foot
	add_child(fi)
	_group(fi, foot, 45.0)
	var spray: CPUParticles3D = CPUParticles3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.10
	sm.height = 0.20
	sm.radial_segments = 6
	sm.rings = 3
	var spm: StandardMaterial3D = StandardMaterial3D.new()
	spm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spm.albedo_color = Color(0.90, 1.0, 1.0)
	sm.material = spm
	spray.mesh = sm
	spray.amount = int(10 + wide * 6)
	spray.lifetime = 0.8
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(absf(side.x) * wide * 0.55 + 0.1, 0.03, absf(side.z) * wide * 0.55 + 0.1)
	spray.direction = Vector3.UP + d * 0.5
	spray.spread = 40.0
	spray.initial_velocity_min = 0.7
	spray.initial_velocity_max = 2.0
	spray.gravity = Vector3(0, -6, 0)
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0, 0.4))
	shrink.add_point(Vector2(0.3, 1))
	shrink.add_point(Vector2(1, 0))
	spray.scale_amount_curve = shrink
	spray.position = foot
	add_child(spray)
	_group(spray, foot, 40.0)
	Sfx.place_loop(self, "loop_fall", foot + Vector3.UP * 0.5, -3.0 if wide > 1.5 else -13.0, 28.0 if wide > 1.5 else 10.0)


func _level(p: Vector3, lava: int) -> float:
	for w: Dictionary in data["water"]:
		var y: float = w["y"]
		if int(w["lava"]) != lava or p.y > y + 1.2 or p.y < y - 8.0:
			continue
		var i: int = roundi((p.x - float(w["x0"])) / float(w["st"]))
		var j: int = roundi((p.z - float(w["z0"])) / float(w["st"]))
		if i < 0 or j < 0 or i >= int(w["nx"]) or j >= int(w["nz"]):
			continue
		var d: float = w["d"][i * int(w["nz"]) + j]
		if d > 0.05 and p.y > y - d - 0.8:
			return y
	return -INF


## How high the water stands at p, or -INF where there is none.
func water_level(p: Vector3) -> float:
	return _level(p, 0)


func lava_level(p: Vector3) -> float:
	return _level(p, 1) if p.y < -50.0 else -INF


func ground_sound(p: Vector3) -> String:
	match _zone:
		"ice": return "step_snow"
		"hollow", "grotto", "camp": return "step_soil"
	return "step_rock"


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
	add_child(mi)
	_group(mi, top + Vector3.DOWN * h * 0.6, 46.0)


func _make_fish() -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Models.get_mesh("fish")
	mm.instance_count = 9
	_fish = MultiMeshInstance3D.new()
	_fish.multimesh = mm
	_fish.custom_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 8, 24))
	_fish_home = Vector3(38, -18.0, -40)
	_fish.position = _fish_home
	add_child(_fish)
	_group(_fish, _fish_home, 26.0)


func _swim_fish() -> void:
	for i: int in 9:
		var r: float = 3.2 + 0.75 * (i % 4)
		var a: float = _t * (0.32 + 0.05 * (i % 3)) * (1.0 if i % 2 == 0 else -1.0) + i * 0.7
		var p: Vector3 = Vector3(cos(a) * r, 0.5 * sin(_t * 0.5 + i) - 0.18 * (i % 5), sin(a) * r * 0.8)
		var ahead: Vector3 = Vector3(-sin(a), 0.1 * cos(_t * 0.5 + i), cos(a) * 0.8) * (1.0 if i % 2 == 0 else -1.0)
		_fish.multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(-ahead, Vector3.UP) * Basis(Vector3.UP, 0.22 * sin(_t * 9.0 + i)) * Basis.from_scale(Vector3.ONE * (0.9 + 0.2 * (i % 3))), p))


## The rock floor under p, looking through mushrooms, ropes and boards.
func ground(p: Vector3, down: float = 8.0) -> Vector3:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * down, 1)
	var skip: Array[RID] = []
	for i: int in 6:
		q.exclude = skip
		var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if h.is_empty():
			break
		if (h["collider"] as Node).name == "Cave":
			return h["position"]
		skip.append(h["rid"])
	return p


## Stands n on the floor below p, facing look.
func _put(n: Node3D, p: Vector3, look: Vector3, sink: float = 0.05) -> Node3D:
	var g: Vector3 = ground(p)
	if p.y == 0.0 and Vector2(p.x, p.z).length() < 12.0:
		for i: int in range(1, 25):   # on top of a boulder? step aside until it stands on the floor
			if g.y < -2.3 and g.y > -4.2:
				break
			g = ground(p + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * 0.25 * sqrt(float(i)) * 1.6)
	(_camp_root if Vector2(p.x, p.z).length() < 19.0 and p.y > -4.0 else self).add_child(n)
	var z: Vector3 = Vector3(look.x - g.x, 0, look.z - g.z).normalized()
	n.global_transform = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), g - Vector3.UP * sink)
	return n


## A model standing on the ground, solid if it gets a box.
func _thing(model: String, p: Vector3, look: Vector3, size: float = 1.0, box: Vector3 = Vector3.ZERO) -> Node3D:
	var n: Node3D = Node3D.new()
	n.add_child(Models.node(model, Vector3.ZERO, Vector3.ZERO, Vector3.ONE * size))
	if box != Vector3.ZERO:
		Boards.solid(n, box * size, Vector3(0, box.y * 0.5 * size, 0))
	return _put(n, p, look, 0.03)


## Camp: a warm cave under a big sun crystal. You start here, shop here and sell here.
func _camp() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var mid: Vector3 = Vector3(0, 0, 3.0)
	chute = Chute.new()
	_put(chute, Vector3(4.7, 0, -2.0), mid)
	shop = Shop.new()
	shop.world = self
	_put(shop, Vector3(-4.9, 0, -1.9), mid)
	_put(Boards.help(), Vector3(2.3, 0, -5.6), Vector3(0, 0, 2.0))
	_put(Boards.ore_chart(), Vector3(7.4, 0, 1.4), Vector3(0, 0, 1.8))
	var tune: Node3D = _put(Boards.tuning(), Vector3(-7.0, 0, 3.2), Vector3(0, 0, 2.6))
	_hz = tune.find_child("Hz", true, false)
	_put(Station.make("chest", self), Vector3(-5.2, 0, 6.4), Vector3(0, 0, 3.0))
	_put(Station.make("reset", self), Vector3(-2.6, 0, 9.0), Vector3(0, 0, 3.0))
	_put(Station.make("bell", self), Vector3(0.6, 0, 9.2), Vector3(0, 0, 3.0))
	_put(Npc.make("rubble", "Rubble\nshopkeeper", player), Vector3(-7.0, 0, -0.7), Vector3(0, 0, 2.6))
	var pip: Node3D = _put(Npc.make("pip", "Pip\nhigh five?", player, 0.92), Vector3(2.0, 0, 7.6), Vector3(0.2, 0, 3.2))
	pip.scale = Vector3.ONE * 0.80
	for t: Array in [[Vector3(-8.4, 0, 6.4), Vector3(-2, 0, 4), 0], [Vector3(4.6, 0, 8.6), Vector3(1, 0, 4), 2]]:
		_thing("tent_%d" % int(t[2]), t[0], t[1], 1.0, Vector3(1.4, 1.0, 1.9))
	for c: Array in [["crate", Vector3(7.0, 0, -2.9), 0.60, 0.3], ["crate", Vector3(7.5, 0, -2.1), 0.48, 1.0], ["cask", Vector3(2.9, 0, -3.6), 1.0, 0.0], ["crate", Vector3(-7.6, 0, -2.4), 0.56, 0.4], ["cask", Vector3(-3.2, 0, -3.9), 1.0, 0.4], ["cask", Vector3(-8.2, 0, -1.6), 0.9, 0.0]]:
		var at: Vector3 = c[1]
		_thing(c[0], at, at + Vector3(sin(float(c[3])), 0, cos(float(c[3]))), c[2], Vector3(1.0, 0.95, 1.0) if c[0] == "crate" else Vector3(0.52, 0.66, 0.52))
	var fire: Vector3 = ground(Vector3(3.2, 0, 5.4))
	_thing("fire", Vector3(3.2, 0, 5.4), mid)
	for a: float in [0.2, 2.0, 5.0]:
		_thing("seat", Vector3(fire.x + cos(a) * 1.3, 0, fire.z + sin(a) * 1.3), fire, 0.9, Vector3(0.96, 0.28, 0.28))
	Sfx.place_loop(self, "loop_fire", fire + Vector3.UP * 0.3, -6.0, 11.0)
	_flame(fire)
	_mine_track()
	var moss: Npc = Npc.make("moss", "Moss\nlikes mushrooms", player, 1.1)
	_put(moss, Vector3(-27, -20, -42), Vector3(-20, 0, -40))
	for s: Array in [[Vector3(-1.9, 0, -7.8), Vector3(0.2, 0, 0), [["Pebble Hollow", 1.0]]],
			[Vector3(3.2, -5, -25.5), Vector3(0, 0, -20), [["Turquoise Lake", 1.0], ["Glow Grotto", -1.0], ["Long Drop", -1.0]]],
			[Vector3(27.5, -10, -53.5), Vector3(34, 0, -48), [["Crystal Caverns", 1.0]]],
			[Vector3(43.0, -10, -52.0), Vector3(38, 0, -46), [["Frost Hollow", 1.0]]],
			[Vector3(-28, -20, -54), Vector3(-32, 0, -48), [["Crystal Caverns", 1.0]]],
			[Vector3(-34.0, -19, -52.0), Vector3(-32, 0, -46), [["Ember Forge", -1.0]]],
			[Vector3(6.5, -46, -66), Vector3(0, 0, -72), [["Star Mines", 1.0]]]]:
		_put(Boards.signpost(s[2]), s[0], s[1])
	_camp_buttons = get_tree().get_nodes_in_group("push_buttons")
	_spawn_gear()


## Rails and timber frames into the first tunnel, with a minecart that really stands on the rails.
func _mine_track() -> void:
	for z: float in [-11.0, -13.8, -16.6]:
		_camp_root.add_child(Models.node("frame", Vector3(0, -1.0 - (-z - 10.0) * 0.38, z)))
	var ties: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	var way: Array[Vector3] = []
	for i: int in 18:
		way.append(ground(Vector3(0.15, -0.2 - 0.28 * i, -6.8 - 0.72 * i), 6.0) + Vector3.UP * 0.02)
	for _k: int in 3:   # iron the bumps out, so the track lies flat
		for i: int in range(1, 17):
			way[i].y = maxf(way[i].y, (way[i - 1].y + way[i].y + way[i + 1].y) / 3.0)
	for i: int in 18:
		ties.append(Transform3D(Basis(Vector3.UP, 0.04 * (i % 3)), way[i]))
		if i > 0:
			var d: Vector3 = way[i] - way[i - 1]
			rails.append(Transform3D(Basis.looking_at(d.normalized(), Vector3.UP) * Basis.from_scale(Vector3(1, 1, d.length() * 1.03)), (way[i] + way[i - 1]) * 0.5))
	_multi(Models.get_mesh("tie"), ties, 40.0)
	_multi(Models.get_mesh("rail"), rails, 40.0)
	var on: Transform3D = Transform3D(rails[1].basis.orthonormalized(), rails[1].origin)
	var cart: Node3D = Node3D.new()
	cart.add_child(Models.node("cart"))
	Boards.solid(cart, Vector3(0.95, 0.66, 1.15), Vector3(0, 0.36, 0))
	_camp_root.add_child(cart)
	cart.global_transform = Transform3D(on.basis, on.origin + on.basis.y * (0.1225 + 0.035))   # top of the rail + the wheels


func _flame(at: Vector3) -> void:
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
	fi.position = at + Vector3.UP * 0.10
	_camp_root.add_child(fi)


# --- your things --------------------------------------------------------------

func _spawn_gear() -> void:
	for d: Dictionary in Game.gear_saved:
		var g: Gear = Gear.make(str(d["k"]))
		g.player = player
		add_child(g)
		g.fill_from(d)
		var s: String = str(d.get("s", ""))
		if s == "hand":
			s = "back" if g.kind == "bag" and Game.worn == null else "belt0"
		if s == "back" and g.kind == "bag" and Game.worn == null:
			g.to_back()
		elif s.begins_with("belt") and g.kind != "bag":
			var i: int = clampi(int(s.trim_prefix("belt")), 0, 1)
			if player.belt(i) != null:
				i = 1 - i
			if player.belt(i) == null:
				g.to_belt(i)
			else:
				g.global_position = player.spawn + Vector3(1, 0, -1)
		elif d.has("p"):
			var q: Array = d.get("q", [0, 0, 0, 1])
			g.global_transform = Transform3D(Basis(Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])).normalized()), v3(d["p"]) + Vector3.UP * 0.02)
		else:
			g.global_position = player.spawn + Vector3(1, 0, -1)
	Game.gear_saved = []
	Game.changed.emit()


func _restart() -> void:
	for n: Node in get_tree().get_nodes_in_group("gear"):
		(n as Gear).leave()
		n.queue_free()
	Game.worn = null
	for n: Node in get_tree().get_nodes_in_group("loose"):
		if not (n as Loose).freeze:
			n.queue_free()
	_spawn_gear()
	Sfx.play("fanfare", player.spawn, 0.0, 0.0)
	player.go_home()


# --- every frame --------------------------------------------------------------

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


## Draws only the cave you are in and the ones next to it, so the headset never works for things behind rock.
func _cull(head: Vector3) -> void:
	var near: Array = NEXT.get(_zone, []) as Array
	var far: Dictionary = {}
	for n: String in near:
		for m: String in NEXT[n]:
			far[m] = true
	for c: MeshInstance3D in _chunks:
		var d: float = ((c.get_meta("corner") as Vector3) + Vector3.ONE * 8.0).distance_to(head)
		var reach: float = 0.0
		for r: String in c.get_meta("rooms"):
			reach = maxf(reach, 64.0 if r == _zone else (52.0 if r in near else (32.0 if far.has(r) else 0.0)))
		c.visible = d < reach
	for g: Array in _groups:
		var r: String = g[3]
		var reach: float = minf(float(g[2]) + 6.0, 64.0 if r == _zone else (46.0 if r in near else (26.0 if far.has(r) else 0.0)))
		(g[0] as Node3D).visible = (g[1] as Vector3).distance_to(head) < reach
	_camp_root.visible = _zone in ["camp", "loft"] or (_zone == "hollow" and head.distance_to(Vector3(0, -3, -8)) < 34.0)


func _process(dt: float) -> void:
	if player == null:
		return
	_t += dt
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
	_cull_t -= dt
	if _cull_t <= 0.0:
		_cull_t = 0.12
		_cull(head)
	if z == "lake" and _fish.visible:
		_swim_fish()
	var level: float = water_level(head)
	var under: bool = head.y < level - 0.02
	if under != _under:
		Sfx.under_water(under)
	var mood: Array = MOOD[z]
	var goal: Color = Color(0.10, 0.46, 0.56) if under else mood[0]
	var k: float = 1.0 if under != _under else minf(1.0, dt * 1.6)
	_under = under
	_fog_now = _fog_now.lerp(goal, k)
	_fog_k = lerpf(_fog_k, 0.10 if under else 0.012, k)
	env.fog_light_color = _fog_now
	env.background_color = _fog_now
	env.fog_density = _fog_k
	_key = _key.lerp(mood[1] * (Vector3(0.55, 0.95, 1.05) if under else Vector3.ONE), k)
	_shade = _shade.lerp(mood[2], k)
	MeshLib.material().set_shader_parameter("key_color", _key)
	MeshLib.material().set_shader_parameter("shade_color", _shade)
	_specks.global_position = head
	_speck_mat.albedo_color = _speck_mat.albedo_color.lerp(Color((mood[3] as Color).r, (mood[3] as Color).g, (mood[3] as Color).b, 0.75), minf(1.0, dt))
	_specks.gravity = Vector3(0, float(mood[4]) * 0.5, 0)
