extends SceneTree
## Picture and cost of the showcase city in one look. Run:
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --script res://tools/shot_city_themes.gd -- <out dir> <look|default> [width] [low|medium|high|ultra, default medium]
## Prints draw calls and triangles for the normal camera (140 m) and a wide one (320 m).

var _vp: SubViewport


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/city_themes"
	var look: String = args[1] if args.size() > 1 else "default"
	var width: int = int(args[2]) if args.size() > 2 else 1280
	DirAccess.make_dir_recursive_absolute(out)
	_vp = SubViewport.new()
	_vp.size = Vector2i(width, width * 9 / 16)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	_vp.add_child(main)
	for i: int in range(10):
		await process_frame
	var world: SimWorld = ShowcaseBuilder.build_showcase_world()
	if look != "default":
		world.wide.set_city_theme(world, look)
	var preset: String = args[3] if args.size() > 3 else "medium"
	var gs: GameSettings = main.get("settings") as GameSettings
	gs.apply_preset({"low": 0, "medium": 1, "high": 2, "ultra": 3}.get(preset, 1) as GameSettings.QualityPreset)
	main.call("_apply_settings", gs)
	print("QUALITY ", preset)
	main.call("bind_world", world)
	main.set("_sim_speed", 0)
	(main.get_node("MainMenu") as MainMenu).close()
	(main.get_node("DayNightController") as DayNightController).cycle_enabled = false
	for i: int in range(8):
		await process_frame
	var cam: CameraRig = main.get_node("CameraRig") as CameraRig
	var mid: Vector3 = world.terrain.tile_to_world(world.width / 2, world.height / 2)
	for dist: float in [90.0, 140.0, 320.0]:
		cam.look_at_point(mid, dist)
		for i: int in range(40):
			await process_frame
		var rid: RID = _vp.get_viewport_rid()
		var calls: int = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var prims: int = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		print("RESULT look=%s cam=%d drawcalls=%d triangles=%d buildings=%d" % [look, int(dist), calls, prims, world.buildings.size()])
		_vp.get_texture().get_image().save_png("%s/%s_%d.png" % [out, look.replace("#", ""), int(dist)])
	quit(0)
