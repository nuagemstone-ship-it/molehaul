class_name Boards
extends RefCounted
## The wooden boards in camp: shop, tuning, ore chart and signs. Everything you read is a real object.

const WOOD: Color = Color(0.60, 0.39, 0.23, 0.0)
const DARK: Color = Color(0.38, 0.24, 0.16, 0.0)
const LOW: float = 0.14   ## boards start close to the ground, because you are a small mole


static func solid(parent: Node3D, size: Vector3, p: Vector3, turn: float = 0.0) -> void:
	var sb: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = size
	cs.shape = b
	sb.add_child(cs)
	sb.position = p
	sb.rotation.y = turn
	parent.add_child(sb)


static func board(w: float, h: float, title: String, roof: bool = false) -> Node3D:
	var root: Node3D = Node3D.new()
	var m: MeshLib = MeshLib.new()
	var n: int = int(ceilf(h / 0.17))
	for i: int in n:
		var y: float = LOW + (i + 0.5) * h / n
		m.box(MeshLib.at(Vector3(0.012 * (i % 2), y, 0), Vector3.ONE, Vector3(0, 0, 0.007 * (1 if i % 2 else -1))), Vector3(w + 0.03 * (i % 3), h / n - 0.010, 0.05), WOOD.darkened(0.07 * (i % 3)))
	for s: float in [-1.0, 1.0]:
		m.box(MeshLib.at(Vector3(s * (w * 0.5 + 0.04), (h + LOW + 0.18) * 0.5, -0.02), Vector3.ONE, Vector3(0, 0, s * 0.015)), Vector3(0.10, h + LOW + 0.22, 0.11), DARK)
	m.box(MeshLib.at(Vector3(0, h + LOW + 0.14, 0.0), Vector3.ONE, Vector3(0, 0, -0.012)), Vector3(maxf(w * 0.72, title.length() * 0.075), 0.19, 0.07), WOOD.lightened(0.08))
	if roof:
		for s: float in [-1.0, 1.0]:
			m.box(MeshLib.at(Vector3(0, h + LOW + 0.40, s * 0.20), Vector3.ONE, Vector3(s * 0.62, 0, 0)), Vector3(w + 0.5, 0.05, 0.52), Color(0.72, 0.30, 0.24, 0.0).lightened(0.06 * s))
	root.add_child(m.ink(0.009).node())
	solid(root, Vector3(w + 0.18, h + LOW + 0.1, 0.09), Vector3(0, (h + LOW + 0.1) * 0.5, -0.02))
	var t: Label3D = MeshLib.text(title, 0.115, Color(1, 0.84, 0.42))
	t.position = Vector3(0, h + LOW + 0.14, 0.040)
	root.add_child(t)
	return root


static func shop(title: String, kinds: Array[String]) -> Node3D:
	var root: Node3D = board(1.55, 0.92, title, true)
	for i: int in kinds.size():
		var kind: String = kinds[i]
		var y: float = LOW + 0.80 - i * 0.92 / kinds.size() * 0.98
		var l: Label3D = MeshLib.text("", 0.062)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.position = Vector3(-0.72, y, 0.032)
		root.add_child(l)
		var b: PushButton = PushButton.make(0.075, Color(0.45, 0.85, 0.45), "BUY")
		b.name = "Buy_" + kind
		b.position = Vector3(0.64, y, 0.025)
		root.add_child(b)
		var show_row: Callable = func() -> void:
			var up: Dictionary = Game.next_upgrade(kind)
			if up.is_empty():
				l.text = "%s\nyou have the best one" % Game.table(kind)[Game.level(kind)]["name"]
				l.modulate = Color(0.75, 0.95, 0.70)
				b.set_enabled_look(false)
			else:
				var can: bool = Game.coins >= int(up["cost"])
				l.text = "%s   %d\n%s" % [up["name"], up["cost"], up["info"]]
				l.modulate = Color(1, 0.96, 0.86) if can else Color(0.86, 0.72, 0.60)
				b.set_enabled_look(can)
		b.pressed.connect(func() -> void:
			if Game.buy(kind):
				Sfx.play("buy", b.global_position)
				MeshLib.burst(b.get_parent(), b.global_position, b.global_basis.z, 16, Color(1.0, 0.85, 0.4), 0.025, 2.2, 5.0)
			else:
				Sfx.play("no", b.global_position))
		Game.changed.connect(show_row)
		show_row.call()
	return root


static func tuning() -> Node3D:
	var root: Node3D = board(2.0, 0.98, "MOVEMENT TUNING")
	var rows: Array = [["jump", "Jump"], ["push", "Push"], ["max_speed", "Top speed"], ["gravity", "Gravity"], ["air", "Air steer"],
		["arm", "Arm reach"], ["friction", "Ground grip"], ["keep", "Keep speed"], ["snap", "Snap-off"], ["turn", "Turning"]]
	for i: int in rows.size():
		var key: String = rows[i][0]
		var x: float = -0.5 if i < 5 else 0.5
		var y: float = LOW + 0.87 - (i % 5) * 0.165
		var l: Label3D = MeshLib.text("", 0.048)
		l.position = Vector3(x, y, 0.032)
		root.add_child(l)
		for s: float in [-1.0, 1.0]:
			var b: PushButton = PushButton.make(0.052, Color(0.95, 0.70, 0.25), "+" if s > 0.0 else "-")
			b.position = Vector3(x + s * 0.40, y, 0.025)
			root.add_child(b)
			b.pressed.connect(func() -> void: Game.nudge(key, s))
		var show_row: Callable = func() -> void:
			var v: float = Game.t(key)
			l.text = "%s\n%s" % [rows[i][1], ("smooth" if v > 0.5 else "snap 45") if key == "turn" else str(snappedf(v, 0.01))]
		Game.changed.connect(show_row)
		show_row.call()
	var r: PushButton = PushButton.make(0.052, Color(0.85, 0.40, 0.35))
	r.position = Vector3(-0.90, LOW + 0.06, 0.025)
	root.add_child(r)
	r.pressed.connect(Game.reset_tune)
	var rl: Label3D = MeshLib.text("back to normal", 0.045)
	rl.position = Vector3(-0.62, LOW + 0.06, 0.032)
	root.add_child(rl)
	var hz: Label3D = MeshLib.text("", 0.045, Color(0.80, 0.90, 0.80))
	hz.name = "Hz"
	hz.position = Vector3(0.62, LOW + 0.06, 0.032)
	root.add_child(hz)
	return root


## Real ore samples with what they are worth and which pickaxe they need.
static func ore_chart() -> Node3D:
	var root: Node3D = board(1.65, 0.86, "ORES")
	var ids: Array = Game.ORES.keys()
	for i: int in ids.size():
		var id: String = ids[i]
		var x: float = -0.62 + (i % 4) * 0.41 + (0.2 if i > 3 else 0.0)
		var y: float = LOW + 0.65 - 0.42 * float(i / 4)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = Loose.mesh_for(id)
		mi.position = Vector3(x, y, 0.065)
		mi.scale = Vector3.ONE * 1.15
		root.add_child(mi)
		var l: Label3D = MeshLib.text("%s\n%d each\n%s" % [Game.ITEMS[id]["name"], Game.value_of(id), ["", "stone pick", "iron pick", "crystal pick", "star pick"][int(Game.ORES[id]["tier"])]], 0.040)
		l.position = Vector3(x, y - 0.17, 0.034)
		root.add_child(l)
	return root


static func help() -> Node3D:
	var root: Node3D = board(1.9, 0.88, "HOW TO DIG")
	var l: Label3D = MeshLib.text("PUSH the ground and walls to move\nGRIP a wall, rope or ledge to climb\nGRIP a stone to carry it\nTRIGGER puts stones in your pouch\nA or X: pickaxe      hold B or Y: back to camp\n\nTo sell: GRIP the pouch on your belt,\nhold it over the big barrel and TIP IT OUT!", 0.066)
	l.position = Vector3(0, LOW + 0.45, 0.034)
	root.add_child(l)
	return root


static func signpost(lines: Array) -> Node3D:
	var root: Node3D = Node3D.new()
	var m: MeshLib = MeshLib.new()
	m.box(MeshLib.at(Vector3(0, 0.45, 0), Vector3.ONE, Vector3(0, 0, 0.03)), Vector3(0.09, 0.95, 0.09), DARK)
	for i: int in lines.size():
		var y: float = 0.80 - 0.21 * i
		var s: float = lines[i][1]
		m.box(MeshLib.at(Vector3(0.06 * s, y, 0.05)), Vector3(0.92, 0.17, 0.035), WOOD.darkened(0.07 * i))
		m.box(MeshLib.at(Vector3(0.52 * s, y, 0.05), Vector3.ONE, Vector3(0, 0, PI / 4)), Vector3(0.12, 0.12, 0.035), WOOD.darkened(0.07 * i))
		var l: Label3D = MeshLib.text(lines[i][0], 0.085)
		l.position = Vector3(0.05 * s, y, 0.071)
		root.add_child(l)
	root.add_child(m.ink(0.007).node())
	solid(root, Vector3(0.12, 0.9, 0.12), Vector3(0, 0.45, 0))
	return root
