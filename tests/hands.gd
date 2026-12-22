extends Node3D
## Pictures of the hand poses.
func _ready() -> void:
	Game.saving = false
	var main: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl: Player = main.get("player")
	pl.flat = false
	pl.scripted = true
	pl.set_physics_process(false)
	for c: Node in pl.get_children():
		if c is Label:
			(c as Label).visible = false
	for p: Paw in pl.paws:
		p.visible = true
	for i: int in 6:
		await get_tree().process_frame
	pl._fade_a = 0.0
	pl.cam.look_at_from_position(Vector3(0, -1.5, 3), Vector3(0, -1.7, -4))
	var poses: Array = [{}, {"grip": 1.0, "trigger": 1.0}, {"trigger": 1.0}, {"grip": 1.0, "thumb": 1}, {"grip": 1.0, "trigger": 1.0, "thumb": 1}]
	for k: int in poses.size():
		for i: int in 2:
			var p: Paw = pl.paws[i]
			p.fake = poses[k]
			var up: float = 0.0 if k == 1 else 0.55
			p.ctrl.global_transform = pl.cam.global_transform * Transform3D(Basis.from_euler(Vector3(1.0 + up, 0.0, (0.5 if i == 0 else -0.5) * float(k != 1))), Vector3(-0.13 if i == 0 else 0.13, -0.07, -0.36))
			p.pos = p.target()
			p.state = Paw.FREE
		for f: int in 50:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im: Image = get_viewport().get_texture().get_image()
		im.save_png("res://tests/raw/hand%d.png" % k)
	get_tree().quit()
