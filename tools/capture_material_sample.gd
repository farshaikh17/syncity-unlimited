extends SceneTree
## Run with the normal renderer, not headless:
## godot --path . --script res://tools/capture_material_sample.gd
## One live, paused city; both material sets shown under identical camera/light.

func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("A real graphics renderer is required; no dummy images will be written.")
		quit(1)
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(1600, 900)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	vp.add_child(main)
	for i: int in range(6):
		await process_frame
	var world: SimWorld = MaterialSample.build()
	main.call("bind_world", world)
	main.set("_sim_speed", 0)
	(main.get_node("MainMenu") as MainMenu).close()
	var settings: GameSettings = main.get("settings") as GameSettings
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var quality: String = args[0] if not args.is_empty() else "medium"
	var preset: int = ["low", "medium", "high", "ultra"].find(quality)
	if preset < 0:
		printerr("Unknown quality: ", quality)
		quit(1)
		return
	settings.apply_preset(preset as GameSettings.QualityPreset)
	settings.auto_performance = false
	main.call("_apply_settings", settings)
	var sun: DayNightController = main.get_node("DayNightController") as DayNightController
	sun.cycle_enabled = false
	sun.set_overcast(0.0)
	sun.apply_time(0.50)
	var camera: CameraRig = main.get_node("CameraRig") as CameraRig
	camera.set_city_view(false)
	camera.edge_pan_enabled = false
	for child: Node in main.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = false
	var view: BuildingView = main.get_node("BuildingView") as BuildingView
	var out: String = ProjectSettings.globalize_path("res://captures/v3-134-material-sample-" + quality)
	DirAccess.make_dir_recursive_absolute(out)
	var within_budget: bool = true
	camera.input_enabled = false
	camera.idle_spin = 0.0
	for shot: Dictionary in MaterialSample.review_views():
		var focus: Vector2 = shot["focus"]
		camera.start_at(Vector3(focus.x * world.terrain.tile_size, float(shot.get("height", 8.0)), focus.y * world.terrain.tile_size), float(shot["distance"]))
		camera._yaw_rad = deg_to_rad(float(shot["yaw"]))
		camera._pitch_rad = deg_to_rad(float(shot["pitch"]))
		camera._goal_yaw = camera._yaw_rad
		camera._apply_transform()
		var locked_camera: Transform3D = camera.camera.global_transform
		for preview: bool in [false, true]:
			BuildingMaterialDetail.enable_preview(view.get_facade_material(), preview)
			BuildingMaterialDetail.enable_preview(view.get_abandoned_facade_material(), preview)
			for i: int in range(20):
				await process_frame
			var image: Image = vp.get_texture().get_image()
			var name: String = "%s-%s" % [str(shot["name"]), "after" if preview else "before"]
			if image == null or image.is_empty() or not camera.camera.global_transform.is_equal_approx(locked_camera):
				printerr("Missing graphics image or camera moved for ", name)
				quit(1)
				return
			if image.save_png(out.path_join(name + ".png")) != OK:
				printerr("Could not save ", name)
				quit(1)
				return
			var draws: int = 0
			var triangles: int = 0
			for section: RenderingServer.ViewportRenderInfoType in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
				draws += RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), section, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
				triangles += RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), section, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			print("%s: %d calls, %d triangles" % [name, draws, triangles])
			within_budget = within_budget and draws <= 1000 and triangles <= 700000
	quit(0 if within_budget else 1)
