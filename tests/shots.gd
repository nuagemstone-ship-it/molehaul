extends Node3D
## Takes a picture in each area. Run: godot res://tests/shots.tscn

func _ready() -> void:
	Game.saving = false
	Game.coins = 40
	Game.levels = {"pick": 1, "pouch": 0, "lamp": 0, "spring": 0}
	Game.pouch.assign(["pebble", "copper", "copper"])
	Game.tune = Game.TUNE_DEFAULT.duplicate()
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl: Player = main.get("player")
	pl.flat = false
	pl.scripted = true
	pl.set_physics_process(false)
	pl._hud.visible = false
	pl._wrist.visible = true
	for c: Node in pl.get_children():
		if c is Label:
			(c as Label).visible = false
	for p: Paw in pl.paws:
		p.visible = true
	var copper: Ore = null
	for n: Node in get_tree().get_nodes_in_group("ores"):
		if (n as Ore).id == "copper" and copper == null:
			copper = n
	var views: Array = [
		["camp", Vector3(0, -1.4, 6.0), Vector3(0, -1.6, -4)], ["shop", Vector3(-3.0, -1.8, 0.4), Vector3(-6, -2.1, -0.9)],
		["sell", Vector3(2.9, -1.8, 0.2), Vector3(5.2, -2.1, -1.6)], ["tune", Vector3(-2.2, -1.9, 3.3), Vector3(-4, -2.0, 5.0)],
		["pebble", Vector3(4, -4.5, -18), Vector3(-5, -6.5, -30)], ["ore", copper.global_position + copper.out * 1.5 + Vector3.UP * 0.2, copper.global_position],
		["amber", Vector3(20, -28, -38), Vector3(12, -31, -54)], ["grotto", Vector3(0, -36, -46), Vector3(-16, -41, -58)],
		["star", Vector3(-1, -65, -12), Vector3(-17, -68.5, -27)]]
	for i: int in 6:
		await get_tree().process_frame
	pl._fade_a = 0.0
	Engine.time_scale = 1.0
	for v: Array in views:
		pl.cam.look_at_from_position(v[1], v[2])
		(main.get("world") as World)._zone = ""
		var z: String = (main.get("world") as World).zone_at(v[1])
		(main.get("world") as World).env.fog_light_color = (main.get("world") as World)._fog[z]
		for i: int in 2:
			var p: Paw = pl.paws[i]
			p.pick_out = i == 1 and v[0] in ["ore", "amber"]
			p.ctrl.global_transform = pl.cam.global_transform * Transform3D(Basis.from_euler(Vector3(0.9, 0, 0)), Vector3(-0.24 if i == 0 else 0.24, -0.20, -0.46))
			p.pos = p.ctrl.global_position
			p.touching = true
			p.swing(1.0)
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://tests/raw/%s.png" % v[0])
		print(v[0], " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
