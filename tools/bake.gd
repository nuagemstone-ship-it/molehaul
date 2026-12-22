extends SceneTree
## Turns cavegen.py's output (in res://tools/raw) into res://cave/cave.scn

func _init() -> void:
	var heads: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/raw/cave_chunks.json"))
	var data: PackedFloat32Array = FileAccess.get_file_as_bytes("res://tools/raw/cave.bin").to_float32_array()
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://scripts/cave.gdshader")
	var root: StaticBody3D = StaticBody3D.new()
	root.name = "Cave"
	var o: int = 0
	for h: Variant in heads:
		var n: int = int(h)
		var v: PackedVector3Array = PackedVector3Array()
		var nn: PackedVector3Array = PackedVector3Array()
		var c: PackedColorArray = PackedColorArray()
		var a: PackedVector2Array = PackedVector2Array()
		var b: PackedVector2Array = PackedVector2Array()
		for i: int in n:
			var j: int = i - i % 3 + [0, 2, 1][i % 3]
			var k: int = o + j * 12
			v.append(Vector3(data[k], data[k + 1], data[k + 2]))
			nn.append(Vector3(data[k + 3], data[k + 4], data[k + 5]))
			c.append(Color(data[k + 6], data[k + 7], data[k + 8]))
			a.append(Vector2(data[k + 9], data[k + 10]))
			b.append(Vector2(data[k + 11], 0))
		o += n * 12
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nn
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = a
		arr[Mesh.ARRAY_TEX_UV2] = b
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, mat)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = m
		root.add_child(mi)
		mi.owner = root
		var sh: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		sh.set_faces(v)
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = sh
		root.add_child(cs)
		cs.owner = root
	var ps: PackedScene = PackedScene.new()
	ps.pack(root)
	print("saved cave: ", ResourceSaver.save(ps, "res://cave/cave.scn", ResourceSaver.FLAG_COMPRESS))
	root.free()
	quit()
