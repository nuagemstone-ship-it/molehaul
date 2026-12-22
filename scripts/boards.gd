class_name Boards
extends RefCounted
## The three things in camp you can use: shop, sell machine and tuning board.

const WOOD: Color = Color(0.55, 0.36, 0.21, 0.0)
const DARK: Color = Color(0.36, 0.23, 0.15, 0.0)


static func _solid(parent: Node3D, size: Vector3, p: Vector3) -> void:
	var sb: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = size
	cs.shape = b
	sb.add_child(cs)
	sb.position = p
	parent.add_child(sb)


static func _board(w: float, h: float, title: String) -> Node3D:
	var root: Node3D = Node3D.new()
	var m: MeshLib = MeshLib.new()
	var n: int = int(ceilf(h / 0.2))
	for i: int in n:
		var y: float = 0.35 + (i + 0.5) * h / n
		m.box(MeshLib.at(Vector3(0, y, 0), Vector3.ONE, Vector3(0, 0, 0.006 * (1 if i % 2 else -1))), Vector3(w, h / n - 0.012, 0.06), WOOD.darkened(0.08 * (i % 3)))
	for s: float in [-1.0, 1.0]:
		m.box(MeshLib.at(Vector3(s * (w * 0.5 + 0.03), (h + 0.55) * 0.5, -0.02)), Vector3(0.11, h + 0.65, 0.13), DARK)
	m.box(MeshLib.at(Vector3(0, h + 0.42, 0)), Vector3(w + 0.34, 0.1, 0.2), DARK)
	root.add_child(m.node())
	_solid(root, Vector3(w + 0.2, h + 0.5, 0.1), Vector3(0, (h + 0.5) * 0.5, -0.01))
	var t: Label3D = MeshLib.text(title, 0.13, Color(1, 0.8, 0.35))
	t.position = Vector3(0, h + 0.57, 0.05)
	root.add_child(t)
	return root


static func shop() -> Node3D:
	var root: Node3D = _board(1.9, 1.15, "SHOP")
	var kinds: Array[String] = ["pick", "pouch", "lamp", "spring"]
	for i: int in kinds.size():
		var kind: String = kinds[i]
		var y: float = 1.33 - i * 0.27
		var l: Label3D = MeshLib.text("", 0.08)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.position = Vector3(-0.88, y, 0.045)
		root.add_child(l)
		var b: PushButton = PushButton.make(0.085, Color(0.45, 0.85, 0.45), "BUY")
		b.position = Vector3(0.78, y, 0.035)
		root.add_child(b)
		var show_row: Callable = func() -> void:
			var up: Dictionary = Game.next_upgrade(kind)
			if up.is_empty():
				l.text = "%s\nbest one owned" % Game.table(kind)[Game.level(kind)]["name"]
				l.modulate = Color(0.75, 0.9, 0.7)
				b.set_enabled_look(false)
			else:
				l.text = "%s\n%d shinies%s" % [up["name"], up["cost"], "  (%d slots)" % up["slots"] if up.has("slots") else ""]
				var can: bool = Game.coins >= int(up["cost"])
				l.modulate = Color(1, 0.96, 0.86) if can else Color(0.80, 0.68, 0.58)
				b.set_enabled_look(can)
		b.pressed.connect(func() -> void:
			var up: Dictionary = Game.next_upgrade(kind)
			if Game.buy(kind):
				Sfx.play("buy", b.global_position)
				Game.toast.emit("Got it: %s%s" % [up["name"], "\nPress A or X to take it out" if kind == "pick" else ""])
			else:
				Sfx.play("no", b.global_position))
		Game.changed.connect(show_row)
		show_row.call()
	return root


static func seller() -> Node3D:
	var root: Node3D = Node3D.new()
	var m: MeshLib = MeshLib.new()
	var red: Color = Color(0.80, 0.34, 0.27, 0.0)
	var brass: Color = Color(0.93, 0.72, 0.32, 0.1)
	m.box(MeshLib.at(Vector3(0, 0.55, -0.1)), Vector3(1.3, 1.1, 0.7), red)
	m.box(MeshLib.at(Vector3(0, 1.14, -0.1)), Vector3(1.4, 0.09, 0.8), brass)
	m.box(MeshLib.at(Vector3(0, 0.05, -0.1)), Vector3(1.4, 0.1, 0.8), brass)
	for i: int in 8:   # funnel on top
		var a: float = TAU * i / 8.0
		m.box(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, -0.45), Vector3(cos(a) * 0.34, 1.33, sin(a) * 0.34 - 0.1)), Vector3(0.03, 0.34, 0.3), brass.darkened(0.1 * (i % 2)))
	m.tube(Vector3(0.48, 1.1, -0.3), Vector3(0.48, 1.9, -0.3), 0.07, 0.07, 7, brass)
	m.tube(Vector3(0.48, 1.9, -0.3), Vector3(0.48, 2.02, -0.3), 0.12, 0.09, 7, red)
	root.add_child(m.node())
	_solid(root, Vector3(1.3, 1.18, 0.7), Vector3(0, 0.59, -0.1))
	var t: Label3D = MeshLib.text("SELL", 0.13, Color(1, 0.8, 0.35))
	t.position = Vector3(0, 0.95, 0.262)
	root.add_child(t)
	var l: Label3D = MeshLib.text("", 0.08)
	l.position = Vector3(0, 0.76, 0.262)
	root.add_child(l)
	var b: PushButton = PushButton.make(0.13, Color(0.45, 0.85, 0.45), "SELL\nALL")
	b.position = Vector3(0, 0.48, 0.25)
	root.add_child(b)
	var show_it: Callable = func() -> void:
		l.text = "Pouch is empty" if Game.pouch.is_empty() else "Pouch: %d shinies" % Game.pouch_value()
	b.pressed.connect(func() -> void:
		if Game.pouch.is_empty():
			Sfx.play("no", b.global_position)
			return
		var got: int = Game.sell_all()
		Sfx.play("coin", b.global_position)
		Game.toast.emit("+%d shinies" % got))
	Game.changed.connect(show_it)
	show_it.call()
	var hop: Area3D = Area3D.new()   # throw things in the funnel
	hop.collision_layer = 0
	hop.collision_mask = 2
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cy: CylinderShape3D = CylinderShape3D.new()
	cy.radius = 0.36
	cy.height = 0.4
	cs.shape = cy
	hop.add_child(cs)
	hop.position = Vector3(0, 1.38, -0.1)
	root.add_child(hop)
	hop.body_entered.connect(func(o: Node3D) -> void:
		if o is Loose and not (o as Loose).in_hand and not o.is_queued_for_deletion():
			Game.sell_one((o as Loose).id)
			Sfx.play("coin", hop.global_position)
			(o as Loose).collect())
	return root


static func tuning() -> Node3D:
	var root: Node3D = _board(1.6, 1.35, "MOVEMENT TUNING")
	var rows: Array = [["jump", "Jump power"], ["max_speed", "Top speed"], ["slip", "Paw slide"], ["gravity", "Gravity"], ["arm", "Arm length"], ["turn", "Turning"]]
	for i: int in rows.size():
		var key: String = rows[i][0]
		var y: float = 1.60 - i * 0.2
		var l: Label3D = MeshLib.text("", 0.075)
		l.position = Vector3(0, y, 0.045)
		root.add_child(l)
		for s: float in [-1.0, 1.0]:
			var b: PushButton = PushButton.make(0.065, Color(0.95, 0.70, 0.25), "+" if s > 0.0 else "-")
			b.position = Vector3(s * 0.62, y, 0.035)
			root.add_child(b)
			b.pressed.connect(func() -> void: Game.nudge(key, s))
		var show_row: Callable = func() -> void:
			var v: float = Game.t(key)
			l.text = "%s: %s" % [rows[i][1], ("smooth" if v > 0.5 else "snap 45") if key == "turn" else str(snappedf(v, 0.01))]
		Game.changed.connect(show_row)
		show_row.call()
	var r: PushButton = PushButton.make(0.07, Color(0.85, 0.40, 0.35))
	r.position = Vector3(-0.2, 0.42, 0.035)
	root.add_child(r)
	r.pressed.connect(Game.reset_tune)
	var rl: Label3D = MeshLib.text("reset", 0.06)
	rl.position = Vector3(0.05, 0.42, 0.045)
	root.add_child(rl)
	return root
