extends Node3D
## Root game scene controller connecting SimWorld, views, tools, and UI.

const SAVE_PATH: String = "user://quicksave.json"
const AUTOSAVE_PATH: String = "user://autosave.json"

var sim_world: SimWorld
@onready var map_view: MapView = $MapView
@onready var nature_view: NatureView = $NatureView
@onready var road_mesh_builder: RoadMeshBuilder = $RoadMeshBuilder
@onready var zone_overlay: ZoneOverlay = $ZoneOverlay
@onready var building_view: BuildingView = $BuildingView
@onready var utility_view: UtilityView = $UtilityView
@onready var service_view: ServiceView = $ServiceView
@onready var car_sampler: CarSampler = $CarSampler
@onready var info_view_overlay: InfoViewOverlay = $InfoViewOverlay
@onready var info_view_bar: InfoViewBar = $InfoViewBar
@onready var building_info_panel: BuildingInfoPanel = $BuildingInfoPanel
@onready var problem_icons: ProblemIcons = $ProblemIcons
@onready var day_night: DayNightController = $DayNightController
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var camera_rig: CameraRig = $CameraRig
@onready var tool_controller: ToolController = $ToolController
@onready var toolbar: BottomToolbar = $BottomToolbar
@onready var top_bar: TopBar = $TopBar
@onready var budget_panel: BudgetPanel = $BudgetPanel
@onready var main_menu: MainMenu = $MainMenu

var settings: GameSettings = GameSettings.new()
var _city_life_view: CityLifeView
var _sim_speed: int = 1
var _tick_accum: float = 0.0


func _ready() -> void:
	settings.load_from_file()
	bind_world(SimWorld.new(42))
	main_menu.setup(settings)
	main_menu.new_city_requested.connect(func(seed_val: int, map_size: int) -> void:
		bind_world(SimWorld.new(seed_val, map_size, map_size))
	)
	main_menu.load_city_requested.connect(func(path: String) -> void:
		var loaded: SimWorld = SaveLoad.load_from_file(path)
		if loaded != null:
			bind_world(loaded)
	)
	main_menu.settings_changed.connect(_apply_settings)
	top_bar.budget_toggled.connect(func() -> void: budget_panel.toggle_visible())
	top_bar.menu_requested.connect(func() -> void: main_menu.toggle_visible())
	top_bar.speed_selected.connect(func(spd: int) -> void: _sim_speed = spd)
	top_bar.save_requested.connect(func() -> void: SaveLoad.save_to_file(sim_world, SAVE_PATH))
	top_bar.load_requested.connect(func() -> void:
		var loaded: SimWorld = SaveLoad.load_from_file(SAVE_PATH)
		if loaded != null:
			bind_world(loaded)
	)


func bind_world(p_world: SimWorld) -> void:
	sim_world = p_world
	sim_world.month_passed.connect(func(m: int, _t: int) -> void:
		if m % 3 == 0:
			SaveLoad.save_to_file(sim_world, AUTOSAVE_PATH)
	)
	map_view.build(sim_world.terrain)
	if nature_view != null:
		nature_view.setup(sim_world)
	road_mesh_builder.setup(sim_world)
	road_mesh_builder.rebuild_all()
	zone_overlay.setup(sim_world)
	building_view.setup(sim_world)
	utility_view.setup(sim_world)
	service_view.setup(sim_world)
	car_sampler.setup(sim_world)
	if _city_life_view == null:
		_city_life_view = CityLifeView.new()
		_city_life_view.name = "CityLifeView"
		add_child(_city_life_view)
	_city_life_view.setup(sim_world)
	info_view_overlay.setup(sim_world)
	info_view_bar.setup(info_view_overlay)
	building_info_panel.setup(sim_world, tool_controller)
	problem_icons.setup(sim_world)
	day_night.setup(sim_world, world_env, sun_light, camera_rig)
	day_night.set_road_furniture(road_mesh_builder.get_furniture())
	day_night.set_car_sampler(car_sampler)
	day_night.register_terrain_material(map_view.get_terrain_material())
	day_night.register_water_material(map_view.get_water_material())
	day_night.register_facade_material(building_view.get_facade_material())
	day_night.register_facade_material(building_view.get_abandoned_facade_material())
	day_night.register_facade_material(service_view.get_facade_material())
	day_night.register_facade_material(utility_view.get_facade_material())
	_apply_settings(settings)
	_sync_zone_overlay_visibility()
	var cam_cfg: Dictionary = sim_world.tuning.get("camera", {}) as Dictionary
	var world_w: float = float(sim_world.width) * sim_world.terrain.tile_size
	var world_h: float = float(sim_world.height) * sim_world.terrain.tile_size
	camera_rig.configure(world_w, world_h, cam_cfg)
	tool_controller.setup(sim_world, camera_rig)
	toolbar.setup(tool_controller, utility_view)
	top_bar.setup(sim_world)
	budget_panel.setup(sim_world)


func _sync_zone_overlay_visibility() -> void:
	if zone_overlay == null:
		return
	var tool_active: bool = false
	if tool_controller != null and tool_controller.tool_state != null:
		var m: int = tool_controller.tool_state.mode
		tool_active = (m == ToolState.Mode.ZONE or m == ToolState.Mode.ROAD or m == ToolState.Mode.BULLDOZE)
	var zones_view: bool = (info_view_overlay != null and info_view_overlay.current_mode == InfoViewOverlay.ViewMode.ZONES)
	zone_overlay.set_overlay_visible(tool_active or zones_view)


func _apply_settings(s: GameSettings) -> void:
	if day_night != null:
		day_night.apply_time_mode(s.time_of_day_mode)
		day_night.set_cycle_enabled(s.day_night_enabled)
		day_night.set_ssao_enabled(s.ssao_enabled)
		day_night.set_reflections_enabled(s.reflections_enabled)
		day_night.shadow_distance_scale = s.shadow_distance_scale
	if sun_light != null:
		sun_light.shadow_enabled = s.shadows_enabled
	if nature_view != null:
		nature_view.set_lod_scale(s.tree_lod_scale)
	if building_view != null:
		building_view.set_lod_distances(s.building_lod_full, s.building_lod_cull)
	if get_viewport() != null:
		match s.msaa_mode:
			0: get_viewport().msaa_3d = Viewport.MSAA_DISABLED
			1: get_viewport().msaa_3d = Viewport.MSAA_2X
			_: get_viewport().msaa_3d = Viewport.MSAA_4X


func _process(delta: float) -> void:
	_sync_zone_overlay_visibility()
	if sim_world == null or _sim_speed <= 0:
		return
	var time_cfg: Dictionary = sim_world.tuning.get("time", {}) as Dictionary
	var step_sec: float = float(time_cfg.get("tick_seconds_1x", 0.5))
	if _sim_speed == 2:
		step_sec = float(time_cfg.get("tick_seconds_2x", 0.25))
	elif _sim_speed >= 3:
		step_sec = float(time_cfg.get("tick_seconds_4x", 0.125))
	_tick_accum += delta
	while _tick_accum >= step_sec:
		_tick_accum -= step_sec
		sim_world.tick(1)
