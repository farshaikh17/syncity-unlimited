extends SceneTree
## Captures fixed 1920x1080 showcase screenshots using the real Forward+ renderer.
## Run: godot --path . --script res://tools/capture.gd -- <task-id> [width] [comma-separated shot names, or all] [low|medium|high|ultra] [block theme, e.g. european] [before|shape|after]

## The sky reflection is re-baked over about ten frames after the time of day jumps.
const FRAMES_PER_SHOT: int = 14

var _task_id: String = "baseline"
var _width: int = 1920
var _only: PackedStringArray = PackedStringArray()
var _preset: GameSettings.QualityPreset = GameSettings.QualityPreset.HIGH
var _block_theme: String = ""
var _showcase_art: bool = false
var _showcase_maps: bool = false
var _out_png_dir: String = ""
var _out_jpg_dir: String = ""
var _vp: SubViewport
var _main: Node3D
var _world: SimWorld
var _cam_rig: CameraRig
var _day_night: DayNightController
var _toolbar: BottomToolbar
var _info_overlay: InfoViewOverlay
var _hud_visibility: Dictionary = {}


func _init() -> void:
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	if not user_args.is_empty():
		_task_id = user_args[0]
	if user_args.size() > 1:
		_width = clampi(int(user_args[1]), 320, 3840)
	if user_args.size() > 2:
		_only = PackedStringArray() if user_args[2] == "all" else user_args[2].split(",", false)
	if user_args.size() > 3:
		_preset = maxi(0, ["low", "medium", "high", "ultra"].find(user_args[3])) as GameSettings.QualityPreset
	if user_args.size() > 4:
		_block_theme = user_args[4]
	_showcase_art = user_args.size() > 5 and user_args[5] in ["shape", "after"]
	_showcase_maps = user_args.size() > 5 and user_args[5] == "after" and _preset != GameSettings.QualityPreset.LOW
	_out_png_dir = ProjectSettings.globalize_path("res://captures/%s" % _task_id)
	_out_jpg_dir = ProjectSettings.globalize_path("res://docs/captures/%s" % _task_id)
	DirAccess.make_dir_recursive_absolute(_out_png_dir)
	DirAccess.make_dir_recursive_absolute(_out_jpg_dir)
	call_deferred("_run_captures")


## "blender:buff" as the sixth argument shows that Blender-made building.
func user_args_style() -> String:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	return args[5].trim_prefix("blender:") if args.size() > 5 and args[5].begins_with("blender:") else ""


func _run_captures() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(_width, _width * 9 / 16)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)

	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_main = scene.instantiate() as Node3D
	_vp.add_child(_main)
	await _wait_frames(3)

	_world = ShowcaseBuilder.build_showcase_world() if _block_theme.is_empty() else ShowcaseBlock.build(_block_theme)
	var gs: GameSettings = GameSettings.new()
	gs.apply_preset(_preset)
	gs.auto_performance = false
	_main.set("settings", gs)
	_main.call("bind_world", _world)
	if _showcase_art and _block_theme.is_empty():
		printerr("[CAPTURE] Showcase art needs a block theme")
		quit(1)
		return

	if _showcase_art and ShowcaseBuilding.apply(_main.get_node("BuildingView") as BuildingView, _world.terrain.tile_size, _showcase_maps) < 3:
		printerr("[CAPTURE] Could not find all apartment specimen batches")
		quit(1)
		return
	if user_args_style() != "" and BlenderBuilding.apply(_main.get_node("BuildingView") as BuildingView, _world.terrain.tile_size, user_args_style()) < 3:
		printerr("[CAPTURE] Could not place the Blender building")
		quit(1)
		return
	(_main.get_node("MainMenu") as MainMenu).close()
	_cam_rig = _main.get_node("CameraRig") as CameraRig
	_day_night = _main.get_node("DayNightController") as DayNightController
	_toolbar = _main.get_node("BottomToolbar") as BottomToolbar
	_info_overlay = _main.get_node("InfoViewOverlay") as InfoViewOverlay
	_day_night.cycle_enabled = false
	_main.set("_sim_speed", 0)
	_cam_rig.edge_pan_enabled = false
	_cam_rig.input_enabled = false
	_cam_rig.idle_spin = 0.0
	await _wait_frames(6)
	for child: Node in _main.get_children():
		if child is CanvasLayer:
			_hud_visibility[child] = (child as CanvasLayer).visible

	var ts: float = _world.terrain.tile_size
	var shots: Array[Dictionary] = [
		{"name": "street", "focus": Vector3(84.0 * ts, 2.5, 58.0 * ts), "dist": 25.0, "yaw": -28.0, "pitch": 18.0, "time": 0.50, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "suburb", "focus": Vector3(82.0 * ts, 2.5, 62.0 * ts), "dist": 120.0, "yaw": -35.0, "pitch": 40.0, "time": 0.36, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "suburb_noon", "focus": Vector3(82.0 * ts, 2.5, 62.0 * ts), "dist": 120.0, "yaw": -35.0, "pitch": 40.0, "time": 0.50, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "downtown", "focus": Vector3(68.0 * ts, 4.0, 62.0 * ts), "dist": 250.0, "yaw": 38.0, "pitch": 34.0, "time": 0.65, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "midrise_close", "focus": Vector3(68.0 * ts, 10.0, 62.0 * ts), "dist": 66.0, "yaw": 38.0, "pitch": 20.0, "time": 0.50, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "midrise_back", "focus": Vector3(68.0 * ts, 10.0, 62.0 * ts), "dist": 66.0, "yaw": 218.0, "pitch": 20.0, "time": 0.50, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "overview", "focus": Vector3(64.0 * ts, 2.0, 64.0 * ts), "dist": 900.0, "yaw": -30.0, "pitch": 48.0, "time": 0.46, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "waterfront", "focus": Vector3(66.0 * ts, 1.0, 84.0 * ts), "dist": 150.0, "yaw": 155.0, "pitch": 26.0, "time": 0.72, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "industry", "focus": Vector3(38.0 * ts, 2.5, 62.0 * ts), "dist": 180.0, "yaw": -125.0, "pitch": 34.0, "time": 0.56, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "night_street", "focus": Vector3(68.0 * ts, 3.0, 62.0 * ts), "dist": 60.0, "yaw": -22.0, "pitch": 22.0, "time": 0.04, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "night_overview", "focus": Vector3(64.0 * ts, 2.0, 64.0 * ts), "dist": 700.0, "yaw": -32.0, "pitch": 44.0, "time": 0.04, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "ui_build", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "ui_service_tray", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "ui_demand", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "ui_settings_sizes", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "ui_region_menu", "focus": Vector3(64.0 * ts, 2.5, 64.0 * ts), "dist": 300.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "ui_region_routes", "focus": Vector3(64.0 * ts, 2.5, 64.0 * ts), "dist": 300.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "ui_region_bridge_route", "focus": Vector3(64.0 * ts, 2.5, 64.0 * ts), "dist": 300.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "ui_region_road_entries", "focus": Vector3(64.0 * ts, 2.5, 64.0 * ts), "dist": 300.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "ui_mumbai_region", "focus": Vector3(64.0 * ts, 2.5, 64.0 * ts), "dist": 300.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "ui_mumbai_site_choice", "focus": Vector3(64.0 * ts, 2.5, 64.0 * ts), "dist": 300.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "ui_data", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 320.0, "yaw": -30.0, "pitch": 48.0, "time": 0.48, "ui": true, "info": InfoViewOverlay.ViewMode.LAND_VALUE},
		{"name": "traffic", "focus": Vector3(64.5 * ts, 2.5, 67.5 * ts), "dist": 34.0, "yaw": -38.0, "pitch": 30.0, "time": 0.44, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "night_traffic", "focus": Vector3(64.5 * ts, 2.5, 60.5 * ts), "dist": 60.0, "yaw": -38.0, "pitch": 32.0, "time": 0.90, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "civic", "focus": Vector3(67.0 * ts, 3.0, 55.0 * ts), "dist": 46.0, "yaw": -32.0, "pitch": 28.0, "time": 0.42, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "civic_fire", "focus": Vector3(58.0 * ts, 3.0, 69.0 * ts), "dist": 46.0, "yaw": 150.0, "pitch": 28.0, "time": 0.58, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "civic_clinic", "focus": Vector3(66.0 * ts, 3.0, 69.0 * ts), "dist": 46.0, "yaw": -120.0, "pitch": 28.0, "time": 0.58, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "civic_school", "focus": Vector3(74.0 * ts, 3.0, 48.0 * ts), "dist": 46.0, "yaw": -150.0, "pitch": 28.0, "time": 0.58, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "park", "focus": Vector3(60.0 * ts, 2.0, 57.0 * ts), "dist": 60.0, "yaw": -30.0, "pitch": 34.0, "time": 0.44, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "power_plant", "focus": Vector3(29.0 * ts, 12.0, 63.0 * ts), "dist": 95.0, "yaw": -40.0, "pitch": 20.0, "time": 0.42, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "zoning", "focus": Vector3(70.0 * ts, 2.5, 66.0 * ts), "dist": 200.0, "yaw": -30.0, "pitch": 46.0, "time": 0.46, "ui": true, "info": InfoViewOverlay.ViewMode.ZONES},
	]

	if not _block_theme.is_empty():
		shots = ShowcaseBlock.shots(ts)

	# The normal UI screenshot run includes both docks and every build-menu group.
	if _block_theme.is_empty() and (_only.is_empty() or _only.has("ui_service_tray")):
		var insert_index: int = 13 # directly after ui_service_tray, before changing to the region screen
		for category: String in ["homes", "power", "transit", "parks", "rewards", "traffic", "water", "services_right", "bulldoze", "select"]:
			var shot_name: String = "ui_dock_" + category
			shots.insert(insert_index, {"name": shot_name, "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
			insert_index += 1
			if not _only.is_empty():
				_only.append(shot_name)
	var report: Dictionary = {
		"task_id": _task_id,
		"block_theme": _block_theme,
		"showcase_art": _showcase_art,
		"showcase_maps": _showcase_maps,
		"quality": int(_preset),
		"gpu": RenderingServer.get_video_adapter_name(),
		"pop": _world.demand_model.pop_total,
		"jobs": _world.demand_model.jobs_c + _world.demand_model.jobs_i,
		"buildings": _world.buildings.size(),
		"problem_icons": (_main.get_node("ProblemIcons") as ProblemIcons).get_icon_count(),
		"shots": {},
	}

	for shot: Dictionary in shots:
		if not _only.is_empty() and not _only.has(str(shot["name"])):
			continue
		_apply_shot(shot)
		var demand: DemandPanel = _main.get_node("DemandPanel") as DemandPanel
		demand.close()
		(_main.get_node("MainMenu") as MainMenu).close()
		if str(shot["name"]) == "ui_build":
			_toolbar.set_dock_right(false)
			(_main.get_node("AdvisorPanel") as AdvisorPanel).set_build_dock_right(false)
			_toolbar.press_category("roads")
		elif str(shot["name"]).begins_with("ui_dock_"):
			var category: String = str(shot["name"]).trim_prefix("ui_dock_")
			_toolbar.set_dock_right(category == "services_right")
			(_main.get_node("AdvisorPanel") as AdvisorPanel).set_build_dock_right(category == "services_right")
			_toolbar.press_category("services" if category == "services_right" else category)
		elif str(shot["name"]) == "ui_service_tray":
			_toolbar.open_category("services")
			for card: Button in _toolbar._cards:
				if str(card.get_meta("label")) == "Fire Station":
					card.mouse_entered.emit()
					break
		elif str(shot["name"]) == "ui_demand":
			(_main.get_node("TopBar") as TopBar)._demand_button.pressed.emit()
		elif str(shot["name"]) == "ui_settings_sizes":
			(_main.get_node("MainMenu") as MainMenu).show_settings()
		if str(shot["name"]) in ["ui_region_menu", "ui_region_routes"]:
			_main.call("_show_region_home", true)
			if str(shot["name"]) == "ui_region_routes":
				var screen: RegionScreen = (_main.get("world_host") as WorldHost).region_screen
				screen._route_toggle.button_pressed = true
				for p: Dictionary in screen._region.plots:
					if str(p["status"]) == "player" and screen._plans.has(int(p["id"])):
						screen._selected = int(p["id"])
						screen._update_buttons()
						screen._canvas.queue_redraw()
						break
		elif str(shot["name"]) == "ui_region_bridge_route":
			# A disposable real simulation, not a drawn mock-up or owner save.
			var region: RegionMap = RegionMap.new()
			region.generate(97)
			var id: int = 0
			for p: Dictionary in region.plots:
				if region.plot_dims(int(p["id"])) == Vector2i(256, 256):
					id = int(p["id"])
					break
			var dims: Vector2i = region.plot_dims(id)
			var city: SimWorld = SimWorld.new(5, dims.x, dims.y)
			city.city_name = "Highway crossing test"
			city.wide.region_seed = region.seed_value
			city.wide.plot_id = id
			city.milestones.unlock_all()
			city.terrain.heights.fill(2.0)
			city.funds = 10000000
			var middle: Vector2i = dims / 2
			var highway: bool = city.command_bus.place_shaped_road(Vector2i(middle.x, 8), Vector2i(middle.x, dims.y - 9), "highway", "straight", false, "bridge")
			var street: bool = city.command_bus.place_road(Vector2i(8, middle.y), Vector2i(dims.x - 9, middle.y), "street")
			if not highway or not street or city.road_graph.span_flanks(middle).is_empty():
				printerr("[CAPTURE] Could not build actual highway crossing")
				quit(1)
				return
			region.record_world(city, "")
			var screen: RegionScreen = _show_capture_region(region)
			screen._route_toggle.button_pressed = true
			screen._selected = id
			screen._update_buttons()
			screen._canvas.queue_redraw()
		elif str(shot["name"]) == "ui_region_road_entries":
			# Build actual roads and railway to the border, not a drawn test marker.
			var region: RegionMap = RegionMap.new()
			region.generate(7)
			var source: int = -1
			var target: int = -1
			for p: Dictionary in region.plots:
				var id: int = int(p["id"])
				for nb: Dictionary in region.neighbours_of(id):
					if nb["side"] == "east" and region.plot_origin(id).y == region.plot_origin(int(nb["id"])).y:
						source = id
						target = int(nb["id"])
						break
				if source >= 0:
					break
			if source < 0:
				printerr("[CAPTURE] No adjacent plots for road entry")
				quit(1)
				return
			var dims: Vector2i = region.plot_dims(source)
			var city: SimWorld = SimWorld.new(7, dims.x, dims.y)
			city.city_name = "Neighbour city"
			city.wide.region_seed = region.seed_value
			city.wide.plot_id = source
			city.wide.land_from_region = true
			city.wide.land_rect = region.plots[source]["rect"]
			city.terrain.heights.fill(2.0)
			city.funds = 2000000
			city.milestones.unlock_all()
			if not city.command_bus.place_road(Vector2i(dims.x - 40, 40), Vector2i(dims.x - 1, 40), "road"):
				printerr("[CAPTURE] Could not build road to border")
				quit(1)
				return
			var highway: bool = city.command_bus.place_road(Vector2i(dims.x - 40, 60), Vector2i(dims.x - 1, 60), "highway")
			var rail: bool = city.command_bus.build_transit_line("train", [Vector2i(dims.x - 40, 80), Vector2i(dims.x - 1, 80)], 1)
			if not highway or not rail:
				printerr("[CAPTURE] Could not build highway and railway to border")
				quit(1)
				return
			region.record_world(city, "")
			region.plots[target]["status"] = "free"
			var screen: RegionScreen = _show_capture_region(region)
			screen._selected = target
			screen._update_buttons()
			screen._canvas.queue_redraw()
			if screen._entry_tiles.is_empty() or screen._highway_entries.is_empty() or screen._rail_entries.is_empty():
				printerr("[CAPTURE] Missing recorded route end marker")
				quit(1)
				return
		elif str(shot["name"]) in ["ui_mumbai_region", "ui_mumbai_site_choice"]:
			var region: RegionMap = RegionMap.new()
			region.generate(RegionLand.MUMBAI_SEED)
			var screen: RegionScreen = _show_capture_region(region)
			if str(shot["name"]) == "ui_mumbai_site_choice":
				for id: int in screen._site_profiles:
					if screen._site_profiles[id]["dry"] == 0.0:
						screen._selected = id
						screen._update_buttons()
						screen._canvas.queue_redraw()
						break
		elif (_main.get_node("MainMenu") as MainMenu).is_start_screen():
			(_main.get_node("MainMenu") as MainMenu).close()
		await _wait_frames(FRAMES_PER_SHOT)
		await RenderingServer.frame_post_draw
		var img: Image = _vp.get_texture().get_image()
		var shot_name: String = str(shot["name"])
		var png_path: String = _out_png_dir.path_join(shot_name + ".png")
		if img == null or img.is_empty() or img.save_png(png_path) != OK:
			printerr("[CAPTURE] Could not save %s" % png_path)
			quit(1)
			return
		if shot_name != "suburb_noon" and _width >= 1920:
			img.save_jpg(_out_jpg_dir.path_join(shot_name + ".jpg"), 0.88)
		if shot_name in ["ui_build", "ui_service_tray"] or shot_name.begins_with("ui_dock_"):
			_toolbar.open_category("select")
			_toolbar.set_dock_right(false)
			(_main.get_node("AdvisorPanel") as AdvisorPanel).set_build_dock_right(false)
		var stats: Dictionary = _measure_exposure(img)
		stats["draw_calls"] = RenderingServer.viewport_get_render_info(_vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		stats["triangles"] = RenderingServer.viewport_get_render_info(_vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		# Renderer-wide allocation includes all scene and render-target textures.
		stats["renderer_texture_memory_bytes"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
		(report["shots"] as Dictionary)[shot_name] = stats
		var g_arr: Array = stats["grass_avg_rgb"] as Array
		var extra: String = ""
		if shot_name == "suburb_noon":
			var g_ok: bool = int(g_arr[0]) >= 85 and int(g_arr[0]) <= 125 and int(g_arr[1]) >= 105 and int(g_arr[1]) <= 145 and int(g_arr[2]) >= 50 and int(g_arr[2]) <= 85
			var a_ok: bool = float(stats["asphalt_avg_luma"]) >= 60.0 and float(stats["asphalt_avg_luma"]) <= 100.0
			var w_ok: bool = float(stats["white_pct"]) < 1.0
			var s_ok: bool = float(stats["luma_p5"]) > 15.0
			extra = " | CHECKS grass=%s asphalt=%s white=%s shadow=%s" % [str(g_ok), str(a_ok), str(w_ok), str(s_ok)]
		print("[CAPTURE] %s | white%%=%.2f | p5=%.1f | p99=%.1f | grass_avg=%s | asphalt=%.1f%s" % [
			shot_name,
			float(stats["white_pct"]),
			float(stats["luma_p5"]),
			float(stats["luma_p99"]),
			str(g_arr),
			float(stats["asphalt_avg_luma"]),
			extra,
		])

	if (report["shots"] as Dictionary).is_empty():
		printerr("[CAPTURE] No requested shot names matched")
		quit(1)
		return
	var f: FileAccess = FileAccess.open(_out_png_dir.path_join("metrics.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
	print("[CAPTURE] Complete: %s (pop=%d, jobs=%d, blds=%d, icons=%d, gpu=%s)" % [
		_out_png_dir, int(report["pop"]), int(report["jobs"]), int(report["buildings"]), int(report["problem_icons"]), str(report["gpu"])
	])
	quit(0)



## The capture's menu and map must refer to the same fixture region. Restore the
## running game's provider afterwards, since later shots may use its real region.
func _show_capture_region(region: RegionMap) -> RegionScreen:
	var menu: MainMenu = _main.get_node("MainMenu") as MainMenu
	var provider: Callable = menu.region_provider
	menu.region_provider = func() -> RegionMap: return region
	menu.show_start(false)
	menu.region_provider = provider
	var screen: RegionScreen = (_main.get("world_host") as WorldHost).region_screen
	screen.open(region, null, true)
	return screen


func _apply_shot(shot: Dictionary) -> void:
	_cam_rig.position = shot["focus"] as Vector3
	_cam_rig._zoom_distance = float(shot["dist"])
	_cam_rig._yaw_rad = deg_to_rad(float(shot["yaw"]))
	_cam_rig._pitch_rad = deg_to_rad(float(shot["pitch"]))
	_cam_rig._apply_transform()
	_day_night.set_overcast(0.82 if str(shot["name"]) == "industry" else 0.0)
	_day_night.apply_time(float(shot["time"]))
	_day_night._update_shadow_distance()
	# This camera reviews one building. Keep passing traffic and pedestrians
	# out of both matched pictures; wider context views retain them.
	var show_street_activity: bool = str(shot["name"]) != "block_apartment_front"
	(_main.get_node("CarSampler") as Node3D).visible = show_street_activity
	var people: Node3D = _main.get_node_or_null("PedestrianView") as Node3D
	if people != null:
		people.visible = show_street_activity
	var show_ui: bool = bool(shot["ui"])
	for child: CanvasLayer in _hud_visibility:
		child.visible = show_ui and bool(_hud_visibility[child])
	(_main.get_node("ProblemIcons") as Node3D).visible = show_ui
	_info_overlay.set_mode(int(shot["info"]) as InfoViewOverlay.ViewMode)


func _measure_exposure(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var step: int = 4
	var hist: PackedInt32Array = PackedInt32Array()
	hist.resize(256)
	hist.fill(0)
	var total: int = 0
	var white_count: int = 0
	var grass_sum: Vector3 = Vector3.ZERO
	var grass_n: int = 0
	var asphalt_sum: float = 0.0
	var asphalt_n: int = 0
	for y: int in range(0, h, step):
		for x: int in range(0, w, step):
			var c: Color = img.get_pixel(x, y)
			var r: int = clampi(roundi(c.r * 255.0), 0, 255)
			var g: int = clampi(roundi(c.g * 255.0), 0, 255)
			var b: int = clampi(roundi(c.b * 255.0), 0, 255)
			var luma: int = clampi(roundi(0.2126 * float(r) + 0.7152 * float(g) + 0.0722 * float(b)), 0, 255)
			hist[luma] += 1
			total += 1
			if r >= 253 and g >= 253 and b >= 253:
				white_count += 1
			if g > r + 8 and g > b + 12 and g > 50 and g < 220 and y > h / 4:
				grass_sum += Vector3(float(r), float(g), float(b))
				grass_n += 1
			var spread: int = maxi(r, maxi(g, b)) - mini(r, mini(g, b))
			if spread <= 18 and luma >= 35 and luma <= 130 and y > h / 3:
				asphalt_sum += float(luma)
				asphalt_n += 1
	var p5: int = _hist_percentile(hist, total, 0.05)
	var p99: int = _hist_percentile(hist, total, 0.99)
	var grass_rgb: Array[int] = [0, 0, 0]
	if grass_n > 0:
		grass_rgb = [roundi(grass_sum.x / float(grass_n)), roundi(grass_sum.y / float(grass_n)), roundi(grass_sum.z / float(grass_n))]
	return {
		"white_pct": (float(white_count) * 100.0) / float(maxi(1, total)),
		"luma_p5": p5,
		"luma_p99": p99,
		"grass_avg_rgb": grass_rgb,
		"asphalt_avg_luma": (asphalt_sum / float(asphalt_n)) if asphalt_n > 0 else 0.0,
	}


func _hist_percentile(hist: PackedInt32Array, total: int, pct: float) -> int:
	var target: int = roundi(float(total) * pct)
	var acc: int = 0
	for i: int in range(256):
		acc += hist[i]
		if acc >= target:
			return i
	return 255


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame
