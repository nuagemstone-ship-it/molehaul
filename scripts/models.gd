class_name Models
extends RefCounted
## Everything modelled in Blender (tools/blender) lives in res://models. Get it here by name.

const HANDS: int = 2   ## visual layer of your hands and what they hold: the headlamp skips it
static var _cache: Dictionary = {}


static func get_mesh(n: String) -> ArrayMesh:
	if not _cache.has(n):
		var m: ArrayMesh = load("res://models/%s.res" % n)
		m.surface_set_material(0, MeshLib.material())
		_cache[n] = m
	return _cache[n]


static func node(n: String, p: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO, size: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = get_mesh(n)
	mi.transform = MeshLib.at(p, size, turn)
	return mi


static func json(n: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://models/%s.json" % n))
