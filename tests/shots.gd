extends Node3D
## Takes a picture in each area. Run: godot res://tests/shots.tscn

func _ready() -> void:
	Game.saving = false
	Game.coins = 640
	Game.levels = {"pick": 2, "pouch": 1, "lamp": 0, "spring": 0, "claws": 0, "magnet": 0, "glider": 0}
	Game.pouch.assign(["pebble", "copper", "iron", "copper", "gold", "frost", "geode"])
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
	pl.pouch.visible = true
	for p: Paw in pl.paws:
		p.visible = true
	var first: Dictionary = {}
	for n: Node in get_tree().get_nodes_in_group("ores"):
		if not first.has((n as Ore).id):
			first[(n as Ore).id] = n
	var near: Callable = func(id: String) -> Array:
		var o: Ore = first[id]
		return ["ore_" + id, o.global_position + o.out * 1.3 + Vector3.UP * 0.25, o.global_position]
	var views: Array = [
		["camp", Vector3(0, -1.6, 7.5), Vector3(0, -2.0, -4)], ["shop", Vector3(-3.4, -2.2, -0.6), Vector3(-6.2, -2.35, -2.6)],
		["chute", Vector3(2.9, -1.95, -0.4), Vector3(4.6, -2.6, -2.2)], ["fire", Vector3(0.5, -2.1, 4.6), Vector3(-3.4, -2.6, 2.6)],
		["hollow", Vector3(6, -4.5, -24), Vector3(-5, -6.5, -36)], ["lake", Vector3(24, -10, -38), Vector3(48, -14, -46)],
		["lake2", Vector3(38, -14.6, -40), Vector3(53, -11, -44)], ["under", Vector3(38, -17.5, -48), Vector3(30, -18.5, -38)],
		["grotto", Vector3(-23, -20, -42), Vector3(-42, -23, -50)], ["crystal", Vector3(-8, -32, -66), Vector3(8, -44, -78)],
		["deep", Vector3(12, -70, -40), Vector3(-10, -75, -26)], ["falls", Vector3(57.5, -13.6, -44), Vector3(64, -14.4, -44)],
		near.call("copper"), near.call("iron"), near.call("gold"), near.call("amber"), near.call("frost"), near.call("opal"), near.call("star"), ["tune", Vector3(-3.6, -2.2, 4.2), Vector3(-5.2, -2.45, 5.6)]]
	var only: String = OS.get_environment("SHOT")
	for i: int in 8:
		await get_tree().process_frame
	for v: Array in views:
		if only != "" and not (v[0] as String) in only.split(","):
			continue
		pl.cam.look_at_from_position(v[1], v[2])
		w._zone = ""
		w._fog_now = World.MOOD[w.zone_at(v[1])][0]
		w._key = World.MOOD[w.zone_at(v[1])][1]
		w._shade = World.MOOD[w.zone_at(v[1])][2]
		for i: int in 2:
			var p: Paw = pl.paws[i]
			p.pick_out = i == 1 and ((v[0] as String).begins_with("ore") or v[0] in ["hollow", "crystal"])
			p.bag = pl.pouch if i == 0 and v[0] == "chute" else null
			p.ctrl.global_transform = pl.cam.global_transform * Transform3D(Basis.from_euler(Vector3(0.9, 0, 0)), Vector3(-0.22 if i == 0 else 0.22, -0.17, -0.40))
			p.pos = p.ctrl.global_position
			p.state = Paw.TOUCH if v[0] in ["camp", "lake"] else Paw.FREE
			p.swing(1.0)
		if v[0] == "chute":
			pl.pouch.global_transform = Transform3D(pl.cam.global_basis * Basis.from_euler(Vector3(0.7, 0.4, -0.5)) * Basis.from_scale(Vector3.ONE * 1.0), pl.paws[0].pos + pl.cam.global_basis * Vector3(0.05, -0.02, -0.12))
		else:
			pl.pouch.global_transform = Transform3D(Basis(), Vector3(0, 50, 0))
		for i: int in 14:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://tests/raw/%s.png" % v[0])
		print(v[0], " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
