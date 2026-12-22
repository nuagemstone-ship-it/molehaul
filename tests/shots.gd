extends Node3D
## Takes a picture in each area. Run: godot res://tests/shots.tscn   (SHOT=name,name picks some)

func _ready() -> void:
	Game.saving = false
	Game.fresh()
	Game.coins = 640
	Game.level = 5
	Game.gear_saved = [{"k": "bag1", "s": "back", "in": {"pebble": 3, "copper": 6, "iron": 4, "gold": 2, "frost_b": 1}}, {"k": "pick2", "s": "belt1"}]
	Game.tune = Game.TUNE_DEFAULT.duplicate()
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl: Player = main.get("player")
	var w: World = main.get("world")
	pl.flat = false
	pl.frozen = true
	pl.scripted = true
	for c: Node in pl.get_children():
		if c is Label:
			(c as Label).visible = false
	for p: Paw in pl.paws:
		p.visible = true
	for i: int in 8:
		await get_tree().process_frame
	var pick: Gear = pl.belt(1)
	var bag: Gear = Game.worn
	var first: Dictionary = {}
	for n: Node in get_tree().get_nodes_in_group("ores"):
		var o: Ore = n
		var key: String = o.id + ("" if o.big else "_s")
		if not first.has(key):
			first[key] = o
	var views: Array = [
		["start", Vector3(0, -2.0, 4.6), Vector3(0, -2.3, -4)], ["camp", Vector3(7.5, 0.4, 8.5), Vector3(-3, -2.8, -1.5)], ["shop", Vector3(-2.7, -2.25, 0.2), Vector3(-4.95, -2.2, -1.9)],
		["chute", Vector3(3.0, -1.95, -0.1), Vector3(4.8, -2.75, -2.2)], ["help", Vector3(1.6, -2.2, -3.6), Vector3(2.35, -2.25, -5.6)], ["ores", Vector3(5.6, -2.2, 1.5), Vector3(7.5, -2.35, 1.4)], ["tune", Vector3(-5.3, -2.2, 3.0), Vector3(-7.1, -2.45, 3.2)],
		["cart", Vector3(1.7, -1.9, -6.2), Vector3(0.1, -2.9, -8.2)], ["sun", Vector3(-3.0, -1.8, 6.5), Vector3(0.3, 5.0, 2.0)], ["people", Vector3(0.2, -2.2, 5.4), Vector3(2.2, -2.5, 7.9)], ["chest", Vector3(-3.6, -2.2, 5.2), Vector3(-5.0, -2.5, 6.6)],
		["hollow", Vector3(6, -4.5, -24), Vector3(-5, -6.5, -36)], ["lake", Vector3(24, -10, -38), Vector3(48, -14, -46)],
		["lake2", Vector3(38, -14.6, -40), Vector3(53, -11, -44)], ["under", Vector3(38, -17.5, -48), Vector3(38, -18.2, -38)], ["grotto", Vector3(-23, -20, -42), Vector3(-42, -23, -50)],
		["crystal", Vector3(-8, -32, -66), Vector3(8, -44, -78)], ["deep", Vector3(12, -70, -40), Vector3(-10, -75, -26)], ["ice", Vector3(46, -30, -78), Vector3(56, -34, -90)],
		["forge", Vector3(-34, -54, -58), Vector3(-49, -60, -68)], ["falls", Vector3(57.5, -13.6, -44), Vector3(64, -14.4, -44)]]
	for id: String in ["copper", "iron", "gold", "amber", "frost", "opal", "ruby", "star", "moon", "copper_s", "frost_s"]:
		if first.has(id):
			var o: Ore = first[id]
			views.append(["ore_" + id, o.global_position + o.out * 1.25 + Vector3.UP * 0.25, o.global_position])
	var only: String = OS.get_environment("SHOT")
	for v: Array in views:
		if only != "" and not (v[0] as String) in only.split(","):
			continue
		pl.cam.look_at_from_position(v[1], v[2])
		w._zone = ""
		w._cull_t = 0.0
		var mood: Array = World.MOOD[w.zone_at(v[1])]
		w._fog_now = mood[0]
		w._key = mood[1]
		w._shade = mood[2]
		var tool: bool = (v[0] as String).begins_with("ore") or v[0] in ["hollow", "crystal", "forge", "ice"]
		for i: int in 2:
			var p: Paw = pl.paws[i]
			p.ctrl.global_transform = pl.cam.global_transform * Transform3D(Basis.from_euler(Vector3(0.9, 0, 0)), Vector3(-0.22 if i == 0 else 0.22, -0.17, -0.40))
			p.pos = p.ctrl.global_position
			p.state = Paw.FREE
		pick.leave()
		pick.state = Gear.BELT
		bag.leave()
		if tool:
			pick.hold(pl.paws[1], true)
			pick._in_hand = pick._goal
			pick.follow(0.0)
		else:
			pick._apply()
			pick.global_position = Vector3(0, 90, 0)
		if v[0] == "chute":
			bag.hold(pl.paws[0], false)
			bag._in_hand = bag._goal
			bag.global_transform = pl.paws[0].hand_xf() * bag._goal
		else:
			bag.state = Gear.BACK
			bag._apply()
		for i: int in 14:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://tests/raw/%s.png" % v[0])
		print(v[0], " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
