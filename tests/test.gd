extends Node3D
## Drives the paws like a real player would and checks the result.
## Run: godot --headless --path . res://tests/test.tscn

var DT: float = 1.0 / 90.0
var main: Node3D
var pl: Player
var fails: int = 0
var trace: PackedStringArray = PackedStringArray()
var w: World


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
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 5)
	if OS.has_environment("HZ"):   # same as --fixed-fps, to check other headset speeds
		Engine.physics_ticks_per_second = int(OS.get_environment("HZ"))
		DT = 1.0 / Engine.physics_ticks_per_second
	Game.saving = false
	Game.fresh()
	Game.tune = Game.TUNE_DEFAULT.duplicate()
	main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	pl = main.get("player")
	pl.flat = false
	pl.scripted = true
	w = main.get("world")
	await tick(10)
	var only: String = OS.get_environment("ONLY")
	for step: String in ["start", "rest", "slopes", "run", "jump", "feel", "landing", "climb", "shove", "turn_by_wall", "drop", "economy", "backpack", "levels", "saves", "let_go_gently", "drops", "water", "lava", "rope", "gadgets", "upgrades", "restart", "reach", "fuzz"]:
		if only == "" or step in only.split(","):
			await call(step)
	print("RESULT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(fails)


func gears(kind: String) -> Array[Gear]:
	var out: Array[Gear] = []
	for n: Node in get_tree().get_nodes_in_group("gear"):
		if (n as Gear).kind == kind and not n.is_queued_for_deletion():
			out.append(n)
	return out


func start() -> void:
	pl.teleport(pl.spawn)
	idle_hands()
	await tick(90)
	var g: Dictionary = ray(pl.head_pos(), pl.head_pos() + Vector3.DOWN * 3)
	ok("you start in camp", w.zone_at(pl.head_pos()) == "camp" and not g.is_empty() and pl.on_ground, "at %s" % pl.head_pos())
	ok("the starter backpack is on your back, holds 40 and can't be seen", Game.worn != null and Game.worn.slots() == 40 and not Game.worn.visible and gears("pick").is_empty())
	ok("the big roof crystal is there and there is no way out to the sky", ray(Vector3(1.5, -1, 2.5), Vector3(1.5, 30, 2.5)).size() > 0 and w.data["suns"].size() == 2)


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
	pl.teleport(Vector3(1, -40, -72))
	idle_hands()
	var wall: Dictionary = {}
	for k: int in 24:   # find a wall with nothing to stand on below it
		var d: Vector3 = Vector3(cos(TAU * k / 24), 0, sin(TAU * k / 24))
		var t: Dictionary = ray(pl.head_pos(), pl.head_pos() + d * 20)
		if not t.is_empty() and absf((t["normal"] as Vector3).y) < 0.35:
			var c: Vector3 = (t["position"] as Vector3) - d * 0.5
			if ray(c, c + Vector3.DOWN * 4.0).is_empty():
				wall = {"position": t["position"], "d": d}
				break
	var wd: Vector3 = wall["d"]
	pl.teleport((wall["position"] as Vector3) - wd * 0.5)
	y = pl.head_pos().y
	for i: int in 2:
		hand(i, wd * 0.6 + wd.cross(Vector3.UP) * (-0.2 if i == 0 else 0.2) + Vector3.DOWN * 0.15)
	await tick(90)
	ok("no Spider-Man: a bare hand slides down walls", y - pl.head_pos().y > 0.6, "slid %.1f m" % (y - pl.head_pos().y))
	idle_hands()


func landing() -> void:
	# coming down fast must not turn into a long slide
	var worst: float = 0.0
	for k: int in 4:
		pl.teleport(Vector3(-4.0 if k % 2 == 0 else 4.0, -1.2, 3.0))
		tuck()
		await tick(3)
		pl.velocity = Vector3(5.0 if k % 2 == 0 else -5.0, 0.5, 0)
		pl._powered = true
		pl._push_t = 1.0
		var a: Vector3 = Vector3.INF
		for i: int in int(2.0 / DT):
			await tick()
			tuck()
			if a == Vector3.INF and pl.on_ground:
				a = pl.head_pos()
		if a != Vector3.INF:
			worst = maxf(worst, Vector2(pl.head_pos().x - a.x, pl.head_pos().z - a.z).length())
	ok("landing at speed doesn't make you slide", worst < 0.65 and worst > 0.0, "%.2f m at most" % worst)


func climb() -> void:
	# grab a shaft wall and go up hand over hand
	pl.teleport(Vector3(1, -40, -72))
	var best: Dictionary = {}
	for k: int in 16:
		var d: Vector3 = Vector3(cos(TAU * k / 16), 0, sin(TAU * k / 16))
		var h: Dictionary = ray(pl.head_pos(), pl.head_pos() + d * 20)
		if not h.is_empty() and (best.is_empty() or (h["position"] as Vector3).distance_to(pl.head_pos()) > (best["position"] as Vector3).distance_to(pl.head_pos()) and absf((h["normal"] as Vector3).y) < 0.4):
			best = h
	var n: Vector3 = best["normal"]
	n = Vector3(n.x, 0, n.z).normalized()
	pl.teleport((best["position"] as Vector3) + n * 0.45)
	pl.cam.look_at(pl.head_pos() - n)
	await tick(40 if Game.saving else 1)
	pl.yaw = atan2(n.x, n.z)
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
	ok("hangs from one paw without slipping", pl.head_pos().distance_to(a) < 0.10, "moved %.3f m in 1 s" % pl.head_pos().distance_to(a))
	grip(0, false)
	grip(1, false)
	idle_hands()
	pl.teleport(Vector3(1, -40, -72))
	a = pl.head_pos()
	tuck()
	await tick(45)
	ok("falls when it lets go", pl.head_pos().y < a.y - 0.4)
	pl.cam.rotation = Vector3.ZERO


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
	pl.teleport(Vector3(-6, -9.5, -37))
	tuck()
	var low: float = 0.0
	for k: int in 90 * 14:
		await tick()
		tuck()
		low = minf(low, pl.head_pos().y)
	ok("the long drop leads to the Star Mines", low < -60.0, "ended at y %.0f" % low)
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


func find_button(n: String) -> PushButton:
	return main.find_child(n, true, false)


## Takes loose stones with the trigger, like a player who has nothing yet.
func grab_loose(want: int) -> void:
	for s: Node in get_tree().get_nodes_in_group("loose"):
		if Game.worn == null or Game.worn.count() >= want:
			return
		var l: Loose = s
		pl.teleport(l.global_position + Vector3.UP * 0.55)
		pl.paws[1].ctrl.global_position = l.global_position + Vector3.UP * 0.1
		pl.paws[0].ctrl.global_position = pl.head_pos() + Vector3(0, -0.2, 0)
		await tick(3)
		pl.paws[1].trigger_edge = true
		await tick(3)


func swing_at(ore: Ore, most: int) -> int:
	var swings: int = 0
	while not ore.broken and swings < most:
		swings += 1
		var up: Vector3 = ore.out.cross(Vector3.UP).normalized()
		pl.teleport(ore.global_position + ore.out * 0.85)
		var n: int = int(0.155 / DT)
		for k: int in n:
			pl.velocity = Vector3.ZERO
			var c: XRController3D = pl.paws[1].ctrl
			var ang: float = lerpf(1.2, -0.15, k / float(n - 1))
			var dir: Vector3 = (-ore.out).rotated(up, ang)
			c.global_transform = Transform3D(Basis.looking_at(dir, up.cross(dir)), ore.global_position + ore.out * 0.66)
			await tick()
		await tick(8)
	pl.paws[1].ctrl.basis = Basis.IDENTITY
	return swings


func an_ore(id: String, big: bool) -> Ore:
	for n: Node in get_tree().get_nodes_in_group("ores"):
		if (n as Ore).id == id and (n as Ore).big == big and not (n as Ore).broken:
			return n
	return null


func economy() -> void:
	var buy: PushButton = find_button("Buy0")
	ok("shop and selling barrel are in camp", buy != null and w.chute != null and w.chute.global_position.distance_to(pl.spawn) < 9.0)
	await touch_button(buy)
	ok("can't buy a pickaxe with no money", gears("pick").is_empty())
	await grab_loose(14)
	var worth: int = Game.worn.worth()
	ok("the trigger puts stones in your backpack", Game.worn.count() >= 14, "%d stones worth %d" % [Game.worn.count(), worth])
	var early: int = await tip_out(true)
	ok("reach over your shoulder and grip: the backpack is in your hand", early >= 0)
	ok("nothing falls out until you tip it", early == 0, "%d fell" % early)
	ok("tipping it over the barrel sells everything", Game.coins == worth, "+%d of %d" % [Game.coins, worth])
	ok("letting go behind your shoulder puts it back on", Game.worn != null and Game.worn.count() == 0)
	Game.coins = maxi(Game.coins, 25)
	await touch_button(buy)
	var picks: Array[Gear] = gears("pick")
	ok("pushing BUY makes a real pickaxe pop out", picks.size() == 1 and picks[0].state == Gear.LOOSE, "%d coins left" % Game.coins)
	await tick(120)
	var pick: Gear = picks[0]
	ok("it lies on the counter", pick.global_position.distance_to(w.shop.global_position) < 1.6 and pick.global_position.y > w.shop.global_position.y + 0.1, "%.2f m up" % (pick.global_position.y - w.shop.global_position.y))
	var c: XRController3D = pl.paws[1].ctrl
	pl.teleport(pick.global_position + Vector3.UP * 0.45 + w.shop.global_basis.z * 0.4)
	c.global_position = pick.global_position + Vector3.UP * 0.06
	await tick(9)
	grip(1, true)
	await tick(4)
	ok("grip picks up a tool", pl.paws[1].gear == pick)
	pl.paws[1].quick()
	grip(1, false)
	await tick(4)
	ok("A puts it on your belt", pick.state == Gear.BELT)
	pl.paws[1].quick()
	await tick(4)
	ok("A again takes it out, and it stays without squeezing", pick.state == Gear.HAND and pick.locked and pl.paws[1].gear == pick)
	var ore: Ore = an_ore("copper", true)
	var n: int = await swing_at(ore, 12)
	ok("the stone pickaxe breaks copper in about 5 hits", ore.broken and n >= 4 and n <= 6, "%d hits" % n)
	await tick(90)
	var near: int = 0
	for l: Node in get_tree().get_nodes_in_group("loose"):
		if Game.base_id((l as Loose).id) == "copper" and (l as Loose).global_position.distance_to(ore.global_position) < 5.0:
			near += 1
	ok("four pieces drop and stay in the cave", near == 4, str(near))
	ore = an_ore("copper", false)
	n = await swing_at(ore, 12)
	ok("small copper breaks faster", ore.broken and n <= 4, "%d hits" % n)
	ore = an_ore("frost", true)
	n = await swing_at(ore, 8)
	ok("the stone pickaxe can't break frostquartz", not ore.broken)
	# hand the pickaxe over: grip the handle with the other hand
	pl.teleport(Vector3(0, -1.6, 1))
	pl.paws[1].ctrl.global_transform = Transform3D(Basis.IDENTITY, pl.head_pos() + Vector3(0.2, -0.3, -0.3))
	pl.paws[0].ctrl.global_transform = Transform3D(Basis.from_euler(Vector3(0, 1.0, 0.5)), pl.head_pos() + Vector3(0.2, -0.27, -0.45))
	await tick(8)
	grip(0, true)
	await tick(4)
	ok("you can pass a tool between hands", pl.paws[0].gear == pick and pl.paws[1].gear == null)
	# throw it: it stays where it lands
	for k: int in 8:
		pl.paws[0].ctrl.global_position += Vector3(0, 0.02, -0.06)
		await tick()
	grip(0, false)
	await tick(int(4.0 / DT))
	ok("a thrown tool stays where it lands", pick.state == Gear.LOOSE and pick.global_position.y > -6.0 and pick.linear_velocity.length() < 0.4 and pick.global_position.distance_to(pl.head_pos()) > 0.5, "%.1f m away" % pick.global_position.distance_to(pl.head_pos()))
	pl.paws[0].ctrl.basis = Basis.IDENTITY
	# carry a stone with grip, then throw it
	var st: Loose = null
	for l: Node in get_tree().get_nodes_in_group("loose"):
		if (l as Loose).freeze and w.zone_at((l as Loose).global_position) == "hollow":
			st = l
			break
	pl.teleport(st.global_position + Vector3.UP * 0.55)
	pl.paws[1].ctrl.global_position = st.global_position + Vector3.UP * 0.1
	st.global_basis = Basis.from_euler(Vector3(0.7, 1.9, -0.4))
	await tick(8)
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
	pl.paws[1].ctrl.basis = Basis.IDENTITY
	var c0: int = Game.coins
	st.global_position = w.chute.global_position + Vector3.UP * 1.0
	st.linear_velocity = Vector3.ZERO
	await tick(100)
	ok("a stone thrown in the barrel sells", Game.coins > c0, "+%d" % (Game.coins - c0))


## Reaches over the shoulder like a player would. Gives back whether the backpack is in the hand.
func take_bag(i: int) -> bool:
	var p: Paw = pl.paws[i]
	var yaw: Basis = Basis(Vector3.UP, pl.yaw)
	p.ctrl.global_transform = Transform3D(yaw, pl.head_pos() + yaw * Vector3(-0.16 if i == 0 else 0.16, -0.05, 0.22))
	await tick(14)
	grip(i, true)
	await tick(4)
	return p.gear != null and p.gear.kind == "bag"


func wear_bag(i: int) -> void:
	var p: Paw = pl.paws[i]
	var yaw: Basis = Basis(Vector3.UP, pl.yaw)
	var a: Vector3 = p.ctrl.global_position
	for k: int in 16:
		p.ctrl.global_position = a.lerp(pl.head_pos() + yaw * Vector3(-0.16 if i == 0 else 0.16, -0.05, 0.22), (k + 1) / 16.0)
		await tick()
	await tick(4)
	grip(i, false)
	await tick(4)


## Take the backpack, hold it out over (or next to) the barrel, turn it upside down, put it back on.
func tip_out(over: bool) -> int:
	var ch: Chute = w.chute
	var c: Vector3 = ch.global_position
	var side: Vector3 = ch.global_basis.z
	pl.teleport(c + side * 1.05 + Vector3.UP * 0.62)
	pl.cam.look_at(Vector3(c.x, pl.head_pos().y, c.z))
	idle_hands()
	await tick(60)
	var p: Paw = pl.paws[0]
	var got: bool = await take_bag(0)
	if not got:
		grip(0, false)
		pl.cam.rotation = Vector3.ZERO
		return -1
	var bag: Gear = p.gear
	var before: int = bag.count()
	var a: Vector3 = p.ctrl.global_position
	var b: Vector3 = (c + Vector3.UP * 0.86) if over else (pl.head_pos() + side.cross(Vector3.UP) * 0.75 + Vector3.UP * 0.05)
	for k: int in 40:
		p.ctrl.global_position = a.lerp(b, (k + 1) / 40.0)
		await tick()
	var early: int = before - bag.count()
	var base: Basis = p.ctrl.global_basis
	for k: int in 40:
		p.ctrl.global_basis = base.rotated(pl.cam.global_basis.z.normalized(), PI * (k + 1) / 40.0)
		await tick()
	await tick(int(minf(before, 60.0) * 0.12 / DT) + 110)
	for k: int in 20:
		p.ctrl.global_basis = base.rotated(pl.cam.global_basis.z.normalized(), PI * (1.0 - (k + 1) / 20.0))
		await tick()
	await wear_bag(0)
	await tick(20)
	p.ctrl.basis = Basis.IDENTITY
	pl.cam.rotation = Vector3.ZERO
	return early


func backpack() -> void:
	var bag: Gear = Game.worn
	ok("the backpack stops at 40", bag.put_in("copper", 45) == 5 and bag.count() == 40, "%d of %d" % [bag.count(), bag.slots()])
	bag.stuff.clear()
	bag.order.clear()
	for id: String in ["copper", "iron", "gold_b", "frost", "opal", "star", "pebble", "amber_s", "moon"]:
		bag.put_in(id)
	bag.put_in("copper", 20)
	var worth: int = bag.worth()
	var c0: int = Game.coins
	await tip_out(true)
	ok("a mixed backpack sells for exactly what it's worth", Game.coins - c0 == worth and bag.stuff.is_empty(), "+%d of %d" % [Game.coins - c0, worth])
	bag.put_in("copper", 3)
	c0 = Game.coins
	var loose0: int = get_tree().get_nodes_in_group("loose").size()
	await tip_out(false)
	ok("missing the barrel pays nothing and leaves the ore on the ground", Game.coins == c0 and get_tree().get_nodes_in_group("loose").size() == loose0 + 3, "%d on the ground" % (get_tree().get_nodes_in_group("loose").size() - loose0))
	# throw the backpack away: it must stay there, with everything in it
	bag.put_in("gold", 5)
	pl.teleport(Vector3(-1.0, -1.9, 3.0))
	idle_hands()
	await tick(60)
	var got: bool = await take_bag(1)
	for k: int in 14:
		pl.paws[1].ctrl.global_position += Vector3(0.0, 0.012, -0.055)
		await tick()
	grip(1, false)
	await tick(int(5.0 / DT))
	ok("you can throw the backpack and it does not come back", got and bag.state == Gear.LOOSE and Game.worn == null and bag.visible and bag.count() == 5 and bag.global_position.distance_to(pl.head_pos()) > 1.0, "%.1f m away, %d pieces inside" % [bag.global_position.distance_to(pl.head_pos()), bag.count()])
	# the lost-and-found chest calls it back when you want
	bag.global_position = Vector3(0, -8, -33)
	await touch_button(find_button("CallGear"))
	await tick(150)
	var chest: Node3D = find_button("CallGear").get_parent()
	ok("the lost-and-found chest brings it back", bag.global_position.distance_to(chest.global_position) < 4.0, "%.1f m from the chest" % bag.global_position.distance_to(chest.global_position))
	# a whole backpack thrown in the barrel
	c0 = Game.coins
	bag.freeze = false
	bag.global_position = w.chute.global_position + Vector3.UP * 1.2
	bag.linear_velocity = Vector3.ZERO
	await tick(int(3.5 / DT))
	ok("a backpack thrown in the barrel gets emptied and spat out", Game.coins - c0 == 5 * Game.value_of("gold") and bag.count() == 0 and bag.global_position.distance_to(w.chute.global_position) > 0.6, "+%d, lands %.1f m away" % [Game.coins - c0, bag.global_position.distance_to(w.chute.global_position)])
	pl.teleport(bag.global_position + Vector3(0, 0.6, 0))
	pl.paws[1].ctrl.global_position = bag.global_position + Vector3.UP * 0.1
	await tick(9)
	grip(1, true)
	await tick(6)
	got = pl.paws[1].gear == bag
	await wear_bag(1)
	ok("pick it up and put it on again", got and Game.worn == bag)
	for n: Node in get_tree().get_nodes_in_group("loose"):
		if not (n as Loose).freeze:
			n.queue_free()
	await tick(2)


func levels() -> void:
	Game.level = 1
	Game.coins = 5000
	Game.changed.emit()
	await touch_button(find_button("Tab1"))
	var bags: int = gears("bag").size()
	await touch_button(find_button("Buy2"))
	ok("a level 3 backpack can't be bought at level 1", w.shop.tab == 1 and gears("bag").size() == bags and Game.coins == 5000)
	await touch_button(find_button("Tab0"))
	await touch_button(find_button("Buy1"))
	ok("the second pickaxe needs no level and costs 300", Game.coins == 4700 and Game.best_tier() == 2, "%d coins left" % Game.coins)
	await touch_button(find_button("Buy1"))
	await touch_button(find_button("Buy2"))
	ok("you can buy the same thing again and again", gears("pick").size() >= 3 and gears("bag").size() == bags + 1, "%d pickaxes, %d backpacks" % [gears("pick").size(), gears("bag").size()])
	var cost: int = Game.level_cost()
	var c0: int = Game.coins
	await touch_button(find_button("LevelUp"))
	await touch_button(find_button("LevelUp"))
	ok("levels are bought with coins", Game.level == 3 and Game.coins < c0, "first one %d coins, now level %d" % [cost, Game.level])
	await touch_button(find_button("Tab1"))
	await touch_button(find_button("Buy2"))
	ok("at level 3 the bigger backpack is yours", gears("bag").any(func(g: Gear) -> bool: return g.id == "bag2"))
	await touch_button(find_button("Buy1"))
	ok("upgrades are bought once", Game.up("claws") == 1 and not Game.can_buy("claws"))
	Game.ups["claws"] = 0


func saves() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict()))
	var n: int = gears("pick").size() + gears("bag").size()
	var coins: int = Game.coins
	Game.fresh()
	Game.from_dict(d)
	ok("saving keeps coins, level and every tool where you left it", Game.coins == coins and Game.level == 3 and Game.gear_saved.size() == n, "%d things" % Game.gear_saved.size())
	Game.from_dict({"coins": 77, "levels": {"pick": 3, "pouch": 2, "lamp": 1, "spring": 0, "claws": 1, "magnet": 0, "glider": 0}, "pouch": ["copper", "copper", "opal"], "tune2": {}})
	ok("an old save from version 0.5 still works", Game.coins == 77 and Game.level == 8 and Game.gear_saved.size() == 2 and int(Game.gear_saved[0]["in"]["copper"]) == 2 and Game.up("claws") == 1, "level %d" % Game.level)
	Game.fresh()
	Game.gear_saved = []
	Game.changed.emit()


func let_go_gently() -> void:
	# a hand that opens without moving at all: the stone has to fall, at every frame rate
	var l: Loose = Loose.make("iron")
	w.add_child(l)
	pl.teleport(Vector3(-1.0, -2.0, 3.0))
	idle_hands()
	await tick(30)
	l.freeze = true
	l.global_position = pl.paws[1].palm()
	await tick(8)
	grip(1, true)
	await tick(int(0.8 / DT))
	var y: float = l.global_position.y
	var had: bool = pl.paws[1].held == l
	grip(1, false)
	await tick(int(1.2 / DT))
	ok("a stone falls when you gently open your hand", had and y - l.global_position.y > 0.10, "%.2f m down, held: %s, %s" % [y - l.global_position.y, had, l.linear_velocity])
	l.queue_free()


## Every piece that ever drops must stay in the cave: no falling through the floor, no rolling off.
func drops() -> void:
	var before: Dictionary = {}
	for n: Node in get_tree().get_nodes_in_group("loose"):
		before[n] = true
	var n_ores: int = 0
	for n: Node in get_tree().get_nodes_in_group("ores"):
		var o: Ore = n
		if not o.broken:
			o.shatter()
			n_ores += 1
	var from: Dictionary = {}
	for n: Node in get_tree().get_nodes_in_group("loose"):
		if not before.has(n):
			from[n] = (n as Loose).global_position
	await tick(int(9.0 / DT))
	for k: int in 6:   # a piece may still be on its way down a shaft: give those a little longer
		var falling: int = 0
		for n: Variant in from.keys():
			if is_instance_valid(n) and (n as Loose).global_position.y > -90.0 and (n as Loose).linear_velocity.y < -0.6:
				falling += 1
		if falling == 0:
			break
		await tick(int(1.0 / DT))
	var lost: int = 0
	var moving: int = 0
	var far: float = 0.0
	for n: Variant in from.keys():
		if not is_instance_valid(n):
			lost += 1
			continue
		var l: Loose = n
		var p: Vector3 = l.global_position
		if p.y < -90.0 or ray(p + Vector3.UP * 0.05, p + Vector3.DOWN * 1.0).is_empty():
			lost += 1
			if lost < 6:
				print("  lost ", l.id, " from ", from[n], " to ", p, " v ", l.linear_velocity)
		elif l.linear_velocity.length() > 0.3:
			moving += 1
		var flat: Vector3 = p - (from[n] as Vector3)
		flat.y = 0.0
		far = maxf(far, flat.length()) if p.y > (from[n] as Vector3).y - 3.0 else far
	ok("every dropped piece stays in the cave and settles", lost == 0 and moving <= from.size() / 40, "%d ores, %d pieces, %d lost, %d still moving after 9 s, furthest roll %.1f m" % [n_ores, from.size(), lost, moving, far])
	for n: Variant in from.keys():
		if is_instance_valid(n):
			(n as Loose).queue_free()
	for n: Node in get_tree().get_nodes_in_group("ores"):
		(n as Ore)._back = 0.05
	await tick(int(1.2 / DT))
	var back: int = 0
	for n: Node in get_tree().get_nodes_in_group("ores"):
		back += int(not (n as Ore).broken and (n as Ore)._vis.visible and (n as Ore)._vis.scale.x > 0.9)
	ok("ore grows back", back == get_tree().get_nodes_in_group("ores").size(), "%d nodes, after %d s in the game" % [back, int(Ore.RESPAWN)])


func lava() -> void:
	pl.teleport(Vector3(-47, -59.5, -67))
	tuck()
	var top: float = -INF
	var low: float = INF
	for k: int in int(5.0 / DT):
		await tick()
		tuck()
		low = minf(low, pl.head_pos().y)
		if k > int(1.5 / DT):
			top = maxf(top, pl.head_pos().y)
	ok("lava bounces you back up", low > -62.2 and top > -60.2, "between %.1f and %.1f, lava at %.1f" % [low, top, w.lava_level(Vector3(-47, -61.5, -67))])


func gadgets() -> void:
	var hook: Gear = Gear.make("hook")
	w.add_child(hook)
	pl.teleport(Vector3(0, -1.5, 5.0))
	idle_hands()
	await tick(20)
	hook.hold(pl.paws[1], true)
	var c: XRController3D = pl.paws[1].ctrl
	var to: Dictionary = ray(pl.head_pos(), pl.head_pos() + Vector3(0.3, 0.35, -1).normalized() * 18)
	c.global_basis = Basis.looking_at(((to["position"] as Vector3) - c.global_position).normalized())
	await tick(8)
	var far: float = pl.head_pos().distance_to(to["position"])
	pl.paws[1].trigger = true
	pl.paws[1].trigger_edge = true
	await tick(int(2.2 / DT))
	ok("the hookshot pulls you to the wall", pl.head_pos().distance_to(to["position"]) < 2.2 and far > 5.0, "from %.1f m to %.1f m" % [far, pl.head_pos().distance_to(to["position"])])
	pl.paws[1].trigger = false
	await tick(60)
	ok("let go and it comes back", hook.hook_state == 0)
	hook.leave()
	hook.queue_free()
	c.basis = Basis.IDENTITY
	var boom: Gear = Gear.make("boom1")
	w.add_child(boom)
	var ore: Ore = an_ore("opal", true)
	pl.teleport(ore.global_position + ore.out * 7.0)
	boom.global_position = ore.global_position + ore.out * 0.7
	boom.player = pl
	boom._fuse = 3.2
	await tick(int(3.6 / DT))
	ok("dynamite blows ore out of the wall", ore.broken and not is_instance_valid(boom))
	var drill: Gear = Gear.make("drill")
	w.add_child(drill)
	ore = an_ore("moon", true)
	pl.teleport(ore.global_position + ore.out * 0.9)
	drill.hold(pl.paws[1], true)
	c.global_basis = Basis.looking_at(-ore.out, Vector3.UP if absf(ore.out.y) < 0.9 else Vector3.RIGHT)
	pl.paws[1].trigger = true
	var secs: float = 0.0
	while not ore.broken and secs < 12.0:
		pl.velocity = Vector3.ZERO
		pl.teleport(ore.global_position + ore.out * 0.9)
		c.global_position = ore.global_position + ore.out * 0.62
		await tick()
		secs += DT
	ok("the rock drill melts moonstone", ore.broken, "%.1f s" % secs)
	pl.paws[1].trigger = false
	drill.leave()
	drill.queue_free()
	c.basis = Basis.IDENTITY
	for n: Node in get_tree().get_nodes_in_group("loose"):
		if not (n as Loose).freeze:
			n.queue_free()


func restart() -> void:
	Game.coins = 900
	Game.level = 9
	Game.ups["spring"] = 1
	Game.tune["jump"] = 1.5
	var b: PushButton = find_button("Restart")
	var f: Vector3 = b.global_basis.z.normalized()
	pl.teleport(b.global_position + Vector3(0.45, 0.5, 0.0))
	for k: int in int(1.2 / DT):   # a short touch does nothing
		pl.velocity = Vector3.ZERO
		pl.paws[1].ctrl.global_position = b.global_position + f * 0.07
		await tick()
	pl.paws[1].ctrl.global_position = pl.head_pos() + Vector3(0.2, 0.2, 0)
	await tick(20)
	ok("a short push does not reset anything", Game.level == 9 and Game.coins == 900)
	for k: int in int(3.6 / DT):
		if Game.level == 1:
			break
		pl.velocity = Vector3.ZERO
		pl.paws[1].ctrl.global_position = b.global_position + f * 0.07
		await tick()
	await tick(10)
	ok("holding the red button 3 seconds starts over", Game.coins == 0 and Game.level == 1 and Game.up("spring") == 0 and gears("bag").size() == 1 and gears("pick").is_empty() and Game.worn != null)
	ok("your movement settings survive that", is_equal_approx(Game.t("jump"), 1.5))
	Game.tune = Game.TUNE_DEFAULT.duplicate()
	idle_hands()


func slopes() -> void:
	# drop onto sloping ground in many places without using your hands: you must stay put
	var bad: int = 0
	var tried: int = 0
	var worst: float = 0.0
	for k: int in 400:
		if tried >= 25:
			break
		var h: Dictionary = ray(Vector3(randf_range(-10, 10), -2.5, randf_range(-40, -22)), Vector3(0, 0, 0) + Vector3(0, -30, 0) + Vector3(0, 0, 0))
		var x: Vector3 = Vector3(randf_range(-10, 10), -3.0, randf_range(-40, -22))
		h = ray(x, x + Vector3.DOWN * 9)
		if h.is_empty() or (h["normal"] as Vector3).y > 0.93 or (h["normal"] as Vector3).y < 0.62:
			continue
		pl.teleport((h["position"] as Vector3) + Vector3.UP * 0.75)
		tuck()
		await tick(35)
		if not pl.on_ground:
			continue
		tried += 1
		var a: Vector3 = pl.head_pos()
		await tick(60)
		worst = maxf(worst, pl.head_pos().distance_to(a))
		if pl.head_pos().distance_to(a) > 0.03:
			bad += 1
	ok("you don't slide on slopes unless you push", bad == 0 and tried > 10, "%d slopes, worst drift %.3f m" % [tried, worst])


func water() -> void:
	pl.teleport(Vector3(26.5, -18.6, -34.5))
	tuck()
	await tick(10)
	pl.velocity = Vector3.ZERO
	var a: Vector3 = pl.head_pos()
	for k: int in int(4.0 / DT):
		await tick()
		tuck()
	var lv: float = w.water_level(pl.head_pos())
	ok("under water you weigh nothing: no pushing up, no sinking", lv > -20.0 and pl.head_pos().distance_to(a) < 0.06, "moved %.3f m in 4 s" % pl.head_pos().distance_to(a))
	pl.teleport(Vector3(38, -13, -39.5))
	tuck()
	for k: int in int(6.0 / DT):
		await tick()
		tuck()
	a = pl.head_pos()
	await tick(int(1.0 / DT))
	ok("you come to rest in the water after a dive", pl.head_pos().distance_to(a) < 0.08 and a.y < lv + 0.3, "%.1f m below the surface" % (lv - a.y))
	pl.teleport(Vector3(26.5, -18.2, -34.2))
	tuck()
	await tick(5)
	a = pl.head_pos()
	for c: int in 5:   # strokes back, and forward again without leaving the water
		await stroke(2, Vector3(0, -0.15, -0.55), Vector3(0, -0.20, 0.25), 0.35)
		await stroke(2, Vector3(0, -0.20, 0.25), Vector3(0, -0.15, -0.55), 0.45)
	ok("paddling with open hands swims forward", a.z - pl.head_pos().z > 1.8, "%.1f m in 5 strokes" % (a.z - pl.head_pos().z))
	pl.teleport(Vector3(26.5, -18.2, -34.2))
	tuck()
	await tick(5)
	a = pl.head_pos()
	grip(1, true)
	await stroke(1, Vector3(0, 0.35, -0.1), Vector3(0, -0.40, -0.1), 0.40)
	grip(1, false)
	await tick(20)
	ok("a closed fist pulls you through the water", pl.head_pos().y - a.y > 0.45, "%.2f m up with one pull" % (pl.head_pos().y - a.y))


func rope() -> void:
	var r: Dictionary = w.data["ropes"][4]
	var top: Vector3 = w.v3(r["t"])
	var low: Vector3 = top + Vector3.DOWN * (float(r["h"]) - 0.5)
	pl.teleport(low + Vector3(0, 0, 0.45))
	var y0: float = pl.head_pos().y
	var n: int = 0
	for c: int in 8:
		var i: int = c % 2
		var goal: Vector3 = Vector3(top.x, minf(pl.head_pos().y + 0.35, top.y - 0.3), top.z + 0.05)
		var from: Vector3 = goal + Vector3(0, 0, 0.35)
		for k: int in 12:
			pl.paws[i].ctrl.global_position = from.lerp(goal, (k + 1) / 12.0)
			if k == 9:
				grip(i, true)
			await tick()
		n += int(pl.paws[i].grabbed)
		grip(1 - i, false)
		var s: Vector3 = pl.paws[i].ctrl.position
		for k: int in 20:
			pl.paws[i].ctrl.position = s.lerp(s + Vector3.DOWN * 0.65, (k + 1) / 20.0)
			await tick()
	ok("you can climb a rope", pl.head_pos().y - y0 > 2.5, "%.1f m up, %d of 8 grabs" % [pl.head_pos().y - y0, n])
	grip(0, false)
	grip(1, false)


func upgrades() -> void:
	Game.ups["glider"] = 1
	pl.teleport(Vector3(8, -61, -35))
	await tick(2)
	for i: int in 2:
		hand(i, Vector3(-0.6 if i == 0 else 0.6, 0.2, -0.1))
		grip(i, true)
	await tick(60)
	ok("the leaf glider slows your fall", pl.gliding and pl.velocity.y > -1.8, "%.1f m/s down, %.1f forward" % [-pl.velocity.y, Vector2(pl.velocity.x, pl.velocity.z).length()])
	grip(0, false)
	grip(1, false)
	Game.ups["glider"] = 0
	Game.ups["magnet"] = 1
	pl.teleport(Vector3(0, -2.2, 0.5))
	idle_hands()
	if Game.worn == null:
		var bag: Gear = Gear.make("bag1")
		bag.player = pl
		w.add_child(bag)
		bag.to_back()
	Game.worn.stuff.clear()
	Game.worn.order.clear()
	var l: Loose = Loose.make("gold")
	w.add_child(l)
	l.global_position = pl.head_pos() + Vector3(1.3, 0, 0)
	await tick(int(1.8 / DT))
	ok("the magnet pulls ore into your backpack", Game.worn.stuff.has("gold"))
	Game.ups["magnet"] = 0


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
	var rooms: Dictionary = w.data["rooms"]
	var stuck: int = 0
	for k: String in rooms.keys():
		pl.teleport(w.v3(rooms[k]["c"]) + (Vector3(4, -4, 4) if k == "deep" else Vector3.ZERO))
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
