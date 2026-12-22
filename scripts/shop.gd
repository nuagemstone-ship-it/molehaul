class_name Shop
extends Node3D
## The shop: tabs on the left are the level you need, on the right are three things you can buy.
## Tools and backpacks pop out on the counter as real objects, as many as you like.

const TAB_ON: Color = Color(1.0, 0.76, 0.26)
const TAB_OFF: Color = Color(0.30, 0.40, 0.56)
const TAB_LOCK: Color = Color(0.17, 0.21, 0.30)
const GO: Color = Color(0.32, 0.70, 0.34)
const NOPE: Color = Color(0.30, 0.33, 0.40)
const CARD_X: Array[float] = [-0.255, 0.300, 0.855]

var world: World
var tab: int = 0
var _tabs: Array[PushButton] = []
var _cards: Array[Dictionary] = []
var _info: Label3D
var _up: PushButton
var _t: float = 0.0


func _ready() -> void:
	add_child(Models.node("shop_panel"))
	add_child(Models.node("shop_counter"))
	Boards.solid(self, Vector3(2.5, 1.5, 0.10), Vector3(0, 0.75, -0.03))
	Boards.solid(self, Vector3(2.5, 0.24, 0.44), Vector3(0, 0.08, 0.29))
	var title: Label3D = MeshLib.text("MOLE SHOP", 0.13, Color(1, 0.84, 0.42))
	title.position = Vector3(0, 1.315, 0.060)
	add_child(title)
	for i: int in Game.SHOP.size():
		var b: PushButton = PushButton.make_plate(0.50, 0.112, TAB_OFF, "", 0.060)
		b.name = "Tab%d" % i
		b.position = Vector3(-0.850, 1.075 - i * 0.126, 0.026)
		add_child(b)
		b.pressed.connect(open.bind(i))
		_tabs.append(b)
	_info = MeshLib.text("", 0.060)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_info.position = Vector3(-0.49, 1.075, 0.030)
	add_child(_info)
	_up = PushButton.make_plate(0.62, 0.112, GO, "", 0.056)
	_up.name = "LevelUp"
	_up.position = Vector3(0.795, 1.075, 0.026)
	add_child(_up)
	_up.pressed.connect(_level_up)
	for i: int in 3:
		var root: Node3D = Node3D.new()
		root.position = Vector3(CARD_X[i], 0.625, 0.026)
		add_child(root)
		root.add_child(Models.node("card"))
		var spin: Node3D = Node3D.new()
		spin.position = Vector3(0, 0.165, 0.105)
		root.add_child(spin)
		var l: Label3D = MeshLib.text("", 0.050)
		l.position = Vector3(0, -0.105, 0.036)
		l.line_spacing = -8.0
		root.add_child(l)
		var b: PushButton = PushButton.make_plate(0.42, 0.125, GO, "", 0.060)
		b.name = "Buy%d" % i
		b.position = Vector3(0, -0.285, 0.028)
		root.add_child(b)
		b.pressed.connect(_buy.bind(i))
		_cards.append({"root": root, "spin": spin, "text": l, "buy": b, "id": ""})
	Game.changed.connect(_refresh)
	open(0)
	Boards.near_only(self, 11.0)
	(get_child(0) as GeometryInstance3D).visibility_range_end = 0.0


func open(i: int) -> void:
	tab = i
	var ids: Array = Game.SHOP[i][1]
	for k: int in 3:
		var c: Dictionary = _cards[k]
		c["id"] = ids[k]
		var spin: Node3D = c["spin"]
		for n: Node in spin.get_children():
			n.queue_free()
		var mi: MeshInstance3D = Models.node(Game.GOODS[ids[k]]["model"])
		if ids[k] == "drill":
			mi.add_child(Models.node("drill_bit", Vector3(0, 0.022, -0.225)))
		var box: AABB = mi.mesh.get_aabb()
		var s: float = 0.30 / maxf(box.size.length() * 0.80, 0.01)
		mi.scale = Vector3.ONE * s
		mi.position = -box.get_center() * s
		spin.add_child(mi)
	_refresh()


func _refresh() -> void:
	for i: int in _tabs.size():
		var need: int = Game.SHOP[i][0]
		var open_: bool = Game.level >= need
		_tabs[i].label.text = "LEVEL %d" % need if open_ else "LEVEL %d  (locked)" % need
		_tabs[i].label.modulate = Color(1, 0.96, 0.86) if open_ else Color(0.62, 0.66, 0.76)
		_tabs[i].tint(TAB_ON if i == tab else (TAB_OFF if open_ else TAB_LOCK))
	_info.text = "You are level %d\n%d coins" % [Game.level, Game.coins]
	var can_up: bool = Game.coins >= Game.level_cost()
	_up.label.text = "LEVEL UP   %d" % Game.level_cost()
	_up.tint(GO if can_up else NOPE)
	_up.set_on(can_up)
	for c: Dictionary in _cards:
		var id: String = c["id"]
		var g: Dictionary = Game.GOODS[id]
		var b: PushButton = c["buy"]
		(c["text"] as Label3D).text = "%s\n%s" % [g["name"], g["info"]]
		if Game.owned(id):
			b.label.text = "YOU HAVE IT"
		elif Game.level < Game.needs(id):
			b.label.text = "LEVEL %d" % Game.needs(id)
		else:
			b.label.text = "BUY   %d" % int(g["cost"])
		b.tint(GO if Game.can_buy(id) else NOPE)
		b.set_on(Game.can_buy(id))


func _level_up() -> void:
	if not Game.level_up():
		Sfx.play("no", _up.global_position)
		return
	Sfx.play("levelup", _up.global_position, 2.0, 0.0)
	for c: Color in [Color(1.0, 0.85, 0.35), Color(0.95, 0.42, 0.36), Color(0.40, 0.80, 0.66), Color(0.50, 0.62, 0.98)]:
		MeshLib.burst(self, global_transform * Vector3(randf_range(-0.8, 0.8), 1.2, 0.2), Vector3.UP + global_basis.z * 0.6, 14, c, 0.035, 4.2, 5.0, 1.5)


func _buy(i: int) -> void:
	var id: String = _cards[i]["id"]
	var at: Vector3 = (_cards[i]["buy"] as Node3D).global_position
	if not Game.buy(id):
		Sfx.play("no", at)
		return
	Sfx.play("buy", at, 0.0, 0.02)
	MeshLib.burst(self, at, global_basis.z + Vector3.UP, 18, Color(1.0, 0.85, 0.4), 0.025, 2.6, 5.0)
	if Game.GOODS[id]["kind"] != "up":   # out it comes, onto the counter
		var g: Gear = Gear.make(id)
		world.add_child(g)
		var lie: Basis = Basis(Vector3.UP, PI * 0.5) if g.kind != "bag" else Basis.IDENTITY
		g.global_transform = Transform3D(global_basis * lie, global_transform * Vector3(CARD_X[i], 0.34 if g.kind != "bag" else 0.55, 0.32))
		g.linear_velocity = Vector3.UP * 1.2
		Game.dirty()


func _process(dt: float) -> void:
	_t += dt
	for c: Dictionary in _cards:
		(c["spin"] as Node3D).rotation = Vector3(0.25, _t * 0.9, 0)
