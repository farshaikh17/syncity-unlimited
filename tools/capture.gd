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
var _ui_mode: String = ""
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
var _turbine_tile := Vector2i(-1, -1)


var _save_capture_path: String = ""
var _quote_capture_funds: int = 0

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
	if user_args.size() > 5 and user_args[5] in ["dark", "light"]:
		_ui_mode = user_args[5]
	else:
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
	_vp.gui_embed_subwindows = true
	root.add_child(_vp)

	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_main = scene.instantiate() as Node3D
	_vp.add_child(_main)
	await _wait_frames(3)

	var starter: bool = _only.has("starter_overview") or _only.has("starter_highway")
	if starter:
		var host: WorldHost = _main.get("world_host") as WorldHost
		_world = host.new_world_on_plot(0, "Historic routes review")
		if _world == null:
			printerr("[CAPTURE] Cannot open starter plot")
			quit(1)
			return
	else:
		_world = ShowcaseBuilder.build_showcase_world() if _block_theme.is_empty() else ShowcaseBlock.build(_block_theme)
	var gs: GameSettings = GameSettings.new()
	gs.apply_preset(_preset)
	gs.auto_performance = false
	_main.set("settings", gs)
	_main.call("bind_world", _world)
	if not _ui_mode.is_empty():
		UiTheme.set_dark_mode(_ui_mode == "dark")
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
		{"name": "premium_playing", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "premium_main_menu", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "premium_popup", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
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

	if starter:
		var anchor: Vector2i = CityStart.highway_anchor_tile(_world)
		var road_focus: Vector3 = Vector3((float(anchor.x) + 0.5) * ts, _world.terrain.get_tile_height(anchor.x, anchor.y), (float(anchor.y) + 0.5) * ts)
		shots = [
			{"name": "starter_overview", "focus": Vector3(_world.width * ts * 0.5, 0.0, _world.height * ts * 0.5), "dist": float(maxi(_world.width, _world.height)) * ts * 0.85, "yaw": -30.0, "pitch": 65.0, "time": 0.50, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
			{"name": "starter_highway", "focus": road_focus, "dist": 110.0, "yaw": -30.0, "pitch": 52.0, "time": 0.50, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		]
	elif not _block_theme.is_empty():
		shots = ShowcaseBlock.shots(ts)
	else:
		shots.append({"name": "ui_upgrade_preview", "focus": Vector3(66.0 * ts, 3.0, 55.0 * ts), "dist": 76.0, "yaw": -32.0, "pitch": 38.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_upgrade_built", "focus": Vector3(66.0 * ts, 3.0, 55.0 * ts), "dist": 76.0, "yaw": -32.0, "pitch": 38.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_taxes", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_graphs", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_graphs_happiness", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_graphs_traffic", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_graphs_right", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_taxes_right", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_adviser_new", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_adviser_todo", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_minimap_views", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_disaster_choices", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_policies", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_cheat_warning", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_growth_reason", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_settings_applying", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_settings_sizes", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_settings_window", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_settings_camera", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_new_city", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_save_load", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_controls", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(2560, 1440)]:
			var control_shot: Dictionary = shots.back().duplicate()
			control_shot["name"] = "ui_controls_%dx%d" % [resolution.x, resolution.y]
			control_shot["viewport_size"] = resolution
			shots.append(control_shot)
		for news_shot: String in ["ui_city_news", "ui_city_names", "ui_street_name"]:
			shots.append({"name": news_shot, "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_money_warning", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_bridge_choice", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 76.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_bridge_retrofit", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 76.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_transport_stop", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 76.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_transport_menu", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 76.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_transport_report", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 76.0, "yaw": -30.0, "pitch": 40.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_transport_fares", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 170.0, "yaw": -30.0, "pitch": 52.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_transport_edit", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 170.0, "yaw": -30.0, "pitch": 52.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_demand", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 170.0, "yaw": -30.0, "pitch": 52.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_game_menu", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 170.0, "yaw": -30.0, "pitch": 52.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_photo_mode", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 170.0, "yaw": -30.0, "pitch": 52.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_turning_lanes", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 76.0, "yaw": -30.0, "pitch": 52.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_guide", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 170.0, "yaw": -30.0, "pitch": 52.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		shots.append({"name": "ui_guide_replay", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 170.0, "yaw": -30.0, "pitch": 52.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		for category: String in ["roads", "homes", "shops", "industry", "dezone", "power", "water", "sewage", "services", "transit", "parks", "traffic", "bulldoze", "rewards", "services_right", "services_garbage"]:
			shots.append({"name": "ui_dock_" + category, "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 170.0, "yaw": -30.0, "pitch": 52.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})
		for name: String in ["ui_bulldoze_confirm", "ui_home_plot", "ui_turbine_building", "ui_turbine_finished", "ui_bus_too_close", "ui_flyover_blocked", "ui_flyover_allowed", "ui_mines_menu", "ui_farm_types", "ui_parks_release", "ui_road_model_cards", "ui_utility_model_cards", "ui_resources_page", "ui_trade_page", "ui_deposit_coal", "ui_deposit_oil", "ui_music_now_playing", "ui_music_muted", "ui_sample_cities", "ui_zone_quote", "ui_road_quote", "ui_warnings"]:
			shots.append({"name": name, "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 170.0, "yaw": -30.0, "pitch": 52.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})


	# Show the actual shipped cities, rather than using the showcase town as
	# evidence of their size. Bind each only after all the normal UI shots.
	if _block_theme.is_empty():
		for tier: String in SaveFiles.SAMPLE_CITIES:
			shots.append({"name": "sample_city_" + tier.to_lower(), "sample": SaveFiles.SAMPLE_CITIES[tier], "focus": Vector3.ZERO, "dist": 200.0, "yaw": -30.0, "pitch": 52.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})


	if _block_theme.is_empty():
		shots.append({"name": "ui_loading_progress", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 170.0, "yaw": -30.0, "pitch": 52.0, "time": 0.50, "ui": true, "info": InfoViewOverlay.ViewMode.NONE})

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
		if not _only.is_empty() and not _only.has(str(shot["name"])) and not (_only.has("ui_build") and (str(shot["name"]).begins_with("ui_controls") or str(shot["name"]).begins_with("ui_dock_") or str(shot["name"]).begins_with("ui_upgrade_") or str(shot["name"]).begins_with("sample_city_") or str(shot["name"]) in ["ui_bulldoze_confirm", "ui_game_menu", "ui_photo_mode", "ui_loading_progress", "ui_turning_lanes", "ui_guide", "ui_guide_replay", "ui_demand", "ui_taxes", "ui_graphs", "ui_graphs_right", "ui_graphs_happiness", "ui_graphs_traffic", "ui_taxes_right", "ui_adviser_new", "ui_adviser_todo", "ui_minimap_views", "ui_disaster_choices", "ui_policies", "ui_cheat_warning", "ui_growth_reason", "ui_settings_applying", "ui_settings_sizes", "ui_settings_window", "ui_settings_camera", "ui_new_city", "ui_save_load", "ui_controls", "ui_city_news", "ui_city_names", "ui_street_name", "ui_money_warning", "ui_bridge_choice", "ui_bridge_retrofit", "ui_transport_stop", "ui_transport_menu", "ui_transport_report", "ui_transport_fares", "ui_transport_edit", "ui_home_plot", "ui_turbine_building", "ui_turbine_finished", "ui_bus_too_close", "ui_flyover_blocked", "ui_flyover_allowed", "ui_mines_menu", "ui_farm_types", "ui_parks_release", "ui_road_model_cards", "ui_utility_model_cards", "ui_resources_page", "ui_trade_page", "ui_deposit_coal", "ui_deposit_oil", "ui_music_now_playing", "ui_music_muted", "ui_sample_cities", "ui_zone_quote", "ui_road_quote", "ui_warnings"])):
			continue
		if shot.has("sample") and not _load_sample_for_capture(shot):
			printerr("[CAPTURE] Could not open sample " + str(shot["sample"]))
			quit(1)
			return
		var wanted_size: Vector2i = shot.get("viewport_size", Vector2i(_width, _width * 9 / 16))
		if _vp.size != wanted_size:
			_vp.size = wanted_size
			await _wait_frames(3)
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
		elif str(shot["name"]) in ["ui_service_tray", "premium_popup"]:
			_toolbar.open_category("services")
			for card: Button in _toolbar._cards:
				if str(card.get_meta("label")) == "Fire Station":
					card.mouse_entered.emit()
					break
		elif str(shot["name"]) == "premium_main_menu":
			(_main.get_node("MainMenu") as MainMenu).show_start(true)
		elif str(shot["name"]) == "ui_demand":
			(_main.get_node("TopBar") as TopBar)._demand_button.pressed.emit()
		elif str(shot["name"]) == "ui_settings_sizes":
			(_main.get_node("MainMenu") as MainMenu).show_settings()
		if str(shot["name"]) in ["ui_region_menu", "ui_region_routes"]:
			_main.call("_show_region_home", true)
			if str(shot["name"]) == "ui_region_routes":
				var screen: RegionWorld = (_main.get("world_host") as WorldHost).region_screen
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
			var screen: RegionWorld = _show_capture_region(region)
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
			var screen: RegionWorld = _show_capture_region(region)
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
			var screen: RegionWorld = _show_capture_region(region)
			if str(shot["name"]) == "ui_mumbai_site_choice":
				for id: int in screen._site_profiles:
					if screen._site_profiles[id]["dry"] == 0.0:
						screen._selected = id
						screen._update_buttons()
						screen._canvas.queue_redraw()
						break
		elif (_main.get_node("MainMenu") as MainMenu).is_start_screen():
			(_main.get_node("MainMenu") as MainMenu).close()
		if str(shot["name"]) == "ui_transport_fares":
			var fare_panel: TransitPanel = _main.get_node("TransitPanel") as TransitPanel
			var limit: int = Time.get_ticks_msec() + 30000
			while fare_panel._fare_task != null and Time.get_ticks_msec() < limit:
				await process_frame
		if str(shot["name"]) == "ui_loading_progress":
			_capture_loading_fixture()
			var deadline: int = Time.get_ticks_msec() + 120000
			while Time.get_ticks_msec() < deadline:
				var overlay: LoadingOverlay = _main.get("_loading_overlay") as LoadingOverlay
				if overlay != null and overlay.is_loading() and overlay._progress.value >= 5.0:
					break
				await process_frame
			if Time.get_ticks_msec() >= deadline:
				printerr("[CAPTURE] Loading progress stage did not arrive")
				quit(1)
				return
		else:
			await _wait_frames(2 if str(shot["name"]) == "ui_settings_applying" else FRAMES_PER_SHOT)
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
		if shot_name in ["ui_zone_quote", "ui_road_quote"]:
			_world.funds = _quote_capture_funds
			(_main.get("tool_controller") as ToolController).put_tool_away()
			(_main.get_node("ToolHint") as ToolHint).set_process(true)
			_toolbar.open_category("select")
		if shot_name == "ui_bulldoze_confirm":
			(_main.get_node("ConsequenceCard") as ConsequenceCard).get_cancel_button().pressed.emit()
			_toolbar.open_category("select")
		if shot_name == "ui_photo_mode":
			_main.set_ui_hidden(false)
		if shot_name in ["premium_main_menu", "ui_game_menu", "ui_save_load", "ui_settings_window", "ui_settings_camera"] or shot_name.begins_with("ui_controls"):
			(_main.get_node("MainMenu") as MainMenu).close()
		if shot_name in ["ui_taxes_right", "ui_graphs_right"]:
			(_main.get("windows") as WindowKeeper).close_open()
			_toolbar._dock_button_side.pressed.emit()
		if shot_name in ["ui_city_news", "ui_city_names", "ui_street_name", "ui_warnings"]:
			(_main.get("windows") as WindowKeeper).close_open()
		if shot_name == "ui_save_load" and not _save_capture_path.is_empty():
			DirAccess.remove_absolute(_save_capture_path)
			_save_capture_path = ""
		if shot_name == "ui_turning_lanes":
			(_main.get_node("LanePanel") as LanePanel).close()
			_toolbar.open_category("select")
		if shot_name in ["ui_guide", "ui_guide_replay"]:
			(_main.get_node("GuidePanel") as GuidePanel).setup(_world, false)
		if shot_name in ["ui_build", "ui_guide", "ui_guide_replay", "ui_farm_types"] or shot_name.begins_with("ui_dock_"):
			_toolbar.open_category("select")
			_toolbar.set_dock_right(false)
			(_main.get_node("AdvisorPanel") as AdvisorPanel).set_build_dock_right(false)
		var stats: Dictionary = _measure_exposure(img)
		if shot.has("sample"):
			stats["city_name"] = _world.city_name
			stats["population"] = _world.demand_model.pop_total
			stats["funds"] = _world.funds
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

	var finish_deadline: int = Time.get_ticks_msec() + 120000
	while bool(_main.get("_loading_in_progress")) and Time.get_ticks_msec() < finish_deadline:
		await process_frame
	if bool(_main.get("_loading_in_progress")):
		printerr("[CAPTURE] Loading fixture did not finish")
		quit(1)
		return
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




## Exercise a real staged bind in the capture's private world; do not write a player save.
func _capture_loading_fixture() -> void:
	await _main.call("_show_wait", "Preparing the land...")
	await _main.call("_loading_step", 1, "Creating the city...")
	var fixture := SimWorld.new(42, 64, 64)
	await _main.call("bind_world", fixture)
	_main.call("_finish_loading")


## The capture's menu and map must refer to the same fixture region. Restore the
## running game's provider afterwards, since later shots may use its real region.
func _show_capture_region(region: RegionMap) -> RegionWorld:
	var menu: MainMenu = _main.get_node("MainMenu") as MainMenu
	var provider: Callable = menu.region_provider
	menu.region_provider = func() -> RegionMap: return region
	menu.show_start(false)
	menu.region_provider = provider
	var screen: RegionWorld = (_main.get("world_host") as WorldHost).region_screen
	screen.open(region, null, true)
	return screen



## Use the normal city binding, center on the actual built street extent, and
## render it with the normal game HUD. No population or terrain modification.
func _load_sample_for_capture(shot: Dictionary) -> bool:
	var saved: SimWorld = SaveLoad.load_from_file(str(shot["sample"]))
	if saved == null or saved.road_graph.road_tiles.is_empty():
		return false
	var lo: Vector2i = Vector2i(saved.width, saved.height)
	var hi: Vector2i = Vector2i.ZERO
	for tile: Vector2i in saved.road_graph.road_tiles:
		lo = lo.min(tile)
		hi = hi.max(tile)
	_world = saved
	_main.call("bind_world", _world)
	_main.set("_sim_speed", 0)
	_day_night.cycle_enabled = false
	_cam_rig.edge_pan_enabled = false
	_cam_rig.input_enabled = false
	_cam_rig.idle_spin = 0.0
	_toolbar.open_category("select")
	var centre: Vector2 = Vector2(lo + hi) * 0.5
	var whole: Vector2i = hi - lo + Vector2i.ONE
	var ts: float = saved.terrain.tile_size
	shot["focus"] = Vector3(centre.x * ts, 3.0, centre.y * ts)
	shot["dist"] = maxf(150.0, maxf(float(whole.x), float(whole.y)) * ts * 1.2)
	return true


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
	if str(shot["name"]) == "ui_game_menu":
		(_main.get("windows") as WindowKeeper).close_open()
		_toolbar.open_category("select")
		(_main.get_node("MainMenu") as MainMenu)._open("home")
	elif str(shot["name"]) == "ui_photo_mode":
		(_main.get("windows") as WindowKeeper).close_open()
		(_main.get_node("MainMenu") as MainMenu).close()
		_main.set_ui_hidden(true)
	elif str(shot["name"]) == "ui_turning_lanes":
		(_main.get("windows") as WindowKeeper).close_open()
		(_main.get_node("MainMenu") as MainMenu).close()
		_toolbar.set_dock_right(false)
		_toolbar.open_tool("traffic", "Turning lanes")
		var lane_panel: LanePanel = _main.get_node("LanePanel") as LanePanel
		lane_panel.set_build_dock_right(false)
		var best: Vector2i = Vector2i(-1, -1)
		var nearest: float = INF
		for tile: Vector2i in _world.road_graph.nodes:
			if LaneControl.can_control(_world.road_graph, tile) and tile.distance_squared_to(Vector2i(66, 64)) < nearest:
				best = tile
				nearest = tile.distance_squared_to(Vector2i(66, 64))
		if best.x >= 0:
			_cam_rig.position = _world.terrain.tile_to_world(best.x, best.y)
			_cam_rig._apply_transform()
			lane_panel.show_junction(best)
	elif str(shot["name"]) in ["ui_guide", "ui_guide_replay"]:
		(_main.get("windows") as WindowKeeper).close_open()
		(_main.get_node("MainMenu") as MainMenu).close()
		_toolbar.set_dock_right(false)
		_toolbar.open_category("roads")
		var guide: GuidePanel = _main.get_node("GuidePanel") as GuidePanel
		guide.set_build_dock_right(false)
		guide.set_obscured(false)
		if str(shot["name"]) == "ui_guide_replay":
			guide.replay()
		else:
			guide.resume()
	elif str(shot["name"]) == "ui_demand":
		(_main.get("windows") as WindowKeeper).close_open()
		(_main.get_node("MainMenu") as MainMenu).close()
		_toolbar.open_category("select")
		(_main.get_node("TopBar") as TopBar)._demand_button.pressed.emit()
	elif str(shot["name"]) == "ui_bulldoze_confirm":
		(_main.get("windows") as WindowKeeper).close_open()
		_toolbar.open_category("bulldoze")
		var tool: ToolController = _main.get("tool_controller") as ToolController
		tool.tool_state.set_mode(ToolState.Mode.BULLDOZE)
		tool.tool_state.begin_drag(Vector2i(64, 63))
		tool.tool_state.update_hover(Vector2i(67, 66))
		tool._commit_drag()
	elif str(shot["name"]).begins_with("ui_dock_"):
		var category: String = str(shot["name"]).trim_prefix("ui_dock_")
		(_main.get("windows") as WindowKeeper).close_open()
		(_main.get_node("MainMenu") as MainMenu).close()
		var advisers: AdvisorPanel = _main.get_node("AdvisorPanel") as AdvisorPanel
		advisers.close()
		advisers.set_build_dock_right(category == "services_right")
		_toolbar.set_dock_right(category == "services_right")
		_toolbar.open_category("services" if category in ["services_right", "services_garbage"] else category)
		if category == "services_garbage":
			_toolbar._open_service_tab("Garbage")
	elif str(shot["name"]) == "ui_build":
		_toolbar.set_dock_right(false)
		_toolbar.open_category("roads")
	elif str(shot["name"]).begins_with("ui_upgrade_"):
		_capture_upgrade(str(shot["name"]) == "ui_upgrade_built")
	elif str(shot["name"]) in ["ui_taxes", "ui_graphs", "ui_taxes_right", "ui_graphs_right", "ui_graphs_happiness", "ui_graphs_traffic"]:
		var right: bool = str(shot["name"]).ends_with("_right")
		if _toolbar._dock_right != right:
			_toolbar._dock_button_side.pressed.emit()
		_capture_finances(str(shot["name"]).trim_suffix("_right"))
	elif str(shot["name"]).begins_with("ui_adviser_"):
		_capture_advisers(str(shot["name"]))
	elif str(shot["name"]) == "ui_minimap_views":
		(_main.get_node("AdvisorPanel") as AdvisorPanel).close()
		var map: CityMap = _main.get_node("CityMap") as CityMap
		if not map.is_map_open():
			map.toggle_map()
		_info_overlay.set_mode(InfoViewOverlay.ViewMode.POWER)
	elif str(shot["name"]) == "ui_growth_reason":
		_capture_growth_reason()
	elif str(shot["name"]) == "ui_settings_sizes":
		var menu: MainMenu = _main.get_node("MainMenu") as MainMenu
		menu.visible = true
		menu._open("settings")
		menu._select_settings_section("Interface")
	elif str(shot["name"]) in ["ui_settings_window", "ui_settings_camera"]:
		var menu: MainMenu = _main.get_node("MainMenu") as MainMenu
		menu._open("settings")
		menu._select_settings_section("Display" if str(shot["name"]) == "ui_settings_window" else "Controls")
	elif str(shot["name"]) == "ui_settings_applying":
		(_main.get_node("CheatPanel") as CheatPanel).close()
		(_main.get_node("BuildingInfoPanel") as BuildingInfoPanel).close()
		var menu: MainMenu = _main.get_node("MainMenu") as MainMenu
		menu.visible = true
		menu._open("settings")
		menu._select_settings_section("Display")
		var s: GameSettings = _main.get("settings")
		s.apply_preset(GameSettings.QualityPreset.HIGH if s.quality_preset != GameSettings.QualityPreset.HIGH else GameSettings.QualityPreset.MEDIUM)
		_main.call("_apply_settings", s)
	elif str(shot["name"]) == "ui_new_city":
		var menu: MainMenu = _main.get_node("MainMenu") as MainMenu
		menu.visible = true
		menu._open("new")
		var profiles: OptionButton = menu.find_child("StartProfile", true, false) as OptionButton
		profiles.select(1)
		profiles.item_selected.emit(1)
	elif str(shot["name"]).begins_with("ui_controls"):
		var menu: MainMenu = _main.get_node("MainMenu") as MainMenu
		menu._open("settings")
		menu._select_settings_section("Controls")
		menu._open("controls")
	elif str(shot["name"]) == "ui_save_load":
		SaveFiles.ensure_dir()
		_save_capture_path = SaveFiles.path_for(SaveFiles.unique_name(_world.city_name + " showcase capture"))
		SaveLoad.save_to_file(_world, _save_capture_path, "", CityMap.save_thumbnail(_world))
		(_main.get_node("MainMenu") as MainMenu)._open("load")
	elif str(shot["name"]) in ["ui_city_news", "ui_city_names", "ui_street_name"]:
		(_main.get("windows") as WindowKeeper).close_open()
		_toolbar.open_category("select")
		match str(shot["name"]):
			"ui_city_news":
				var ticker: NewsTicker = _main.get_node("NewsTicker") as NewsTicker
				ticker._process(0.0)
				ticker.history_requested.emit()
			"ui_city_names":
				var panel: WorldPanel = (_main.get("world_host") as WorldHost).panel
				var districts: DistrictsSystem = _world.wide.districts
				if districts.districts.is_empty():
					var created_id: int = districts.create("North District")
					districts.paint(Rect2i(60, 60, 8, 8), created_id)
				panel.show_page("Districts")
				var id: int = int(districts.districts.keys()[0])
				var box: VBoxContainer = panel._tab_boxes["Districts"]
				var edit: LineEdit = box.find_child("DistrictName%d" % id, true, false) as LineEdit
				var rename: Button = box.find_child("RenameDistrict%d" % id, true, false) as Button
				if edit != null and rename != null:
					edit.text = "Market District"
					rename.pressed.emit()
			"ui_street_name":
				var nearest: float = INF
				var selected: Vector2i = Vector2i(-1, -1)
				for tile: Vector2i in _world.road_graph.road_tiles:
					var distance: float = tile.distance_squared_to(Vector2i(66, 64))
					if not _world.road_graph.is_junction(tile) and distance < nearest:
						nearest = distance
						selected = tile
				if selected.x >= 0:
					_world.rename_street(selected, "Market Street")
					(_main.get_node("BuildingInfoPanel") as BuildingInfoPanel).inspect_tile(selected)
	elif str(shot["name"]) == "ui_money_warning":
		_capture_money_warning()
	elif str(shot["name"]).begins_with("ui_bridge_"):
		_capture_bridge(str(shot["name"]))
	elif str(shot["name"]).begins_with("ui_transport_"):
		_capture_transport(str(shot["name"]))
	elif str(shot["name"]) == "ui_warnings":
		var notice: Notices = _main.get_node("Notices") as Notices
		for bid: int in _world.buildings:
			if _world.fires.ignite(_world, bid):
				break
		notice._on_month(_world.month_count, 0)
		(_main.get_node("NewsTicker") as NewsTicker).warnings_requested.emit()
	elif str(shot["name"]) in ["ui_zone_quote", "ui_road_quote"]:
		_capture_cost_quote(str(shot["name"]) == "ui_zone_quote")
	elif str(shot["name"]) == "ui_home_plot":
		_capture_home_plot()
	elif str(shot["name"]).begins_with("ui_turbine_"):
		_capture_turbine(str(shot["name"]) == "ui_turbine_finished")
	elif str(shot["name"]) == "ui_bus_too_close":
		_capture_bus_spacing()
	elif str(shot["name"]).begins_with("ui_flyover_"):
		_capture_flyover_hint(str(shot["name"]) == "ui_flyover_allowed")
	elif str(shot["name"]) == "ui_road_model_cards":
		_toolbar.open_category("roads")
	elif str(shot["name"]) == "ui_utility_model_cards":
		_toolbar.open_category("water")
		_toolbar._next_page.pressed.emit()
	elif str(shot["name"]) == "ui_parks_release":
		_toolbar.open_category("parks")
	elif str(shot["name"]) == "ui_resources_page":
		_toolbar.open_category("select")
		(_main.get("world_host") as WorldHost).panel.show_page("Resources")
	elif str(shot["name"]) == "ui_trade_page":
		_toolbar.open_category("select")
		(_main.get("world_host") as WorldHost).panel.show_page("Trade")
	elif str(shot["name"]) == "ui_mines_menu":
		_capture_mines_menu()
	elif str(shot["name"]) == "ui_farm_types":
		_toolbar.open_tool("industry", "Farm Estate")
	elif str(shot["name"]).begins_with("ui_deposit_"):
		_capture_deposit(str(shot["name"]).trim_prefix("ui_deposit_"))
	elif str(shot["name"]) == "ui_sample_cities":
		var menu: MainMenu = _main.get_node("MainMenu") as MainMenu
		menu.visible = true
		menu._open("samples")
	elif str(shot["name"]).begins_with("ui_music_"):
		_capture_music(str(shot["name"]) == "ui_music_muted")
	elif str(shot["name"]) == "ui_cheat_warning":
		(_main.get_node("BudgetPanel") as BudgetPanel).close()
		var cheats: CheatPanel = _main.get_node("CheatPanel") as CheatPanel
		if not cheats.is_open():
			cheats.toggle_visible()
	elif str(shot["name"]) == "ui_policies":
		var world_panel: WorldPanel = (_main.get("world_host") as WorldHost).panel
		world_panel.close()
		(_main.get_node("AdvisorPanel") as AdvisorPanel).close()
		var budget: BudgetPanel = _main.get_node("BudgetPanel") as BudgetPanel
		budget.open_tab(3)
	elif str(shot["name"]) == "ui_disaster_choices":
		var map: CityMap = _main.get_node("CityMap") as CityMap
		if map.is_map_open():
			map.toggle_map()
		var panel: WorldPanel = (_main.get("world_host") as WorldHost).panel
		panel._disaster_kind = "earthquake"
		panel.show_page("Disasters")


## A controlled showcase-only budget scenario: no invented monthly revenue or expense.
func _capture_money_warning() -> void:
	(_main.get_node("MainMenu") as MainMenu).close()
	# Compute a genuinely loss-making month with taxes switched off in the capture city.
	for cat: int in range(1, 4):
		for tier: int in range(1, 4):
			_world.demand_model.set_tax_rate(cat, tier, 0.0)
	for kind: String in _world.demand_model.kind_tax.keys():
		_world.demand_model.set_kind_tax(kind, 0.0)
	_world.budget.step_month(_world)
	# Give the showcase five months of its real net loss in the bank.
	if _world.budget.last_net < 0:
		_world.funds = absi(_world.budget.last_net) * 5
	else:
		# An empty treasury is a real zero-month warning even if the next month is profitable.
		_world.funds = 0
	var budget: BudgetPanel = _main.get_node("BudgetPanel") as BudgetPanel
	budget.open_tab(0)
	budget.refresh()
	var notices: Notices = _main.get("notices") as Notices
	notices._show_cash_if_due()


## Inspect a real occupied or empty lot through the same signal used by the mouse.
func _capture_growth_reason() -> void:
	(_main.get_node("CheatPanel") as CheatPanel).close()
	var tile: Vector2i = Vector2i(-1, -1)
	for b: Dictionary in _world.buildings.values():
		var origin: Vector2i = b["origin"]
		var q: Dictionary = GrowthDiagnosis.at(_world, origin)
		if tile.x < 0:
			tile = origin
		if str(q.get("code", "")) in ["power", "water", "jobs", "deliveries", "desirability"]:
			tile = origin
			break
	if tile.x < 0:
		push_warning("No developed lot for growth reason capture")
		return
	var panel: BuildingInfoPanel = _main.get_node("BuildingInfoPanel") as BuildingInfoPanel
	panel.visible = true
	(_main.get("tool_controller") as ToolController).tile_clicked.emit(tile)
	_cam_rig.position = _world.terrain.tile_to_world(tile.x, tile.y)
	_cam_rig._apply_transform()


## Exercise the real upgrade row's hover and purchase signals for the review pictures.
func _capture_upgrade(buy: bool) -> void:
	var tile: Vector2i = Vector2i(65, 54)
	var panel: BuildingInfoPanel = _main.get_node("BuildingInfoPanel") as BuildingInfoPanel
	panel.visible = true
	panel.inspect_tile(tile)
	for node: Node in panel.get_window_control().find_children("*", "OptionButton", true, false):
		var side: OptionButton = node as OptionButton
		if not side.disabled and side.item_count > 1:
			side.select(1)
			side.item_selected.emit(1)
			break
	for node: Node in panel.get_window_control().find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.text.begins_with("Buy") and not button.disabled:
			if buy:
				button.pressed.emit()
			else:
				button.mouse_entered.emit()
			return
	push_warning("No available police upgrade for the capture")


## Review the real finance controls and the graph with actual simulated monthly history.
func _capture_finances(shot_name: String) -> void:
	(_main.get_node("BuildingInfoPanel") as BuildingInfoPanel).close()
	var budget: BudgetPanel = _main.get_node("BudgetPanel") as BudgetPanel
	var graph: GraphPanel = _main.get_node("GraphPanel") as GraphPanel
	budget.close()
	graph.close()
	if _world.history.size() < 3:
		_world.tick(_world.ticks_per_month * 3)
	if shot_name == "ui_taxes":
		budget.visible = true
		budget.open_tab(0)
		budget._tax_group.item_selected.emit(3)
	else:
		graph.visible = true
		graph.toggle_visible()
		graph.select_stat("happiness" if shot_name == "ui_graphs_happiness" else ("traffic" if shot_name == "ui_graphs_traffic" else "funds"))


func _capture_advisers(shot_name: String) -> void:
	(_main.get_node("BudgetPanel") as BudgetPanel).close()
	(_main.get_node("GraphPanel") as GraphPanel).close()
	(_main.get_node("BuildingInfoPanel") as BuildingInfoPanel).close()
	var panel: AdvisorPanel = _main.get_node("AdvisorPanel") as AdvisorPanel
	panel.visible = true
	panel.refresh()
	if shot_name == "ui_adviser_new":
		panel._open_new()
	else:
		# Close the new list, then reopen using the actual to-do control.
		if panel._open_id != AdvisorPanel.NEXT:
			panel._open_new()
		panel.close()
		panel.toggle_next()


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

var _review_bridge: Vector2i = Vector2i(-1, -1)


func _capture_bridge(shot: String) -> void:
	(_main.get_node("MainMenu") as MainMenu).close()
	(_main.get_node("BudgetPanel") as BudgetPanel).close()
	var panel: BuildingInfoPanel = _main.get_node("BuildingInfoPanel") as BuildingInfoPanel
	panel._hide()
	if _review_bridge.x < 0:
		_world.funds = 5000000 # showcase-only construction fixture
		_world.milestones.unlock_all()
		for y: int in range(10, _world.height - 10, 5):
			if _review_bridge.x >= 0:
				break
			for x: int in range(10, _world.width - 20, 7):
				var a: Vector2i = Vector2i(x, y)
				var b: Vector2i = a + Vector2i(8, 0)
				var line: Array[Vector2i] = TilePicking.axis_line_to_tiles(a, b, Rect2i(0, 0, _world.width, _world.height))
				if _world.command_bus.place_shaped_road(a,b,"road","straight",false,"bridge",Vector2i(-1,-1),false,"truss"):
					_review_bridge = a + Vector2i(4,0)
					break
	if _review_bridge.x < 0:
		push_warning("No bridge capture fixture: " + _world.last_action_error)
		return
	_cam_rig.position = _world.terrain.tile_to_world(_review_bridge.x, _review_bridge.y)
	_cam_rig._apply_transform()
	if shot == "ui_bridge_choice":
		var ctl: ToolController = _main.get("tool_controller")
		ctl.tool_state.bridge_style = "truss"
		_toolbar.open_category("roads")
	else:
		_toolbar.open_category("select")
		panel.visible = true
		(_main.get("tool_controller") as ToolController).tile_clicked.emit(_review_bridge)


func _capture_transport(shot: String) -> void:
	var panel: BuildingInfoPanel = _main.get_node("BuildingInfoPanel") as BuildingInfoPanel
	panel._hide()
	var transit_panel: TransitPanel = _main.get_node("TransitPanel") as TransitPanel
	if shot == "ui_transport_edit":
		(_main.get("windows") as WindowKeeper).close_open()
		if not _world.transit.lines.values().any(func(line: Dictionary) -> bool: return str(line["mode"]) == "bus"):
			_world.command_bus.build_transit_line("bus", [Vector2i(42, 60), Vector2i(86, 60)], 3)
		if not transit_panel.is_open():
			transit_panel.toggle_visible()
		for id: int in _world.transit.lines:
			if str(_world.transit.lines[id]["mode"]) == "bus":
				var card: Node = transit_panel._list.get_node_or_null("Line%d" % id)
				if card != null:
					(card.find_child("EditStops", true, false) as Button).pressed.emit()
					var line: Dictionary = _world.transit.lines[id]
					var route: Array = line["path"]
					var stops: Array = line["stops"]
					var editor: Node = transit_panel._list.get_node("Line%d" % id).find_child("StopEditor", true, false)
					if editor != null and stops.size() > 2:
						(editor.find_child("DeleteStop", true, false) as Button).pressed.emit()
					elif editor != null and route.size() > 12:
						(editor.find_child("AddStop", true, false) as Button).pressed.emit()
						transit_panel._accept_pick(route[route.size() >> 1])
					return
		push_warning("No bus line for the edit-stops screenshot")
		return
	if shot == "ui_transport_fares":
		(_main.get("windows") as WindowKeeper).close_open()
		# Use an actual built line on the showcase avenue, and the actual fare
		# control. The forecast comes from real traffic, not injected numbers.
		if not _world.transit.lines.values().any(func(line: Dictionary) -> bool: return str(line["mode"]) == "bus"):
			_world.command_bus.build_transit_line("bus", [Vector2i(42, 60), Vector2i(64, 60), Vector2i(86, 60)], 3)
		_world.traffic.step(_world)
		if not transit_panel.is_open():
			transit_panel.toggle_visible()
		var row: Node = transit_panel._list.get_node_or_null("Tickets_bus")
		if row != null:
			(row.find_child("ModeFare", true, false) as HSlider).value = 0.65
			(row.find_child("EstimateFare", true, false) as Button).pressed.emit()
		return
	if shot == "ui_transport_menu" or shot == "ui_transport_report":
		_toolbar.open_category("transit")
		if shot == "ui_transport_report":
			_toolbar._next_page.pressed.emit()
			for button: Button in _toolbar._cards:
				if str((_toolbar._cards[button] as Dictionary).get("panel", "")) == "lines":
					button.pressed.emit()
					break
		return
	_toolbar.open_category("select")
	if not _world.transit.lines.is_empty():
		var line: Dictionary = _world.transit.lines.values()[0]
		var tile: Vector2i = (line["stops"] as Array)[0]
		_cam_rig.position = _world.terrain.tile_to_world(tile.x, tile.y)
		_cam_rig._apply_transform()
		panel.visible = true
		(_main.get("tool_controller") as ToolController).tile_clicked.emit(tile)
	else:
		# The showcase may have no lines; show the actual first-stop workflow
		# rather than photographing an empty city.
		for tile: Vector2i in _world.road_graph.road_tiles:
			if _world.command_bus.place_bus_stop(tile):
				_cam_rig.position = _world.terrain.tile_to_world(tile.x, tile.y)
				_cam_rig._apply_transform()
				(_main.get("tool_controller") as ToolController).tile_clicked.emit(tile)
				return
		push_warning("No transport stop in showcase: " + _world.last_action_error)


## Capture an unaffordable, otherwise valid drag against the real showcase.
## The mouse state is scripted; no physical interaction is claimed.
func _capture_cost_quote(zone: bool) -> void:
	(_main.get("windows") as WindowKeeper).close_open()
	(_main.get_node("MainMenu") as MainMenu).close()
	(_main.get_node("BuildingInfoPanel") as BuildingInfoPanel)._hide()
	_toolbar.open_category("select")
	var ctl: ToolController = _main.get("tool_controller")
	_quote_capture_funds = _world.funds
	var bounds: Rect2i = Rect2i(0, 0, _world.width, _world.height)
	var first: Vector2i = Vector2i(-1, -1)
	var last: Vector2i = first
	var price: int = 0
	for road: Vector2i in _world.road_graph.road_tiles:
		if first.x >= 0:
			break
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var start: Vector2i = road + step
			if zone:
				var corner: Vector2i = start - Vector2i(9 if step.x < 0 else 0, 9 if step.y < 0 else 0)
				var rect: Rect2i = Rect2i(corner, Vector2i(10, 10))
				if not bounds.encloses(rect) or _world._has_zoning(rect):
					continue
				var lines: Array[Array] = ZoneStreets.plan(_world, rect, Zones.Type.RESIDENTIAL_LOW)
				price = ZoneStreets.cost_of(_world, lines)
				if price <= 0:
					continue
				first = corner
				last = rect.end - Vector2i.ONE
			else:
				var end: Vector2i = start + step * 7
				if not bounds.has_point(start) or not bounds.has_point(end):
					continue
				var tiles: Array[Vector2i] = RoadShapes.tiles_for(RoadShapes.Shape.STRAIGHT, start, end, bounds)
				var result: Dictionary = RoadBuilder.check(_world, tiles, "street", RoadGraph.LEVEL_GROUND)
				price = int(result["cost"])
				if not str(result["problem"]).is_empty() or price <= 0:
					continue
				first = start
				last = end
			break
	if first.x < 0:
		push_warning("No valid cost quote capture fixture")
		return
	_world.funds = price - 1
	if zone:
		ctl.tool_state.set_mode(ToolState.Mode.ZONE)
		ctl.tool_state.zone_type = Zones.Type.RESIDENTIAL_LOW
		_world.options.small_streets = true
		ctl._streets_off = false
		ctl._streets_turned = false
	else:
		ctl.tool_state.set_mode(ToolState.Mode.ROAD)
		ctl.tool_state.road_type = "street"
		ctl.tool_state.road_shape = RoadShapes.Shape.STRAIGHT
		ctl.tool_state.road_level = "ground"
	ctl.tool_state.begin_drag(first)
	ctl.tool_state.update_hover(last)
	ctl._refresh_highlight()
	var centre: Vector2i = (first + last) / 2
	_cam_rig.position = _world.terrain.tile_to_world(centre.x, centre.y)
	_cam_rig._apply_transform()
	var hint: ToolHint = _main.get_node("ToolHint") as ToolHint
	hint.set_process(false)
	hint._panel.visible = hint._has_preview
	hint._panel.position = Vector2(24, 115)


## Actual preview signals and authoritative path search, no fabricated price.
## The scripted screenshot positions the tooltip in view; no manual click
## or mouse motion is claimed.
func _capture_flyover_hint(allowed: bool) -> void:
	(_main.get_node("MainMenu") as MainMenu).close()
	(_main.get_node("CheatPanel") as CheatPanel).close()
	(_main.get_node("BuildingInfoPanel") as BuildingInfoPanel)._hide()
	(_main.get_node("AdvisorPanel") as AdvisorPanel).close()
	var transit_panel: TransitPanel = _main.get_node("TransitPanel") as TransitPanel
	if transit_panel.is_open():
		transit_panel.toggle_visible()
	_toolbar.open_category("select")
	_world.funds = 5000000 # showcase-only test treasury
	var ctl: ToolController = _main.get("tool_controller")
	var rg: RoadGraph = _world.road_graph
	for start: Vector2i in rg.road_tiles:
		if rg.get_level(start) != RoadGraph.LEVEL_GROUND or rg.is_junction(start):
			continue
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var end: Vector2i = start + step * 10
			if not rg.has_road(end):
				continue
			var plan: Dictionary = Flyovers.plan(rg, start, end)
			if not str(plan["problem"]).is_empty() or not plan["add"]:
				continue
			ctl.tool_state.set_mode(ToolState.Mode.FLYOVER)
			ctl.tool_state.begin_drag(start)
			ctl.tool_state.hovered_tile = end if allowed else start + step * 2
			ctl._refresh_highlight()
			_cam_rig.position = _world.terrain.tile_to_world(start.x + step.x * 5, start.y + step.y * 5)
			_cam_rig._apply_transform()
			var hint: ToolHint = _main.get_node("ToolHint") as ToolHint
			hint.set_process(false)
			hint._panel.visible = hint._has_preview
			hint._panel.position = Vector2(24, 115)
			return
	push_warning("No valid flyover capture fixture")


func _capture_deposit(kind: String) -> void:
	var ctl: ToolController = _main.get("tool_controller")
	ctl.tool_state.set_mode(ToolState.Mode.NONE)
	(_main.get_node("ToolHint") as ToolHint).set_process(true)
	_toolbar.open_category("select")
	var panel: CheatPanel = _main.get_node("CheatPanel") as CheatPanel
	if not panel.is_open():
		panel.toggle_visible()
	panel.choose_deposit_brush(kind)
	# Use a real dry, unoccupied showcase tile and paint once through the UI.
	for y: int in range(15, _world.height - 15):
		for x: int in range(15, _world.width - 15):
			var tile: Vector2i = Vector2i(x, y)
			var i: int = y * _world.width + x
			if _world.terrain.is_water_tile(x, y) or _world.road_graph.has_road(tile) or _world.deposits.amount(kind, tile) > 100:
				continue
			if _world.tile_to_building[i] >= 0 or _world.utilities.tile_to_utility[i] >= 0 or _world.services.tile_to_service[i] >= 0:
				continue
			if panel.paint_at(tile):
				_cam_rig.position = _world.terrain.tile_to_world(x, y)
				_cam_rig._apply_transform()
				return
	push_warning("No dry deposit capture fixture")


## Real stop and actual placement hint, with scripted camera/cursor positioning.
func _capture_bus_spacing() -> void:
	(_main.get_node("BuildingInfoPanel") as BuildingInfoPanel)._hide()
	var panel: TransitPanel = _main.get_node("TransitPanel") as TransitPanel
	if panel.is_open():
		panel.toggle_visible()
	_toolbar.open_category("transit")
	var ctl: ToolController = _main.get("tool_controller")
	# Use the actual card's press handler rather than overriding the tool
	# behind an open tray. That folds the tray and selects Bus consistently.
	for btn_v: Variant in _toolbar._cards.keys():
		if str((_toolbar._cards[btn_v] as Dictionary).get("transit", "")) == "bus":
			(btn_v as Button).pressed.emit()
			break
	if ctl.tool_state.transit_mode != "bus" or not _toolbar.is_folded():
		push_warning("Bus card unavailable for capture")
		return
	# The showcase need not have a bus route. Build a real lone stop on its
	# existing road, as a player would, then hover the road tile beside it.
	_world.funds = 5000000 # showcase-only treasury
	_world.milestones.unlock_all()
	for stop: Vector2i in _world.road_graph.road_tiles:
		if not _world.transit.bus_stop_problem(_world, stop).is_empty():
			continue
		for step: Vector2i in RoadGraph.DIRS:
			var tile: Vector2i = stop + step
			if not _world.transit.bus_stop_problem(_world, tile).is_empty():
				continue
			if not _world.command_bus.place_bus_stop(stop):
				continue
			if not _world.transit.bus_stop_problem(_world, tile).begins_with("Too close"):
				continue
			ctl.tool_state.hovered_tile = tile
			ctl._refresh_highlight()
			_cam_rig.position = _world.terrain.tile_to_world(stop.x, stop.y)
			_cam_rig._zoom_distance = 95.0
			_cam_rig._apply_transform()
			var hint: ToolHint = _main.get_node("ToolHint") as ToolHint
			hint.set_process(false)
			hint._panel.visible = hint._has_preview
			hint._panel.position = Vector2(24, 210)
			return
	push_warning("No adjacent bus stop capture fixture")


## Use a real developed home with a reserved part of its plot from the showcase.
func _capture_home_plot() -> void:
	var transit_panel: TransitPanel = _main.get_node("TransitPanel") as TransitPanel
	if transit_panel.is_open():
		transit_panel.toggle_visible()
	_toolbar.open_category("select")
	var panel: BuildingInfoPanel = _main.get_node("BuildingInfoPanel") as BuildingInfoPanel
	for lot_v: Variant in _world.lot_subdivider.lots.values():
		var lot: Dictionary = lot_v as Dictionary
		if int(lot["zone_type"]) != Zones.Type.RESIDENTIAL_LOW or not _world.buildings.has(int(lot["building_id"])):
			continue
		var rect: Rect2i = Rect2i(lot["origin"], lot["size"])
		for y: int in range(rect.position.y, rect.end.y):
			for x: int in range(rect.position.x, rect.end.x):
				var tile: Vector2i = Vector2i(x, y)
				if not _world.get_building_at(x, y).is_empty():
					continue
				panel.inspect_tile(tile)
				_cam_rig.position = _world.terrain.tile_to_world(x, y)
				_cam_rig._zoom_distance = 85.0
				_cam_rig._apply_transform()
				return
	push_warning("No low-density reserved home plot capture fixture")


## Two matched real-game views, before and after twelve simulation days.
func _capture_turbine(finished: bool) -> void:
	(_main.get_node("BuildingInfoPanel") as BuildingInfoPanel).close()
	_toolbar.open_category("select")
	if _turbine_tile.x < 0:
		_world.funds = 5000000 # capture fixture only
		_world.milestones.unlock_all()
		for y: int in range(40, 82):
			for x: int in range(40, 82):
				var tile := Vector2i(x, y)
				if not _world.get_placement_problem("wind_turbine", tile).is_empty():
					continue
				if _world.command_bus.place_service(tile, "wind_turbine"):
					_turbine_tile = tile
					break
			if _turbine_tile.x >= 0:
				break
	if _turbine_tile.x < 0:
		push_error("No turbine construction capture fixture")
		return
	var view: BuildingView = _main.get_node("BuildingView") as BuildingView
	var uid: int = _world.utilities.tile_to_utility[_turbine_tile.y * _world.width + _turbine_tile.x]
	if finished:
		_world.tick(BuildingView.CONSTRUCTION_DAYS)
	if view._turbine_construction_end_day.has(uid) == finished:
		push_error("Turbine construction state does not match capture")
	_cam_rig.position = _world.terrain.tile_to_world(_turbine_tile.x, _turbine_tile.y) + Vector3(0.0, 19.0, 0.0)
	_cam_rig._zoom_distance = 105.0
	_cam_rig._apply_transform()


## Open the real Utilities tab and its new extractor subtab.
func _capture_mines_menu() -> void:
	(_main.get_node("BuildingInfoPanel") as BuildingInfoPanel).close()
	(_main.get_node("ToolHint") as ToolHint).set_process(true)
	(_main.get_node("CheatPanel") as CheatPanel).close()
	_world.milestones.unlock_all()
	(_toolbar._category_buttons["utilities"] as Button).pressed.emit()
	(_toolbar._subtab_buttons["mines"] as Button).pressed.emit()


## The existing music screen, with a real track started and then the actual
## Music volume set to zero. Not a proof of physical-speaker output.
func _capture_music(muted: bool) -> void:
	var cheats: CheatPanel = _main.get_node("CheatPanel") as CheatPanel
	cheats.close()
	_toolbar.open_category("select")
	var menu: MainMenu = _main.get_node("MainMenu") as MainMenu
	var settings: GameSettings = _main.get("settings")
	menu.settings = settings # capture replaces the main settings object
	settings.sound = true
	settings.music_on = true
	settings.master_volume = 0.8
	settings.music_volume = 0.0 if muted else 0.6
	_main.call("_apply_settings", settings)
	var player: MusicPlayer = _main.get("music")
	if player != null and not muted:
		player.play(MusicLibrary.tracks()[0])
	menu.visible = true
	menu._open("music")
