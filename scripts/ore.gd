class_name Ore
extends StaticBody3D
## Ore in the wall. Hits make it flash, shake and lose chips; the sound climbs until it bursts into pieces.

const RESPAWN: float = 45.0      ## seconds until it grows back

var id: String = "copper"
var big: bool = true            ## large nodes sit in a dark rock and drop more
var out: Vector3 = Vector3.UP   ## direction away from the wall
var hp: float = 1.0
var broken: bool = false
var _vis: MeshInstance3D
var _shape: CollisionShape3D
var _shake: float = 0.0
var _flash: float = 0.0
var _back: float = 0.0
var _grow: float = 1.0
static var _white: ShaderMaterial


func full_hp() -> float:
	return float(Game.ORES[id]["hp"]) * (1.0 if big else 0.6)


func reach() -> float:
	return 0.44 if big else 0.32


func _ready() -> void:
	add_to_group("ores")
	collision_layer = 1
	collision_mask = 0
	hp = full_hp()
	_vis = Models.node("ore_" + id + ("" if big else "_s"))
	_vis.visibility_range_end = 42.0
	add_child(_vis)
	_shape = CollisionShape3D.new()
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = 0.27 if big else 0.17
	_shape.shape = s
	_shape.position.y = 0.06
	add_child(_shape)
	set_process(false)


static func touching(tree: SceneTree, p: Vector3, extra: float = 0.0) -> Ore:
	for n: Node in tree.get_nodes_in_group("ores"):
		var o: Ore = n
		if not o.broken and (o.global_position + o.out * 0.10).distance_to(p) < o.reach() + extra:
			return o
	return null


## damage in stone-pickaxe hits, tier = how good the tool is.
func hit(damage: float, tier: int, at: Vector3) -> bool:
	if broken:
		return false
	set_process(true)
	if tier < int(Game.ORES[id]["tier"]):   # too hard: it just rings and sparks
		Sfx.play("too_hard", at, 0.0, 0.05)
		MeshLib.burst(get_parent(), at, out, 6, Color(1.0, 0.9, 0.55), 0.012, 4.0)
		_shake = 0.25
		return false
	hp -= damage
	_shake = 1.0
	_flash = 1.0
	var c: Color = Game.color_of(id)
	MeshLib.burst(get_parent(), at, out, 7, c, 0.034, 3.2)
	MeshLib.burst(get_parent(), at, out, 4, c.lightened(0.45), 0.018, 4.4, 8.0, 0.5)
	if hp > 0.001:
		var done: float = 1.0 - hp / full_hp()
		Sfx.play(Game.ORES[id]["sound"], at, 0.0, 0.04, 1.0 + 0.45 * done)
		Sfx.play("hit_low", at, -5.0, 0.06, 1.0 + 0.25 * done)
		return true
	shatter()
	return true


func shatter() -> void:
	broken = true
	_back = RESPAWN
	_flash = 0.0
	_vis.visible = false
	_shape.set_deferred("disabled", true)
	set_process(true)
	var c: Color = Game.color_of(id)
	var mid: Vector3 = global_position + out * 0.2
	Sfx.play("break_rock", mid, 3.0, 0.05)
	Sfx.play("break_glass" if Game.ORES[id]["sound"] == "hit_glass" else Game.ORES[id]["sound"], mid, 0.0, 0.05, 0.8)
	Sfx.play("pop", mid, -2.0)
	MeshLib.burst(get_parent(), mid, out, 20 if big else 12, c, 0.045, 4.2)
	MeshLib.burst(get_parent(), mid, out, 8, c.lightened(0.5), 0.024, 5.5, 6.0, 0.6)
	if big:
		MeshLib.burst(get_parent(), mid, out, 9, Color(0.27, 0.23, 0.31), 0.085, 2.8)
	for i: int in 4 if big else 2:
		var r: float = randf()
		var tag: String = ("_b" if r < 0.25 else ("_s" if r > 0.85 else "")) if big else ("_s" if r < 0.6 else "")
		var l: Loose = Loose.make(id + tag)
		get_parent().add_child(l)
		l.global_position = global_position + out * 0.34 + Vector3(randf_range(-0.14, 0.14), 0.08 * i, randf_range(-0.14, 0.14))
		l.rotation = Vector3(randf(), randf(), randf()) * TAU
		l.linear_velocity = out * randf_range(0.5, 1.1) + Vector3.UP * randf_range(0.6, 1.2) + Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
		l.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
		l.free_t = 2.2


func _process(dt: float) -> void:
	if _flash > 0.0:
		if _white == null:
			_white = MeshLib.material().duplicate()
			_white.set_shader_parameter("flash", 0.75)
		_flash -= dt * 14.0
		_vis.material_override = _white if _flash > 0.0 else null
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - dt * 5.5)
		var k: float = _shake * _shake
		_vis.position = Vector3(randf() - 0.5, 0, randf() - 0.5) * 0.055 * k
		_vis.scale = Vector3(1.0 + 0.05 * k, 1.0 - 0.10 * k, 1.0 + 0.05 * k)
	if broken:
		_back -= dt
		if _back <= 0.0:
			broken = false
			hp = full_hp()
			_vis.visible = true
			_shape.disabled = false
			_grow = 0.0
			MeshLib.burst(get_parent(), global_position + out * 0.12, out, 10, Color(0.62, 0.55, 0.52), 0.05, 1.6, 2.5, 0.9)
			MeshLib.burst(get_parent(), global_position + out * 0.16, out, 7, Game.color_of(id), 0.026, 2.4, 5.0, 0.7)
			Sfx.play("grow", global_position, -3.0)
	elif _grow < 1.0:   # pops back out of the wall, a little too big at first
		_grow = minf(1.0, _grow + dt * 1.8)
		_vis.scale = Vector3.ONE * (1.0 + 2.2 * pow(_grow - 1.0, 3.0) + 1.2 * pow(_grow - 1.0, 2.0))
	elif _shake <= 0.0 and _flash <= 0.0:
		_vis.position = Vector3.ZERO
		_vis.scale = Vector3.ONE
		set_process(false)
