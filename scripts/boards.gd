class_name Boards
extends RefCounted
## The boards in camp. Pictures in frames with a few big words, no walls of text. Everything you read is a real object.

const LOW: float = 0.14   ## boards start close to the ground, because you are a small mole
const GOLD: Color = Color(1.0, 0.82, 0.32)
const PICK_COLORS: Array[Color] = [Color.WHITE, Color(0.72, 0.66, 0.60), Color(0.62, 0.72, 0.90), Color(0.36, 0.88, 0.98), Color(1.0, 0.50, 0.82)]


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


static func board(model: String, w: float, h: float, title: String) -> Node3D:
	var root: Node3D = Node3D.new()
	root.add_child(Models.node(model))
	solid(root, Vector3(w + 0.18, h + LOW + 0.1, 0.09), Vector3(0, (h + LOW + 0.1) * 0.5, -0.02))
	var t: Label3D = MeshLib.text(title, 0.130, Color(1, 0.84, 0.42))
	t.position = Vector3(0, h + LOW + 0.155, 0.060)
	root.add_child(t)
	return root


## Small things are only drawn when you are close enough to see them.
static func near_only(n: Node, reach: float) -> void:
	for c: Node in n.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).visibility_range_end = reach


static func _frame(root: Node3D, model: String, at: Vector3) -> Node3D:
	var f: Node3D = Models.node(model, at)
	root.add_child(f)
	return f


static func _say(f: Node3D, s: String, size: float, p: Vector3, c: Color = Color.WHITE) -> Label3D:
	var l: Label3D = MeshLib.text(s, size, c)
	l.position = p
	f.add_child(l)
	return l


static func _dot(f: Node3D, p: Vector3, r: float, c: Color) -> MeshInstance3D:
	var d: MeshInstance3D = MeshLib.new().tube(Vector3.ZERO, Vector3(0, 0, 0.008), r, r, 10, Color.WHITE).node()
	d.position = p
	f.add_child(d)
	paint(d, c)
	return d


static var _flat: Dictionary = {}


static func paint(d: MeshInstance3D, c: Color) -> void:
	if not _flat.has(c):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		_flat[c] = m
	d.material_override = _flat[c]


static func _hand(bend: Array[float], turn: Vector3, size: float) -> HandModel:
	var h: HandModel = HandModel.new()
	h.build(true)
	h.pose(bend, 9.0)
	h.basis = Basis.from_euler(turn) * Basis.from_scale(Vector3.ONE * size)
	return h


## Six pictures: how to move, hold, collect, stow, sell and get home.
static func help() -> Node3D:
	var root: Node3D = board("board_help", 1.84, 1.10, "HOW TO DIG")
	var words: Array = [["PUSH", "to move"], ["GRIP", "to hold on"], ["TRIGGER", "ore in your bag"], ["A or X", "tool on your belt"], ["TIP IT OUT", "to sell"], ["HOLD B or Y", "back to camp"]]
	for i: int in 6:
		var f: Node3D = _frame(root, "frame_big", Vector3(-0.60 + 0.60 * (i % 3), LOW + 0.825 - 0.535 * (i / 3), 0.022))
		_say(f, words[i][0], 0.080 if i != 5 else 0.070, Vector3(0, -0.120, 0.050), GOLD)
		_say(f, words[i][1], 0.056, Vector3(0, -0.190, 0.050))
		var at: Vector3 = Vector3(0, 0.075, 0.115)
		match i:
			0:
				var h: HandModel = _hand([0.0, 0.05, 0.05], Vector3(0.15, 0.5, -PI * 0.5), 0.95)
				h.position = at + Vector3(-0.09, -0.005, 0.0)
				f.add_child(h)
				f.add_child(MeshLib.new().box(MeshLib.at(at + Vector3(0, -0.075, 0)), Vector3(0.36, 0.035, 0.13), Color(0.20, 0.36, 0.10)).ink(0.004).node())
			1:
				f.add_child(Models.node("rope", at + Vector3(0.0, 0.135, 0), Vector3.ZERO, Vector3(1.5, 0.27, 1.5)))
				var h: HandModel = _hand([0.45, 0.72, 0.72], Vector3(-0.35, 0.2, 0.0), 0.95)
				h.position = at + Vector3(-0.030, 0.045, 0.0)
				f.add_child(h)
			2:
				f.add_child(Models.node("bag_1", at + Vector3(-0.02, -0.035, 0), Vector3(0.45, -0.35, 0), Vector3.ONE * 0.52))
				f.add_child(Models.node("loot_gold", at + Vector3(0.0, 0.115, 0.02), Vector3(0.3, 0.6, 0), Vector3.ONE * 0.62))
			3:
				f.add_child(Models.node("pick_2", at + Vector3(0.055, -0.045, 0), Vector3(PI * 0.5, 0, 0) + Vector3(0, 0.0, 0.0), Vector3.ONE * 0.40))
				(f.get_child(f.get_child_count() - 1) as Node3D).basis = Basis(Vector3.BACK, 0.75) * Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3.ONE * 0.40)
			4:
				f.add_child(Models.node("sell_barrel", at + Vector3(0.02, -0.085, 0), Vector3(0.35, 0, 0), Vector3.ONE * 0.165))
				f.add_child(Models.node("bag_1", at + Vector3(-0.045, 0.085, 0), Vector3(0, 0, 2.35), Vector3.ONE * 0.36))
				f.add_child(Models.node("loot_copper", at + Vector3(0.050, 0.005, 0.01), Vector3(0.3, 0.6, 0), Vector3.ONE * 0.42))
			5:
				f.add_child(Models.node("tent_0", at + Vector3(0.0, -0.075, 0), Vector3(0.2, 0.75, 0), Vector3.ONE * 0.125))
	near_only(root, 9.0)
	(root.get_child(0) as GeometryInstance3D).visibility_range_end = 0.0
	return root


## Every ore with its price. The dots are the pickaxe you need: one dot, first pickaxe.
static func ore_chart() -> Node3D:
	var root: Node3D = board("board_ores", 2.22, 0.94, "ORES")
	var ids: Array = Game.ORES.keys()
	for i: int in 10:
		var f: Node3D = _frame(root, "frame_ore", Vector3(-0.86 + (i % 5) * 0.43, LOW + 0.695 - 0.450 * (i / 5), 0.022))
		if i == 9:   # what the dots mean
			for t: int in 4:
				var y: float = 0.135 - 0.088 * t
				for q: int in t + 1:
					_dot(f, Vector3(-0.155 + 0.034 * q, y, 0.042), 0.013, PICK_COLORS[t + 1])
				var p: MeshInstance3D = Models.node("pick_%d" % (t + 1), Vector3(0.115, y, 0.065))
				p.basis = Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3.ONE * 0.20)
				f.add_child(p)
			continue
		var id: String = ids[i]
		f.add_child(Models.node("loot_" + id, Vector3(0, 0.030, 0.115), Vector3(0.35, 0.5, 0), Vector3.ONE * 1.05))
		_say(f, str(Game.value_of(id)), 0.095, Vector3(-0.035, -0.140, 0.050), GOLD)
		f.add_child(Models.node("coin", Vector3(0.095, -0.140, 0.050), Vector3(PI * 0.5, 0, 0), Vector3.ONE * 0.75))
		var tier: int = int(Game.ORES[id]["tier"])
		for q: int in tier:
			_dot(f, Vector3(-0.150 + 0.036 * q, 0.160, 0.042), 0.014, PICK_COLORS[tier])
	near_only(root, 9.0)
	(root.get_child(0) as GeometryInstance3D).visibility_range_end = 0.0
	return root


## Four settings, five steps each. The middle one is how the game is meant to feel.
static func tuning() -> Node3D:
	var root: Node3D = board("board_tune", 2.02, 0.66, "HOW YOU MOVE")
	var keys: Array[String] = ["jump", "speed", "gravity", "turn"]
	for i: int in 4:
		var key: String = keys[i]
		var f: Node3D = _frame(root, "frame_tune", Vector3(-0.735 + 0.49 * i, LOW + 0.33, 0.022))
		_say(f, key.to_upper(), 0.082, Vector3(0, 0.195, 0.050), GOLD)
		if key == "turn":
			var b: PushButton = PushButton.make_plate(0.36, 0.17, Shop.TAB_OFF, "", 0.075)
			b.position = Vector3(0, -0.050, 0.040)
			f.add_child(b)
			b.pressed.connect(func() -> void: Game.nudge("turn", 1.0 if Game.t("turn") < 0.5 else -1.0))
			var show_turn: Callable = func() -> void: b.label.text = "SMOOTH" if Game.t("turn") > 0.5 else "SNAP"
			Game.changed.connect(show_turn)
			show_turn.call()
			continue
		var dots: Array[MeshInstance3D] = []
		for q: int in 5:
			dots.append(_dot(f, Vector3(-0.136 + 0.068 * q, 0.070, 0.042), 0.025, Color.WHITE))
		for s: int in [-1, 1]:
			var b: PushButton = PushButton.make(0.066, Color(0.98, 0.74, 0.26), "+" if s > 0 else "-")
			b.position = Vector3(s * 0.100, -0.125, 0.040)
			f.add_child(b)
			b.pressed.connect(func() -> void: Game.set_feel(key, Game.feel(key) + s))
		var show_dots: Callable = func() -> void:
			var at: int = Game.feel(key)
			for q: int in 5:
				paint(dots[q], GOLD if q <= at else Color(0.30, 0.35, 0.46))
		Game.changed.connect(show_dots)
		show_dots.call()
	var hz: Label3D = MeshLib.text("", 0.042, Color(0.80, 0.90, 0.80))
	hz.name = "Hz"
	hz.position = Vector3(0.80, LOW + 0.015, 0.040)
	root.add_child(hz)
	near_only(root, 9.0)
	(root.get_child(0) as GeometryInstance3D).visibility_range_end = 0.0
	return root


static func signpost(lines: Array) -> Node3D:
	var root: Node3D = Node3D.new()
	var code: int = 0
	for i: int in lines.size():
		if float(lines[i][1]) > 0.0:
			code += 1 << i
		var l: Label3D = MeshLib.text(lines[i][0], 0.095)
		l.position = Vector3(0.05 * float(lines[i][1]), 0.86 - 0.235 * i, 0.086)
		root.add_child(l)
	root.add_child(Models.node("sign_%d_%d" % [lines.size(), code]))
	solid(root, Vector3(0.12, 1.0, 0.12), Vector3(0, 0.5, 0))
	return root
