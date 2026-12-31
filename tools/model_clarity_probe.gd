extends SceneTree
## S0: compare one setting at a time in the real city, including service landmarks.
## godot --path . --script res://tools/model_clarity_probe.gd -- captures/clarity tv_studio 1
## For a non-rendering placement/configuration smoke test, add --validate-only after the preset.
## A rendered run requires a display and Forward+; never treats a headless image as evidence.

const VIEWS: Array = [["near", 55.0, 0.42], ["usual", 150.0, 0.42], ["night", 90.0, 0.04]]
const VARIANTS: Array[String] = ["baseline", "no_fog", "native_scale", "no_fxaa", "fsr", "bias_only", "fsr_bias"]
const NEAR_TILE: Vector2i = Vector2i(68, 76)


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		_fail("Specify output directory and service id")
		return
	var validate: bool = args.has("--validate-only")
	if not validate and (DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus"):
		_fail("Forward+ with a display is required for comparable pictures")
		return
	var only: String = ""
	for a: String in args:
		if a.begins_with("--only="):
			only = a.substr(7)
	var preset: int = int(args[2]) if args.size() > 2 else 1
	if preset < 0 or preset > 3:
		_fail("Preset must be 0-3")
		return
	var world: SimWorld = LookCity.build(false)
	var id: String = args[1]
	if not world.services.has_def(id):
		_fail("Service absent in this checkout: " + id)
		return
	var size_value: Array = world.services.get_def(id).get("size", [1, 1])
	var size: Vector2i = Vector2i(int(size_value[0]), int(size_value[1]))
	var spot: Vector2i = _spot(world, size)
	if spot.x < 0:
		_fail("No suitable plot")
		return
	world.command_bus.bulldoze(Rect2i(spot, size))
	if world.services.place_service(spot, id, world) < 0:
		_fail("Could not place service " + id)
		return
	world.wide.weather.enabled = false
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	vp.add_child(main)
	for i: int in range(6):
		await process_frame
	main.call("bind_world", world)
	main.set("_sim_speed", 0)
	(main.get_node("MainMenu") as MainMenu).close()
	var settings: GameSettings = main.get("settings")
	settings.apply_preset(preset as GameSettings.QualityPreset)
	settings.auto_performance = false
	main.call("_apply_settings", settings)
	var day_night: DayNightController = main.get_node("DayNightController")
	day_night.cycle_enabled = false
	var env: Environment = day_night.world_env.environment
	var rig: CameraRig = main.get_node("CameraRig")
	rig.set_city_view(true)
	var icons: Node = main.get_node_or_null("ProblemIcons")
	if icons != null:
		icons.set("visible", false)
	var focus: Vector3 = world.terrain.tile_to_world(spot.x + size.x / 2, spot.y + size.y / 2)
	var baseline: Dictionary = {"fog": env.fog_enabled, "scale": vp.scaling_3d_scale, "aa": vp.screen_space_aa, "mode": vp.scaling_3d_mode, "bias": vp.texture_mipmap_bias}
	if not validate and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args[0])) != OK:
		_fail("Could not create output folder")
		return
	var results: Array[Dictionary] = []
	for view: Array in VIEWS:
		day_night.apply_time(float(view[2]))
		rig.start_at(focus, float(view[1]))
		# start_at leaves the rig's glide goal where it was, so the camera drifted between variants on slow machines.
		rig.set("_goal_pos", Vector3(focus.x, 0.0, focus.z))
		rig.input_enabled = false
		for i: int in range(12):
			await process_frame
		for variant: String in VARIANTS:
			if only != "" and variant != only:
				continue
			_apply_variant(vp, env, baseline, variant)
			if validate:
				if not _matches(vp, env, baseline, variant):
					_fail("Variant did not apply: " + variant)
					return
				continue
			for i: int in range(12):
				await process_frame
			await RenderingServer.frame_post_draw
			if not _matches(vp, env, baseline, variant):
				_fail("Variant changed during capture: " + variant)
				return
			var file: String = "%s_%s_%s.png" % [id, view[0], variant]
			if vp.get_texture().get_image().save_png(args[0].path_join(file)) != OK:
				_fail("Could not save " + file)
				return
			results.append({"file": file, "view": view[0], "variant": variant,
				"scale": vp.scaling_3d_scale, "fog": env.fog_enabled, "fog_density": env.fog_density,
				"aa": vp.screen_space_aa, "scaling_mode": vp.scaling_3d_mode,
				"draw_calls": _count(vp, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
				"triangles": _count(vp, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)})
	if validate:
		print("S0 validation passed: placed %s and checked %d view/variant combinations; no images rendered" % [id, VIEWS.size() * VARIANTS.size()])
	else:
		var report: FileAccess = FileAccess.open(args[0].path_join("metrics.json"), FileAccess.WRITE)
		if report == null:
			_fail("Could not write metrics")
			return
		report.store_string(JSON.stringify({"service": id, "preset": preset, "renderer": RenderingServer.get_current_rendering_method(), "shots": results}, "\t"))
		report.close()
	quit(0)


func _apply_variant(vp: Viewport, env: Environment, baseline: Dictionary, variant: String) -> void:
	env.fog_enabled = bool(baseline.fog) and variant != "no_fog"
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if variant in ["fsr", "fsr_bias"] else int(baseline.mode) as Viewport.Scaling3DMode
	# Textures are read for the small picture, then stretched: a negative bias reads them as if drawn at full size.
	vp.texture_mipmap_bias = log(float(baseline.scale)) / log(2.0) if variant in ["bias_only", "fsr_bias"] else float(baseline.bias)
	vp.scaling_3d_scale = 1.0 if variant == "native_scale" else float(baseline.scale)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if variant == "no_fxaa" else int(baseline.aa) as Viewport.ScreenSpaceAA


func _matches(vp: Viewport, env: Environment, baseline: Dictionary, variant: String) -> bool:
	return (env.fog_enabled == (bool(baseline.fog) and variant != "no_fog")
		and is_equal_approx(vp.scaling_3d_scale, 1.0 if variant == "native_scale" else float(baseline.scale))
		and vp.screen_space_aa == (Viewport.SCREEN_SPACE_AA_DISABLED if variant == "no_fxaa" else int(baseline.aa))
		and vp.scaling_3d_mode == (Viewport.SCALING_3D_MODE_FSR if variant in ["fsr", "fsr_bias"] else int(baseline.mode)))


func _spot(world: SimWorld, size: Vector2i) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: float = INF
	for y: int in range(NEAR_TILE.y - 30, NEAR_TILE.y + 20):
		for x: int in range(NEAR_TILE.x - 30, NEAR_TILE.x + 30):
			if x + size.x >= world.width or y + size.y >= world.height:
				continue
			var free: bool = true
			var road: int = 0
			for k: int in range(size.x):
				for j: int in range(size.y):
					if world.terrain.is_water_tile(x + k, y + j) or world.road_graph.has_road(Vector2i(x + k, y + j)):
						free = false
				if world.road_graph.has_road(Vector2i(x + k, y + size.y)):
					road += 1
			var d: float = Vector2(x - NEAR_TILE.x, y - NEAR_TILE.y).length()
			if free and road == size.x and d < best_d:
				best_d = d
				best = Vector2i(x, y)
	return best


func _count(vp: Viewport, what: RenderingServer.ViewportRenderInfo) -> int:
	var rid: RID = vp.get_viewport_rid()
	return RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, what) + RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, what)


func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
