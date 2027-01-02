extends SceneTree
## Houses in a theme that uses the game's own building shapes (timber walls, shingle roofs), and towers with Roof Gardens on.
## Run under xvfb: godot --path . --script res://tools/shot_textures.gd -- <out folder> [theme]

func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/textures"
	var theme: String = args[1] if args.size() > 1 else "american"
	DirAccess.make_dir_recursive_absolute(out_dir)
	for shot: String in ["houses", "roofs"]:
		var world: SimWorld = LookCity.build(shot == "houses")
		if shot == "houses":
			for b: Dictionary in world.buildings.values():
				b["theme"] = theme
		else:
			world.policies.active.append("roof_gardens")
		var vp: SubViewport = SubViewport.new()
		vp.size = Vector2i(1280, 720)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
		vp.add_child(main)
		for i: int in range(4):
			await process_frame
		world.wide.weather.enabled = false
		main.call("bind_world", world)
		main.set("_sim_speed", 0)
		(main.get_node("MainMenu") as MainMenu).close()
		var settings: GameSettings = main.get("settings") as GameSettings
		settings.apply_preset(1 as GameSettings.QualityPreset)
		settings.auto_performance = false
		main.call("_apply_settings", settings)
		var day_night: DayNightController = main.get_node("DayNightController") as DayNightController
		day_night.cycle_enabled = false
		day_night.apply_time(0.42)
		(main.get_node("CameraRig") as CameraRig).set_city_view(true)
		for layer: Node in main.find_children("*", "CanvasLayer", true, false):
			(layer as CanvasLayer).visible = false
		(main.get_node("ProblemIcons") as Node3D).visible = false
		# A garden shed for the first picture (the tool looks for the yard behind a low home), the tallest block for the second.
		var best: Dictionary = {}
		var score: float = -INF
		for b: Dictionary in world.buildings.values():
			var s: float = -(Vector2(b["origin"] as Vector2i) - Vector2(70, 77)).length() if shot == "houses" else float(b.get("height_m", 6.0))
			if s > score:
				score = s
				best = b
		var at: Vector3 = world.terrain.tile_to_world((best["origin"] as Vector2i).x, (best["origin"] as Vector2i).y)
		var cam: Camera3D = Camera3D.new()
		cam.fov = 40.0
		vp.add_child(cam)
		cam.position = at + (Vector3(34.0, 30.0, 46.0) if shot == "houses" else Vector3(75.0, float(best.get("height_m", 40.0)) + 100.0, 95.0))
		cam.look_at(at + Vector3(0.0, 0.0 if shot == "houses" else float(best.get("height_m", 40.0)) * 0.6, 0.0))
		for i: int in range(30):
			await process_frame
			cam.make_current()
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/%s.png" % [out_dir, shot])
		vp.queue_free()
		await process_frame
	quit(0)
