extends SceneTree
## Disaster damage, a broken public building, money trouble and a burnt plot, from one fixed camera in the look-test city.
## Run under xvfb: godot --path . --script res://tools/shot_trouble.gd -- <out folder>

func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/trouble"
	var world: SimWorld = LookCity.build(false)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	vp.add_child(main)
	for i: int in range(6):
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

	# No water or power warnings in the picture, so the new marks stand out.
	for bld: Dictionary in world.buildings.values():
		bld["has_water"] = true
		bld["has_power"] = true
		bld["unemployed_ratio"] = 0.0
		bld["abandoned"] = false
	# The public building with the lowest buildings round it, so that the ground can be seen.
	var service: Dictionary = {}
	var lowest: float = INF
	for s: Dictionary in world.services.service_buildings.values():
		if str(s["category"]) in ["park", "landmark"]:
			continue
		var tall: float = 0.0
		var count: int = 0
		for bld: Dictionary in world.buildings.values():
			if (bld["origin"] as Vector2i).distance_to(s["origin"] as Vector2i) < 8.0:
				tall += float(bld.get("height_m", 6.0))
				count += 1
		if count >= 8 and tall / float(count) < lowest:
			lowest = tall / float(count)
			service = s
	var at_tile: Vector2i = service["origin"]
	print("public building ", service.get("name"), " at ", at_tile)
	var near: Array = world.buildings.keys()
	near.sort_custom(func(a: int, b: int) -> bool: return (world.buildings[a]["origin"] as Vector2i).distance_to(at_tile) < (world.buildings[b]["origin"] as Vector2i).distance_to(at_tile))
	var at: Vector3 = world.terrain.tile_to_world(at_tile.x, at_tile.y)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 40.0
	vp.add_child(cam)
	cam.position = at + Vector3(90.0, 105.0, 125.0)
	cam.look_at(at)
	var shoot: Callable = func(name: String) -> void:
		for i: int in range(40):
			await process_frame
			cam.make_current()
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	await shoot.call("before")
	for k: int in [0, 3, 6]:
		world.wide.disasters._wreck(world, {"lost": 0, "damaged": 0, "cost": 0}, near[k], false)
	var gone: Dictionary = world.buildings[near[10]]
	world.fires._leave_rubble(world, gone)
	world.remove_building(near[10], false)
	service["broken"] = true
	world.budget.months_in_bankruptcy = 3
	main.problem_icons.rebuild()
	await shoot.call("after")
	quit(0)
