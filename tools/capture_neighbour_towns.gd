extends SceneTree
## Fixed sample of the actual game scene, for checking both skyline silhouettes and budget.
## Run on both revisions: godot --path . --script res://tools/capture_neighbour_towns.gd -- before medium

func _init() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var label: String = args[0] if args.size() > 0 else "after"
	var quality: GameSettings.QualityPreset = GameSettings.QualityPreset.LOW if args.size() > 1 and args[1] == "low" else GameSettings.QualityPreset.MEDIUM
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	vp.add_child(main)
	for i: int in range(5):
		await process_frame
	var world: SimWorld = ShowcaseBuilder.build_showcase_world()
	var settings: GameSettings = GameSettings.new()
	settings.apply_preset(quality)
	settings.auto_performance = false
	main.set("settings", settings)
	main.call("bind_world", world)
	main.set("_sim_speed", 0)
	(main.get_node("MainMenu") as MainMenu).close()
	var mv: MapView = main.get_node("MapView") as MapView
	var sky: PackedFloat32Array = RegionMap.skyline_for_population(30000, 126)
	mv.set_neighbour_skylines([{"offset": Vector2i(world.width, 0), "size": Vector2i(128, 128), "skyline": sky}])
	var rig: CameraRig = main.get_node("CameraRig") as CameraRig
	rig.set_process(false)
	var light: DayNightController = main.get_node("DayNightController") as DayNightController
	light.cycle_enabled = false
	light.set_overcast(0.0)
	for name: String in ["TopBar", "BottomToolbar", "InfoViewBar", "BudgetPanel", "BuildingInfoPanel"]:
		var ui: CanvasLayer = main.get_node_or_null(name) as CanvasLayer
		if ui != null:
			ui.visible = false
	var focus: Vector3 = Vector3((world.width + 42.0) * world.terrain.tile_size, 10.0, 64.0 * world.terrain.tile_size)
	var bad: bool = false
	for yaw: float in [-35.0, 145.0]:
		rig.position = focus
		rig._zoom_distance = 560.0
		rig._yaw_rad = deg_to_rad(yaw)
		rig._pitch_rad = deg_to_rad(32.0)
		rig._apply_transform()
		light.apply_time(0.50)
		for i: int in range(14):
			await process_frame
		var rid: RID = vp.get_viewport_rid()
		var draws: int = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME) + RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var triangles: int = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) + RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		var path: String = "user://neighbours-%s-%d-%d.png" % [label, quality, int(yaw)]
		var img: Image = vp.get_texture().get_image()
		var error: Error = img.save_png(path) if img != null else ERR_CANT_CREATE
		print(ProjectSettings.globalize_path(path), ": ", draws, " draws, ", triangles, " triangles, image error ", error)
		bad = bad or draws <= 0 or triangles <= 0 or draws > 1000 or triangles > 700000 or error != OK
	quit(1 if bad else 0)
