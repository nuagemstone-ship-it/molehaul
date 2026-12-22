extends Node3D
## Drives the paws like a real player would and checks the result.
## Run: godot --headless --path . res://tests/test.tscn

const DT: float = 1.0 / 90.0
var main: Node3D
var pl: Player
var fails: int = 0
var trace: PackedStringArray = PackedStringArray()


func ok(n: String, good: bool, info: String = "") -> void:
	print(("PASS  " if good else "FAIL  ") + n + "   " + info)
	if not good:
		fails += 1


func tick(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Puts a hand at an offset from the head, in head-yaw space.
func hand(i: int, off: Vector3) -> void:
	pl.paws[i].ctrl.global_position = pl.head_pos() + off


func idle_hands() -> void:
	hand(0, Vector3(-0.25, -0.3, -0.25))
	hand(1, Vector3(0.25, -0.3, -0.25))


func tuck() -> void:
	hand(0, Vector3(-0.05, -0.2, 0))
	hand(1, Vector3(0.05, -0.2, 0))


func grip(i: int, on: bool) -> void:
	var p: Paw = pl.paws[i]
	p.grip_edge = on and not p.grip
	p.grip = on


func ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))


func _ready() -> void:
	seed(5)
	Game.saving = false
	Game.coins = 0
	Game.levels = {"pick": 0, "pouch": 0, "lamp": 0, "spring": 0}
	Game.pouch.clear()
	Game.tune = Game.TUNE_DEFAULT.duplicate()
	main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	pl = main.get("player")
	pl.flat = false
	pl.scripted = true
	await tick(5)
	await rest()
	await run()
	await jump()
	await feel()
	await climb()
	await shove()
	await turn_by_wall()
	await drop()
	await economy()
	await reach()
	await fuzz()
	print("RESULT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(fails)


func rest() -> void:
	pl.teleport(Vector3(0, -1.8, 2.5))
	idle_hands()
	await tick(150)
	var h: Dictionary = ray(pl.head_pos(), pl.head_pos() + Vector3.DOWN * 3)
	var a: Vector3 = pl.head_pos()
	await tick(90)
	ok("stands still on the floor", not h.is_empty() and pl.head_pos().distance_to(a) < 0.02, "head %.2f m up, drift %.3f m" % [a.y - (h["position"] as Vector3).y, pl.head_pos().distance_to(a)])


## Real arms speed up and slow down again (minimum-jerk curve).
func _ease(t: float) -> float:
	return t * t * t * (10.0 - 15.0 * t + 6.0 * t * t)


func stroke(i: int, a: Vector3, b: Vector3, secs: float) -> void:
	# absolute controller path in play space, so body motion does not cheat
	var n: int = int(secs / DT)
	var org: XROrigin3D = pl.origin
	var headl: Vector3 = pl.cam.position
	for k: int in n:
		var off: Vector3 = a.lerp(b, _ease(float(k + 1) / n))
		if i == 2:
			pl.paws[0].ctrl.position = headl + Vector3(-0.25, 0, 0) + off
			pl.paws[1].ctrl.position = headl + Vector3(0.25, 0, 0) + off
		else:
			pl.paws[i].ctrl.position = headl + Vector3(-0.25 if i == 0 else 0.25, 0, 0) + off
		await tick()


func run() -> void:
	pl.teleport(Vector3(0, -2.0, 4.0))
	idle_hands()
	await tick(60)
	var a: Vector3 = pl.head_pos()
	var top: float = 0.0
	for c: int in 4:
		for i: int in 2:
			await stroke(i, Vector3(0, -0.52, -0.45), Vector3(0, -0.70, 0.30), 0.18)
			top = maxf(top, Vector2(pl.velocity.x, pl.velocity.z).length())
			await stroke(i, Vector3(0, -0.45, 0.30), Vector3(0, -0.3, -0.45), 0.10)
			top = maxf(top, Vector2(pl.velocity.x, pl.velocity.z).length())
	var d: Vector3 = pl.head_pos() - a
	ok("runs forward by pushing the floor", d.z < -6.0 and absf(d.x) < 2.0, "%.1f m in 2.2 s, top speed %.1f m/s" % [-d.z, top])


func jump() -> void:
	pl.teleport(Vector3(0, -2.0, 2.0))
	idle_hands()
	await tick(60)
	var y: float = pl.head_pos().y
	await stroke(2, Vector3(0, -0.40, -0.1), Vector3(0, -0.95, -0.1), 0.14)
	await stroke(2, Vector3(0, -0.70, -0.1), Vector3(0, -0.3, -0.1), 0.08)
	var top: float = y
	for k: int in 90:
		await tick()
		top = maxf(top, pl.head_pos().y)
	ok("hard push down jumps high", top - y > 0.7 and top - y < 3.6, "%.2f m high" % (top - y))


func _peak(y: float) -> float:
	var top: float = y
	for k: int in 100:
		await tick()
		top = maxf(top, pl.head_pos().y)
	return top - y


func feel() -> void:
	# an ordinary push, then relax the arms slowly like a person does
	pl.teleport(Vector3(0, -2.0, 2.0))
	idle_hands()
	await tick(60)
	var y: float = pl.head_pos().y
	await stroke(2, Vector3(0, -0.42, -0.15), Vector3(0, -0.88, -0.1), 0.26)
	var h: float = await _peak(y)
	ok("ordinary push jumps, even if you don't pull your hands back", h > 0.55 and h < 2.2, "%.2f m" % h)

	# same, with grip squeezed the whole time, as people hold controllers
	pl.teleport(Vector3(0, -2.0, 2.0))
	idle_hands()
	grip(0, true)
	grip(1, true)
	await tick(60)
	y = pl.head_pos().y
	await stroke(2, Vector3(0, -0.42, -0.15), Vector3(0, -0.88, -0.1), 0.26)
	h = await _peak(y)
	ok("holding grip doesn't glue you to the ground", h > 0.55, "%.2f m" % h)
	grip(0, false)
	grip(1, false)

	# one hand resting on the ground while the other pushes
	pl.teleport(Vector3(0, -2.0, 4.0))
	idle_hands()
	await tick(60)
	hand(0, Vector3(-0.3, -0.62, 0.0))
	await tick(20)
	var z: float = pl.head_pos().z
	await stroke(1, Vector3(0, -0.50, -0.45), Vector3(0, -0.72, 0.25), 0.22)
	await tick(45)
	ok("a resting hand doesn't hold you back", z - pl.head_pos().z > 1.2, "%.1f m" % (z - pl.head_pos().z))

	# flying forward, then planting a hand: it must stop you
	pl.teleport(Vector3(0, -2.35, 5.0))
	idle_hands()
	await tick(4)
	pl.velocity = Vector3(0, 0, -6.0)
	await tick(3)
	for k: int in 10:
		pl.paws[1].ctrl.position = pl.cam.position + Vector3(0.25, -0.3, -0.3).lerp(Vector3(0.25, -0.75, -0.3), (k + 1) / 10.0)
		await tick()
	await tick(6)
	var v: float = Vector2(pl.velocity.x, pl.velocity.z).length()
	z = pl.head_pos().z
	await tick(20)
	ok("planting a hand stops you", absf(pl.head_pos().z - z) < 0.12, "%.2f m drift, %.1f m/s" % [absf(pl.head_pos().z - z), v])

	# leaning on a wall without grip must not hold you up
	pl.teleport(Vector3(18, -21, -36))
	idle_hands()
	var w: Dictionary = ray(pl.head_pos(), pl.head_pos() + Vector3(8, 0, 0))
	pl.teleport((w["position"] as Vector3) + Vector3(-0.5, 0, 0))
	y = pl.head_pos().y
	for i: int in 2:
		hand(i, Vector3(0.6, -0.15, -0.2 if i == 0 else 0.2))
	await tick(90)
	ok("no Spider-Man: a bare hand slides down walls", y - pl.head_pos().y > 0.6, "slid %.1f m" % (y - pl.head_pos().y))
	idle_hands()


func climb() -> void:
	# grab a shaft wall and go up hand over hand
	pl.teleport(Vector3(18, -21, -36))
	var best: Dictionary = {}
	for k: int in 16:
		var d: Vector3 = Vector3(cos(TAU * k / 16), 0, sin(TAU * k / 16))
		var h: Dictionary = ray(pl.head_pos(), pl.head_pos() + d * 6)
		if not h.is_empty() and (best.is_empty() or (h["position"] as Vector3).distance_to(pl.head_pos()) > 2.5):
			best = h
	var n: Vector3 = best["normal"]
	n = Vector3(n.x, 0, n.z).normalized()
	pl.teleport((best["position"] as Vector3) + n * 0.45)
	var y0: float = pl.head_pos().y
	var side: Vector3 = Vector3.UP.cross(n)
	var held: bool = true
	for c: int in 9:
		var i: int = c % 2
		var x: Vector3 = side * (-0.2 if i == 0 else 0.2) + Vector3.UP * 0.35
		var from: Vector3 = pl.head_pos() + x * 0.6
		var h2: Dictionary = ray(pl.head_pos(), pl.head_pos() + x - n * 1.2)
		var aim: Vector3 = (h2["position"] if not h2.is_empty() else pl.head_pos() + x - n) - n * 0.06
		for k: int in 12:
			pl.paws[i].ctrl.global_position = from.lerp(aim, (k + 1) / 12.0)
			if k == 7:
				grip(i, true)
			await tick()
		if not pl.paws[i].grabbed:
			print("  missed grab ", c, " paw ", pl.paws[i].pos, " aim ", aim, " head ", pl.head_pos(), " hit ", h2.get("position"))
		held = held and pl.paws[i].grabbed
		grip(1 - i, false)
		var s: Vector3 = pl.paws[i].ctrl.position
		var pull: Vector3 = Vector3.DOWN * 0.75 + n * (pl.head_pos().distance_to(aim + n * 0.06 - x) - 0.42)
		for k: int in 22:
			pl.paws[i].ctrl.position = s.lerp(s + pull, (k + 1) / 22.0)
			await tick()
	var y1: float = pl.head_pos().y
	var a: Vector3 = pl.head_pos()
	await tick(90)
	ok("climbs a wall hand over hand", y1 - y0 > 4.0 and held, "%.1f m up in 9 pulls, every grab held: %s" % [y1 - y0, held])
	ok("hangs from one paw without slipping", pl.head_pos().distance_to(a) < 0.03, "moved %.3f m in 1 s" % pl.head_pos().distance_to(a))
	grip(0, false)
	grip(1, false)
	idle_hands()
	pl.teleport(Vector3(18, -21, -36))
	a = pl.head_pos()
	tuck()
	await tick(45)
	ok("falls when it lets go", pl.head_pos().y < a.y - 0.4)


func shove() -> void:
	# push off a wall sideways while in the air
	pl.teleport(Vector3(0, -1.0, 0))
	var h: Dictionary = ray(pl.head_pos(), pl.head_pos() + Vector3(0, 0, 14))
	pl.teleport((h["position"] as Vector3) + Vector3(0, 0, -0.55))
	var z: float = pl.head_pos().z
	await stroke(2, Vector3(0, -0.15, 0.2), Vector3(0, -0.15, 0.95), 0.16)
	await stroke(2, Vector3(0, -0.15, 0.4), Vector3(0, -0.3, 0.0), 0.08)
	await tick(40)
	ok("shoves off a wall", z - pl.head_pos().z > 1.0, "%.1f m away from it" % (z - pl.head_pos().z))


func turn_by_wall() -> void:
	# snap turning next to a wall must not put a paw through it
	pl.teleport(Vector3(0, -1.0, 0))
	var h: Dictionary = ray(pl.head_pos(), pl.head_pos() + Vector3(0, 0, 14))
	pl.teleport((h["position"] as Vector3) + (h["normal"] as Vector3) * 0.35)
	hand(0, Vector3(-0.6, -0.1, 0))
	hand(1, Vector3(0.6, -0.1, 0))
	var bad: int = 0
	for k: int in 8:
		await tick(6)
		pl.turn(PI / 4.0)
		await tick(2)
		for p: Paw in pl.paws:
			if not ray(pl.head_pos(), p.pos).is_empty():
				bad += 1
	ok("snap turning by a wall keeps paws on your side", bad == 0, "%d bad" % bad)


func drop() -> void:
	pl.teleport(Vector3(-20, -8.5, -31.5))
	tuck()
	var low: float = 0.0
	for k: int in 90 * 14:
		await tick()
		tuck()
		low = minf(low, pl.head_pos().y)
	ok("the long drop leads to the Star Vault", low < -60.0, "ended at y %.0f" % low)
	pl.go_home()
	await tick(60)
	ok("home button returns to camp", pl.head_pos().distance_to(pl.spawn) < 2.0)


func touch_button(b: PushButton) -> void:
	var f: Vector3 = b.global_basis.z.normalized()
	pl.teleport(b.global_position + f * 0.75 + Vector3.UP * 0.1)
	pl.paws[0].ctrl.global_position = pl.head_pos() + f * 0.2
	for k: int in 30:
		pl.body.global_position = pl.head_pos()
		pl.velocity = Vector3.ZERO
		var from: Vector3 = b.global_position + f * 0.4
		pl.paws[1].ctrl.global_position = from.lerp(b.global_position + f * 0.05, minf(1.0, k / 15.0))
		await tick()
	idle_hands()
	await tick(10)


func button_near(p: Vector3) -> PushButton:
	var best: PushButton = null
	for n: Node in get_tree().get_nodes_in_group("push_buttons"):
		var b: PushButton = n
		if best == null or b.global_position.distance_to(p) < best.global_position.distance_to(p):
			best = b
	return best


func find_label(node: Node, t: String) -> Label3D:
	for c: Node in node.find_children("*", "Label3D", true, false):
		if (c as Label3D).text.begins_with(t):
			return c
	return null


func grab_loose(want: int) -> void:
	for s: Node in get_tree().get_nodes_in_group("loose"):
		if Game.pouch.size() >= want:
			return
		var l: Loose = s
		pl.teleport(l.global_position + Vector3.UP * 0.55)
		pl.paws[1].ctrl.global_position = l.global_position + Vector3.UP * 0.1
		pl.paws[0].ctrl.global_position = pl.head_pos() + Vector3(0, -0.2, 0)
		await tick(3)
		pl.paws[1].trigger_edge = true
		await tick(3)


func economy() -> void:
	var sell: PushButton = button_near(find_label(main, "SELL").global_position + Vector3.DOWN * 0.4)
	var row: Label3D = find_label(main, "Stone pickaxe")
	ok("shop and sell machine are in camp", sell != null and row != null)
	var buy: PushButton = button_near(row.global_position + row.global_basis.x * 1.66)
	await touch_button(buy)
	ok("can't buy a pickaxe with no money", Game.level("pick") == 0)
	var trips: int = 0
	while Game.coins < 25 and trips < 8:
		await grab_loose(Game.slots())
		await touch_button(sell)
		trips += 1
	ok("scavenging stones pays for a pickaxe", Game.coins >= 25, "%d trips, %d shinies" % [trips, Game.coins])
	await touch_button(buy)
	ok("pushing BUY with a paw buys it", Game.level("pick") == 1, "%d shinies left" % Game.coins)
	pl.paws[1].toggle_pick()
	var tiers: Array = [["copper", true], ["frost", false]]
	for t: Array in tiers:
		var ore: Ore = null
		for n: Node in get_tree().get_nodes_in_group("ores"):
			if (n as Ore).id == t[0]:
				ore = n
				break
		var swings: int = 0
		while not ore.broken and swings < 12:
			swings += 1
			var up: Vector3 = ore.out.cross(Vector3.UP).normalized()
			pl.teleport(ore.global_position + ore.out * 0.85)
			for k: int in 14:
				pl.velocity = Vector3.ZERO
				var c: XRController3D = pl.paws[1].ctrl
				var ang: float = lerpf(1.2, -0.15, k / 13.0)
				var dir: Vector3 = (-ore.out).rotated(up, ang)
				c.global_transform = Transform3D(Basis.looking_at(dir, up.cross(dir)), ore.global_position + ore.out * 0.66)
				await tick()
		if t[1]:
			ok("stone pickaxe breaks copper", ore.broken, "%d swings" % swings)
			await tick(80)
			var near: int = 0
			for n: Node in get_tree().get_nodes_in_group("loose"):
				if (n as Loose).id == "copper" and (n as Loose).global_position.distance_to(ore.global_position) < 5.0:
					near += 1
			ok("three nuggets drop and stay in the cave", near == 3, str(near))
		else:
			ok("stone pickaxe can't break frostquartz", not ore.broken)
	# pass the pickaxe to the other hand
	pl.teleport(Vector3(0, -1.6, 1))
	pl.paws[1].ctrl.global_transform = Transform3D(Basis.IDENTITY, pl.head_pos() + Vector3(0.2, -0.3, -0.3))
	pl.paws[0].ctrl.global_transform = Transform3D(Basis.from_euler(Vector3(0, 1.0, 0.5)), pl.head_pos() + Vector3(0.2, -0.27, -0.45))
	await tick(2)
	grip(0, true)
	await tick(2)
	ok("you can pass the pickaxe between hands", pl.paws[0].pick_out and not pl.paws[1].pick_out)
	grip(0, false)
	pl.paws[0].toggle_pick()
	pl.paws[0].ctrl.basis = Basis.IDENTITY
	pl.paws[1].ctrl.basis = Basis.IDENTITY
	Game.pouch.clear()
	for k: int in 7:
		Game.pocket("copper")
	ok("pouch stops at its limit", Game.pouch.size() == Game.slots(), "%d of %d" % [Game.pouch.size(), Game.slots()])
	# carry a stone with grip, then throw it
	var st: Loose = get_tree().get_nodes_in_group("loose")[3]
	pl.teleport(st.global_position + Vector3.UP * 0.55)
	pl.paws[1].ctrl.global_position = st.global_position + Vector3.UP * 0.1
	st.global_basis = Basis.from_euler(Vector3(0.7, 1.9, -0.4))
	await tick(3)
	var rel: Basis = pl.paws[1].ctrl.global_basis.inverse() * st.global_basis
	grip(1, true)
	await tick(3)
	pl.paws[1].ctrl.rotate_x(0.6)
	await tick(8)
	var rel2: Basis = pl.paws[1].ctrl.global_basis.inverse() * st.global_basis
	ok("a stone keeps the angle you grabbed it at", rel.get_rotation_quaternion().angle_to(rel2.get_rotation_quaternion()) < 0.05)
	ok("grip picks up a stone", pl.paws[1].held == st)
	for k: int in 10:
		pl.paws[1].ctrl.global_position += Vector3(0, 0.03, 0)
		await tick()
	grip(1, false)
	await tick(3)
	ok("letting go throws it", pl.paws[1].held == null and st.linear_velocity.length() > 0.8, "%.1f m/s" % st.linear_velocity.length())
	var c0: int = Game.coins
	st.global_position = find_label(main, "SELL").global_position + Vector3(0, 1.1, 0) - find_label(main, "SELL").global_basis.z * 0.36
	st.linear_velocity = Vector3.ZERO
	await tick(90)
	ok("a stone dropped in the funnel sells", Game.coins > c0 or not is_instance_valid(st), "+%d" % (Game.coins - c0))


func reach() -> void:
	var bad: PackedStringArray = PackedStringArray()
	var s: CapsuleShape3D = CapsuleShape3D.new()
	s.radius = 0.19
	s.height = 0.7
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.collision_mask = 1
	for n: Node in get_tree().get_nodes_in_group("ores"):
		var o: Ore = n
		var fits: bool = false
		for d: float in [0.6, 0.8, 1.0]:
			for u: float in [0.0, 0.25, 0.5]:
				q.transform.origin = o.global_position + o.out * d + Vector3.UP * u
				fits = fits or get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
		if not fits:
			bad.append("%s %s" % [o.id, o.global_position])
	ok("you can stand next to every ore", bad.is_empty(), "%d ores %s" % [get_tree().get_nodes_in_group("ores").size(), ", ".join(bad)])


func fuzz() -> void:
	# wild flailing in every room: the head must never end up inside rock
	var rooms: Dictionary = (main.get("world") as World).data["rooms"]
	var stuck: int = 0
	for k: String in rooms.keys():
		pl.teleport((main.get("world") as World).v3(rooms[k]["c"]))
		var goal: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		var far: float = 0.0
		var a: Vector3 = pl.head_pos()
		for s: int in 90 * 12:
			for i: int in 2:
				if s % (7 + i * 4) == 0:
					goal[i] = Vector3(randf_range(-0.7, 0.7), randf_range(-1.0, 0.7), randf_range(-0.7, 0.7))
					grip(i, randf() < 0.35)
				var c: XRController3D = pl.paws[i].ctrl
				c.position = c.position.lerp(pl.cam.position + goal[i], 0.25)
			if s % 40 == 0:
				pl.cam.position += Vector3(randf_range(-0.15, 0.15), randf_range(-0.1, 0.1), randf_range(-0.15, 0.15))
			await tick()
			if s % 15 == 0:
				trace.append("%f,%f,%f" % [pl.head_pos().x, pl.head_pos().y, pl.head_pos().z])
			far = maxf(far, pl.head_pos().distance_to(a))
		if far < 1.0:
			stuck += 1
	grip(0, false)
	grip(1, false)
	ok("never gets stuck when flailing in each room", stuck == 0)
	var f: FileAccess = FileAccess.open("user://trace.csv", FileAccess.WRITE)
	f.store_string("\n".join(trace))
	f.close()
