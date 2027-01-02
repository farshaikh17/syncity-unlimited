extends Node3D
## Root game scene controller connecting SimWorld, views, tools, and UI.

## Seconds of play between automatic saves. They count while the city is paused too, because people build while paused.
const AUTOSAVE_SECONDS: float = 180.0
const AUTOSAVE_MONTHS: int = 3
## A town of our own that stands behind the title screen until the player has a city.
const SHOWCASE_PATH: String = "res://assets/showcase/title.city"
## Seconds of play between the checkpoints the game keeps by itself.
const HISTORY_SECONDS: float = 600.0

var sim_world: SimWorld
@onready var map_view: MapView = $MapView
@onready var nature_view: NatureView = $NatureView
@onready var road_mesh_builder: RoadMeshBuilder = $RoadMeshBuilder
@onready var zone_overlay: ZoneOverlay = $ZoneOverlay
@onready var building_view: BuildingView = $BuildingView
@onready var utility_view: UtilityView = $UtilityView
@onready var service_view: ServiceView = $ServiceView
var extension_view: ExtensionView
var yard_view: YardView
var slum_view: SlumView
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

var pedestrian_view: PedestrianView
var animal_view: AnimalView
var farm_view: FarmView
var toll_view: TollView
var wear_view: WearView
var transit_view: TransitView
var transit_panel: TransitPanel
var traffic_panel: TrafficPanel
var lane_panel: LanePanel
var vehicle_panel: VehiclePanel
var person_panel: PersonPanel
var ambient_view: AmbientView
var fire_view: FireView
var industry_smoke: IndustrySmoke
var emergency_view: EmergencyView
var refuse_view: RefuseView
var goods_view: GoodsView
var graphics: GraphicsApplier
var settings: GameSettings = GameSettings.new()
var _applied_settings: Dictionary = {}
var guide: GuidePanel
var notices: Notices
var wheel: WheelMenu
var tool_hint: ToolHint
var sfx: Sfx
var sound_bank: SoundBank
var ambience: Ambience
var music: MusicPlayer
var advisor_panel: AdvisorPanel
var route_overlay: RouteOverlay
var news_ticker: NewsTicker
var world_host: WorldHost
var graph_panel: GraphPanel
var cheat_panel: CheatPanel
var undo_bar: UndoBar
var plan_bar: PlanBar
var plan_view: PlanView
var city_map: CityMap
var ui_mode: UiMode
var camera_bookmarks: CameraBookmarks
var speed_test_panel: SpeedTestPanel
var demand_panel: DemandPanel
var windows: WindowKeeper = WindowKeeper.new()
var resign_panel: ResignPanel
var ai_player: AiPlayer
var _sim_speed: int = 1
## Days that are due, including the part of the current day that has already run.
var _days_due: float = 0.0
var _parts_run: int = 0
## True once the player has started or opened a city, so test tools never overwrite the player's saves.
var _is_players_city: bool = false
## Separate preference for the last city actually played, not the newest recovery file.
var _last_played_marker: String = SaveFiles.LAST_PLAYED
## True while the town behind the title screen is loaded. It is never played or saved.
var _showcase: bool = false
## Seconds of play since the city was last written to disk.
var _unsaved_seconds: float = 0.0
var _last_auto_month: int = 0
## Seconds of play since the game last kept a checkpoint of this city.
var _history_seconds: float = 0.0
## The first letter about the debt came today: a copy of the city is made at the end of the day.
var _rescue_due: bool = false
var consequence_card: ConsequenceCard
var _save_failure_dialog: ConfirmationDialog
var _quit_dialog: ConfirmationDialog


func _ready() -> void:
	ModLoader.start()
	if not settings.load_from_file():
		settings.apply_preset(GameSettings.preset_for_adapter(RenderingServer.get_video_adapter_type()))
	get_tree().auto_accept_quit = false
	main_menu.crashed_last_time = DisplayServer.get_name() != "headless" and CrashLog.begin()
	add_child(FpsLabel.new())
	graphics = GraphicsApplier.new()
	graphics.name = "GraphicsApplier"
	graphics.setup(day_night, nature_view, building_view)
	graphics.cars = car_sampler
	graphics.map_view = map_view
	add_child(graphics)
	guide = GuidePanel.new()
	guide.name = "GuidePanel"
	add_child(guide)
	notices = Notices.new()
	notices.name = "Notices"
	add_child(notices)
	tool_hint = ToolHint.new()
	tool_hint.name = "ToolHint"
	add_child(tool_hint)
	news_ticker = NewsTicker.new()
	news_ticker.name = "NewsTicker"
	add_child(news_ticker)
	graph_panel = GraphPanel.new()
	graph_panel.name = "GraphPanel"
	add_child(graph_panel)
	cheat_panel = CheatPanel.new()
	cheat_panel.name = "CheatPanel"
	add_child(cheat_panel)
	speed_test_panel = SpeedTestPanel.new()
	speed_test_panel.name = "SpeedTestPanel"
	add_child(speed_test_panel)
	speed_test_panel.setup(self)
	undo_bar = UndoBar.new()
	undo_bar.name = "UndoBar"
	add_child(undo_bar)
	undo_bar.message.connect(func(text: String) -> void: top_bar.show_status(text))
	plan_view = PlanView.new()
	plan_view.name = "PlanView"
	add_child(plan_view)
	plan_bar = PlanBar.new() # after the undo bar, so Ctrl+Z reaches the plan first
	plan_bar.name = "PlanBar"
	add_child(plan_bar)
	plan_bar.message.connect(func(text: String) -> void: top_bar.show_status(text))
	city_map = CityMap.new()
	city_map.name = "CityMap"
	add_child(city_map)
	ui_mode = UiMode.new()
	ui_mode.name = "UiMode"
	add_child(ui_mode)
	ui_mode.setup(day_night, settings, func() -> bool:
		return (main_menu != null and main_menu.is_open()) or (toolbar != null and toolbar.is_tray_open()) or (windows != null and windows.open_window() != null))
	main_menu.cheats_requested.connect(cheat_panel.toggle_visible)
	camera_bookmarks = CameraBookmarks.new()
	camera_bookmarks.name = "CameraBookmarks"
	add_child(camera_bookmarks)
	camera_bookmarks.message.connect(func(text: String) -> void: top_bar.show_status(text))
	demand_panel = DemandPanel.new()
	demand_panel.name = "DemandPanel"
	add_child(demand_panel)
	resign_panel = ResignPanel.new()
	resign_panel.name = "ResignPanel"
	add_child(resign_panel)
	resign_panel.letter_arrived.connect(func(kind: String) -> void:
		_rescue_due = kind == "worried" and _is_players_city
		if kind == "resign" and _ui_hidden:
			set_ui_hidden(false))
	resign_panel.leave_requested.connect(_leave_city)
	resign_panel.go_back_requested.connect(func() -> void:
		var path: String = SaveFiles.find_rescue_path(sim_world.city_name)
		main_menu.show_start(true)
		_load_city(path))
	advisor_panel = AdvisorPanel.new()
	advisor_panel.name = "AdvisorPanel"
	add_child(advisor_panel)
	world_host = WorldHost.new()
	world_host.name = "WorldHost"
	add_child(world_host)
	world_host.attach(self)
	world_host.resource_view.deposit_brush = cheat_panel.active_deposit_brush
	cheat_panel.brush_changed.connect(func(active: bool) -> void:
		if active:
			tool_controller.tool_state.set_mode(ToolState.Mode.NONE)
		tool_controller.set_process_unhandled_input(not active and not world_host.tools.is_active()))
	world_host.tools.tool_changed.connect(func(active: bool) -> void:
		if active:
			cheat_panel.cancel_deposit_brush())
	tool_controller.tool_state.mode_changed.connect(func(mode: ToolState.Mode) -> void:
		if mode != ToolState.Mode.NONE:
			cheat_panel.cancel_deposit_brush())
	world_host.panel.weather_changed.connect(top_bar.set_weather)
	world_host.panel.rename_city = _rename_city
	top_bar.world_toggled.connect(world_host.panel.toggle)
	ai_player = AiPlayer.new()
	ai_player.name = "AiPlayer"
	add_child(ai_player)
	ai_player.setup(self)
	main_menu.ai_player = ai_player
	windows.name = "WindowKeeper"
	add_child(windows)
	windows.changed.connect(notices.make_room_for)
	windows.changed.connect(advisor_panel.make_room_for)
	windows.changed.connect(func(_window: Control) -> void: _update_guide_visibility())
	windows.changed.connect(func(window: Control) -> void:
		if windows.is_side_report(window):
			toolbar.fold_tray())
	AudioMixer.ensure_buses()
	sfx = Sfx.new()
	add_child(sfx)
	_start_audio()
	route_overlay = RouteOverlay.new()
	route_overlay.name = "RouteOverlay"
	add_child(route_overlay)
	_connect_ui()

	# Tools instantiate this scene directly and rely on synchronous binding. The actual game may yield.
	if get_tree().current_scene == self and DisplayServer.get_name() != "headless":
		await _show_wait("Reading the last city...")
	var last: SimWorld = _load_last_city()
	# The region, not a spinning showcase city, is the title screen.
	# A city from before the random maps would put the old square region on the first screen, so it opens from its
	# own "Continue" button instead.
	if last != null:
		await _warm_loading_region(last, last.wide.region_seed)
	if last != null and last.wide.region_seed != RegionLand.MUMBAI_SEED and RegionMap.load_or_create(last.wide.region_seed).layout != "natural":
		main_menu.older_city = last.city_name
		last = null
	await _loading_step(1, "Preparing the starting world...")
	if last != null:
		await bind_world(last)
	else:
		await bind_world(_world_on_new_region())
	_is_players_city = last != null
	_show_region_home(last != null)
	ModLoader.started()
	_finish_loading()


## The sounds are made in a background thread, so the game opens at once and street sounds fade in a little later.
func _start_audio() -> void:
	if DisplayServer.get_name() == "headless":
		return
	sound_bank = SoundBank.new()
	sound_bank.start()
	ambience = Ambience.new()
	ambience.name = "Ambience"
	add_child(ambience)
	ambience.setup(sim_world, camera_rig, day_night, sound_bank, building_view)
	music = MusicPlayer.new()
	music.name = "Music"
	add_child(music)
	main_menu.music = music
	music.track_started.connect(func(title: String) -> void:
		if wheel == null:
			top_bar.show_status("Now playing: " + title))


func _connect_ui() -> void:
	tool_controller.tool_state.mode_changed.connect(zone_overlay.set_tool_mode)
	info_view_overlay.mode_changed.connect(func(mode: InfoViewOverlay.ViewMode) -> void:
		world_host.weather_view.map_view_open = mode != InfoViewOverlay.ViewMode.NONE
		zone_overlay.set_view_active(mode == InfoViewOverlay.ViewMode.ZONES)
		# A map view is read from the ground, so whatever stands on it steps aside. Plants and stations stay as landmarks.
		for standing: Node3D in [building_view, yard_view, extension_view, nature_view, slum_view] as Array[Node3D]:
			if standing != null:
				standing.visible = mode == InfoViewOverlay.ViewMode.NONE
	)
	main_menu.setup(settings)
	main_menu.opened.connect(_set_playing.bind(false))
	main_menu.closed.connect(_set_playing.bind(true))
	main_menu.closed.connect(func() -> void: world_host.region_screen.hide_title())
	main_menu.region_requested.connect(_return_to_region)
	main_menu.region_provider = func() -> RegionMap: return world_host.region
	world_host.region_screen.found_requested.connect(main_menu.show_new_on_plot)
	main_menu.opened.connect(func() -> void: sfx.play("open"))
	main_menu.closed.connect(func() -> void: sfx.play("close"))
	main_menu.new_city_requested.connect(_start_new_city)
	main_menu.random_map_requested.connect(_new_random_map)
	main_menu.region_chosen.connect(_open_region_seed)
	main_menu.pack_city_requested.connect(_open_pack_city)
	main_menu.load_city_requested.connect(_load_city)
	main_menu.checkpoint_requested.connect(func(label: String) -> void:
		main_menu.show_message("Checkpoint kept." if _keep_checkpoint(label, false) else "The checkpoint could not be saved. Is the disk full?"))
	main_menu.city_name = func() -> String: return sim_world.city_name
	main_menu.city_options = func() -> Dictionary:
		var values: Dictionary = CityOptions.read(sim_world)
		values["computer_towns"] = world_host.region.computer_towns
		return values
	main_menu.city_option_changed.connect(_set_city_option)
	main_menu.save_requested.connect(func() -> void:
		_request_manual_save(true))
	main_menu.named_save_requested.connect(func(slot: String) -> void:
		_request_manual_save(true, slot))
	main_menu.current_save_info = func() -> Dictionary:
		return SaveLoad.make_header(sim_world, "", CityMap.save_thumbnail(sim_world))
	main_menu.photo_requested.connect(func() -> void:
		main_menu.close()
		take_photo())
	main_menu.photo_mode_requested.connect(func() -> void:
		main_menu.close()
		set_ui_hidden(true))
	main_menu.quit_requested.connect(_quit_game)
	main_menu.restart_requested.connect(func() -> void:
		OS.set_restart_on_exit(true)
		_quit_game())
	main_menu.settings_changed.connect(_apply_settings)
	city_map.time_mode_requested.connect(func(mode: String) -> void:
		settings.time_of_day_mode = mode
		settings.day_night_enabled = mode == "cycle"
		settings.save_to_file()
		_apply_settings(settings))
	main_menu.speed_test_requested.connect(func() -> void:
		main_menu.close()
		speed_test_panel.start())
	camera_rig.view_changed.connect(func(on: bool) -> void:
		if _ui_hidden:
			return
		settings.city_view = on
		settings.save_to_file())
	top_bar.budget_toggled.connect(func() -> void: budget_panel.toggle_visible())
	budget_panel.place_requested.connect(func(tile: Vector2i) -> void:
		budget_panel.toggle_visible()
		camera_rig.look_at_point(sim_world.terrain.tile_to_world(tile.x, tile.y), 90.0))
	budget_panel.land_requested.connect(func(side: String) -> void: world_host.buy_land(side))
	top_bar.graphs_toggled.connect(func() -> void: graph_panel.toggle_visible())
	news_ticker.history_requested.connect(graph_panel.open_news)
	news_ticker.warnings_requested.connect(graph_panel.open_warnings)
	var focus_warning: Callable = func(tile: Vector2i) -> void:
		var local: bool = sim_world.terrain.in_tile_bounds(tile.x, tile.y)
		var focus: Vector2i = tile if local else Notices.warning_overview_tile(sim_world)
		camera_rig.look_at_point(sim_world.terrain.tile_to_world(focus.x, focus.y), 90.0 if local else maxf(400.0, sim_world.width * sim_world.terrain.tile_size * 0.65))
	graph_panel.warning_location_requested.connect(focus_warning)
	notices.warning_location_requested.connect(focus_warning)
	top_bar.demand_toggled.connect(func() -> void:
		demand_panel.set_anchor(top_bar._demand_button)
		demand_panel.toggle_visible())
	top_bar.menu_requested.connect(func() -> void: main_menu.toggle_visible())
	top_bar.region_requested.connect(_return_to_region)
	top_bar.settings_requested.connect(func() -> void: main_menu._open("settings"))
	top_bar.speed_selected.connect(func(spd: int) -> void: _sim_speed = spd)
	tool_controller.menu_requested.connect(func() -> void:
		if not windows.close_open():
			main_menu.toggle_visible())
	tool_controller.drawing_started.connect(toolbar.fold_tray)
	consequence_card = ConsequenceCard.new()
	consequence_card.name = "ConsequenceCard"
	consequence_card.visible = false
	add_child(consequence_card)
	tool_controller.confirm_service.connect(consequence_card.present)
	tool_controller.confirm_bulldoze.connect(consequence_card.present_bulldoze)
	consequence_card.bulldoze_confirmed.connect(tool_controller.bulldoze_confirmed)
	consequence_card.build_confirmed.connect(tool_controller.place_confirmed)
	consequence_card.cancelled.connect(tool_controller.cancel_confirmed)
	tool_controller.built.connect(func(ok: bool) -> void:
		sfx.play(Sfx.sound_for_build(ok, tool_controller.tool_state.mode == ToolState.Mode.BULLDOZE)))
	tool_controller.tile_clicked.connect(func(_tile: Vector2i) -> void: sfx.play("select"))
	tool_controller.vehicle_clicked.connect(func(_i: int) -> void: sfx.play("select"))
	tool_controller.person_clicked.connect(func(_info: Dictionary) -> void: sfx.play("select"))
	tool_controller.left_unconnected.connect(func(title: String, text: String) -> void:
		notices.show_warning_at(title, text, UiTheme.WARN, tool_controller.last_unconnected_tile)
		sfx.play("warn"))
	toolbar.dock_side_changed.connect(func(right: bool) -> void:
		settings.build_dock_right = right
		advisor_panel.set_build_dock_right(right)
		guide.set_build_dock_right(right)
		windows.set_build_dock_right(right)
		city_map.set_build_dock(right, toolbar.cards_are_open())
		notices.set_build_dock(right, toolbar.cards_are_open())
		if lane_panel != null:
			lane_panel.set_build_dock_right(right)
		_update_guide_visibility()
		settings.save_to_file())
	toolbar.cards_visibility_changed.connect(func(open: bool) -> void:
		city_map.set_build_dock(settings.build_dock_right, open)
		notices.set_build_dock(settings.build_dock_right, open)
		if open and windows.is_side_report(windows.open_window()):
			windows.close_open())
	toolbar.clicked.connect(func() -> void:
		sfx.play("click")
		cheat_panel.close())
	guide.tool_requested.connect(toolbar.open_tool)
	guide.step_changed.connect(toolbar.set_glow)
	advisor_panel.tool_requested.connect(toolbar.open_tool)
	advisor_panel.look_requested.connect(func(tile: Vector2i) -> void: camera_rig.look_at_point(sim_world.terrain.tile_to_world(tile.x, tile.y), 90.0))
	advisor_panel.budget_requested.connect(func() -> void: budget_panel.toggle_visible())
	building_info_panel.route_changed.connect(func(tiles: Array) -> void: route_overlay.show_route(tiles))
	building_info_panel.tool_wanted.connect(func(label: String) -> void: toolbar.open_tool("traffic", label))
	building_info_panel.lanes_wanted.connect(func(node: Vector2i) -> void: lane_panel.show_junction(node))
	main_menu.resume_guide_requested.connect(guide.resume)
	main_menu.replay_guide_requested.connect(guide.replay)
	guide.hide_requested.connect(func() -> void: top_bar.show_status("Open Help to resume or replay the guide"))


var _ui_hidden: bool = false
var _hidden_layers: Array[CanvasLayer] = []
var _hidden_overlays: Array[Node3D] = []
var _photo_input_nodes: Array[Node] = []
var _photo_key_nodes: Array[Node] = []
var _photo_tool_input: bool = false
var _photo_camera_restore: bool = false
var _photo_previous_city_view: bool = false
var _taking_photo: bool = false
var _photo_result_pending: bool = false
var _photo_result: String = ""


## H enters or leaves photo mode; a capture already in progress finishes first.
func _toggle_ui_hidden_key() -> void:
	if _taking_photo:
		return
	if _ui_hidden or not ((consequence_card != null and consequence_card.visible) or (resign_panel != null and resign_panel.is_open())):
		set_ui_hidden(not _ui_hidden)


## F12 saves the current composition, without changing its lens. In photo mode it stays hidden.
func take_photo() -> void:
	if not is_inside_tree() or get_viewport() == null or _taking_photo or _showcase or sim_world == null or (consequence_card != null and consequence_card.visible) or (resign_panel != null and resign_panel.is_open()):
		return
	_taking_photo = true
	var was_hidden: bool = _ui_hidden
	var photographed_world: SimWorld = sim_world
	set_ui_hidden(true, false)
	# Wait for the clean frame rather than taking the previous visible HUD.
	var tree: SceneTree = get_tree()
	await tree.process_frame
	if not is_inside_tree():
		_cancel_detached_photo(was_hidden)
		return
	await tree.process_frame
	if not is_inside_tree():
		_cancel_detached_photo(was_hidden)
		return
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or get_viewport() == null:
		_cancel_detached_photo(was_hidden)
		return
	var path: String = ""
	if _ui_hidden and sim_world == photographed_world:
		var texture: ViewportTexture = get_viewport().get_texture()
		if texture != null:
			path = Photo.save(texture.get_image(), photographed_world.city_name)
	_taking_photo = false
	if not was_hidden:
		set_ui_hidden(false)
	if _ui_hidden:
		_photo_result_pending = true
		_photo_result = path
	elif notices != null:
		notices.show_photo_result(path)


## A scene can leave the tree during capture; drop the request without touching a viewport.
func _cancel_detached_photo(was_hidden: bool) -> void:
	_taking_photo = false
	if not was_hidden:
		set_ui_hidden(false)


func is_ui_hidden() -> bool:
	return _ui_hidden


## Temporarily suspend UI shortcuts even for hidden layers and their controls.
func _suspend_photo_input(node: Node) -> void:
	if node.is_processing_unhandled_input():
		_photo_input_nodes.append(node)
		node.set_process_unhandled_input(false)
	if node.is_processing_unhandled_key_input():
		_photo_key_nodes.append(node)
		node.set_process_unhandled_key_input(false)
	for child: Node in node.get_children():
		_suspend_photo_input(child)


func set_ui_hidden(hide: bool, free_camera: bool = true) -> void:
	if hide == _ui_hidden:
		return
	_ui_hidden = hide
	if hide:
		# End held brushes/drag gestures safely; keep the selected normal tool and route draft.
		if world_host != null and world_host.tools != null and world_host.tools.is_active():
			world_host.tools.set_none()
		if cheat_panel != null:
			cheat_panel.cancel_deposit_brush()
		_photo_tool_input = tool_controller.is_processing_unhandled_input()
		tool_controller.tool_state.cancel_drag()
		tool_controller.set_process_unhandled_input(false)
		_hidden_layers = UiHider.hide(self)
		for child: Node in get_children():
			if child is CanvasLayer:
				_suspend_photo_input(child)
		var overlays: Array[Node3D] = [zone_overlay, info_view_overlay, problem_icons, route_overlay, plan_view, tool_controller]
		if world_host != null:
			overlays.append_array([world_host.tools, world_host.district_view, world_host.resource_view] as Array[Node3D])
		for overlay: Node3D in overlays:
			if is_instance_valid(overlay) and overlay.visible:
				overlay.hide()
				_hidden_overlays.append(overlay)
		_photo_previous_city_view = camera_rig.city_view
		_photo_camera_restore = free_camera
		if free_camera:
			camera_rig.set_city_view(false)
	else:
		UiHider.show(_hidden_layers)
		_hidden_layers.clear()
		for overlay: Node3D in _hidden_overlays:
			if is_instance_valid(overlay):
				overlay.show()
		_hidden_overlays.clear()
		for node: Node in _photo_input_nodes:
			if is_instance_valid(node):
				node.set_process_unhandled_input(true)
		_photo_input_nodes.clear()
		for node: Node in _photo_key_nodes:
			if is_instance_valid(node):
				node.set_process_unhandled_key_input(true)
		_photo_key_nodes.clear()
		tool_controller.set_process_unhandled_input(_photo_tool_input)
		if _photo_camera_restore:
			camera_rig.set_city_view(_photo_previous_city_view)
		if _photo_result_pending and notices != null:
			notices.show_photo_result(_photo_result)
		_photo_result_pending = false


func _working_on_transit() -> bool:
	return tool_controller.tool_state.mode == ToolState.Mode.TRANSIT or (transit_panel != null and transit_panel.is_open())


## The menu hides everything else, pauses the city and takes over mouse and keyboard.
func _set_playing(on: bool) -> void:
	# Closing the title screen without choosing a city starts on empty land, never in the showcase town.
	if on and _showcase:
		bind_world(SimWorld.new(42))
	set_ui_hidden(false)
	for layer: CanvasLayer in [top_bar, toolbar, info_view_bar, guide, notices, tool_hint, advisor_panel, news_ticker, graph_panel, demand_panel, cheat_panel, undo_bar, plan_bar, city_map] as Array[CanvasLayer]:
		layer.visible = on
	world_host.set_playing(on)
	if not on:
		cheat_panel.close()
		consequence_card.hide()
		tool_controller.cancel_confirmed()
		budget_panel.visible = false
		building_info_panel.visible = false
	else:
		budget_panel.visible = true
		building_info_panel.visible = true
		camera_rig.idle_spin = 0.0
	if transit_panel != null:
		transit_panel.visible = on
	if traffic_panel != null:
		traffic_panel.visible = on
	if lane_panel != null:
		lane_panel.visible = on
	if vehicle_panel != null:
		vehicle_panel.visible = on
	if person_panel != null:
		person_panel.visible = on
	camera_rig.input_enabled = on and not _loading_in_progress
	tool_controller.set_process_unhandled_input(on)


## The town for the title screen, shown on a spring day. Null when the file is missing or can't be read.
static func load_showcase() -> SimWorld:
	if not FileAccess.file_exists(SHOWCASE_PATH):
		return null
	var world: SimWorld = SaveLoad.load_from_file(SHOWCASE_PATH)
	if world != null:
		world.wide.weather.season = WeatherSystem.Season.SPRING
		world.wide.weather.state = WeatherSystem.State.CLEAR
		world.wide.weather.snow_cover = 0.0
		world.wide.weather.wetness = 0.0
		var ticks_per_year: int = world.ticks_per_month * 12
		world.tick_count += 4 * world.ticks_per_month - world.tick_count % ticks_per_year
		world.month_count = world.tick_count / world.ticks_per_month
	return world


func _load_last_city() -> SimWorld:
	return SaveFiles.load_last_played(_last_played_marker)


## Return through a real save, never via a dummy city or a lost unsaved city.
func _return_to_region() -> void:
	if _is_players_city and not save_city():
		var message: String = "Could not save the city. Free some disk space and try again."
		if main_menu.is_open():
			main_menu.show_message(message)
		elif notices != null:
			notices.show_notice("Saving failed", message, UiTheme.BAD)
		return
	_show_region_home(_is_players_city)
	if _is_players_city and world_host != null and world_host.region != null:
		world_host.region.save()


## An untouched world standing on a region nobody has seen: what lies behind the menu until a city is founded.
func _world_on_new_region() -> SimWorld:
	var world: SimWorld = SimWorld.new(42)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	world.wide.region_seed = rng.randi_range(1, 1_000_000)
	return world


## Another random map from the menu. The city that was open is saved first and stays under Load City.
func _new_random_map() -> void:
	if _loading_in_progress:
		return
	await _show_wait("Drawing a new map...")
	_keep_city()
	await _loading_step(1, "Creating a new region...")
	await bind_world(_world_on_new_region())
	_show_region_home(false)
	_finish_loading()


## A region chosen on the menu: its saved map if the player has one, else a fresh map. The city that was open is saved first.
func _open_region_seed(region_seed: int) -> void:
	if _loading_in_progress:
		return
	await _show_wait("Opening the region...")
	_keep_city()
	await _loading_step(1, "Preparing the land...")
	var world: SimWorld = SimWorld.new(42)
	world.wide.region_seed = region_seed
	await _warm_loading_region(world, region_seed)
	await bind_world(world)
	_is_players_city = false
	_show_region_home(false)
	_finish_loading()


## A city from a hand-made region: its roads and zones are laid on flat land, then it starts paused like any new city.
func _open_pack_city(pack_id: String, city_id: String) -> void:
	if _loading_in_progress:
		return
	var pack: Dictionary = RegionPacks.load_pack(pack_id)
	var info: Dictionary = RegionPacks.city(pack, city_id)
	if info.is_empty():
		return
	await _show_wait("Preparing the land...")
	_keep_city()
	await _loading_step(1, "Laying out the city...")
	var world: SimWorld = RegionPacks.new_world(pack, city_id)
	world.city_name = SaveFiles.unique_name(str(info["name"]))
	CityStart.setup(world)
	StartingCities.apply_setup(world, MainMenu.new_city_climate, MainMenu.new_city_funds)
	world.begin_in_spring()
	await bind_world(world)
	world_host.set_computer_towns(true)
	_is_players_city = true
	save_city()
	top_bar.select_speed(0)
	_finish_loading()


func _show_region_home(has_city: bool) -> void:
	if world_host == null or world_host.region == null:
		main_menu.region_home = false
		main_menu.show_start(has_city)
		return
	if has_city:
		# Refresh the last city's real footprint from the already loaded save.
		world_host.region.record_world(sim_world, SaveFiles.path_for(sim_world.city_name))
	main_menu.region_home = true
	main_menu.show_start(has_city)
	world_host.region_screen.open(world_host.region, sim_world if has_city else null, true)


func _start_new_city(seed_val: int, map_size: int, city_name: String) -> void:
	if _loading_in_progress:
		return
	await _show_wait("Preparing the land...")
	_keep_city()
	await _loading_step(1, "Creating the city...")
	var world: SimWorld = null
	if MainMenu.new_city_plot >= 0:
		world = world_host.new_world_on_plot(MainMenu.new_city_plot, city_name)
		if world == null:
			main_menu.show_message("This plot is no longer available. Pick another plot.")
			_finish_loading(false)
			return
	var on_plot: bool = world != null
	if world == null:
		var real: bool = MainMenu.new_city_land == "mumbai" and not MainMenu.new_city_own_land
		var dims: Vector2i = MumbaiLand.shared().size if real else Vector2i(map_size, map_size)
		world = SimWorld.new(seed_val, dims.x, dims.y)
		world.city_name = SaveFiles.unique_name(city_name)
		if not MainMenu.new_city_own_land:
			LandGen.apply(world, MainMenu.new_city_land)
	var own_land: bool = MainMenu.new_city_own_land and not on_plot
	if own_land:
		TerrainTools.flatten(world)
	CityStart.setup(world)
	if MainMenu.new_city_theme != CityThemes.CLASSIC:
		world.wide.set_city_theme(world, MainMenu.new_city_theme)
	CityOptions.apply(world, MainMenu.new_city_options)
	StartingCities.apply_setup(world, MainMenu.new_city_climate, MainMenu.new_city_funds)
	world.begin_in_spring()
	await bind_world(world)
	world_host.set_computer_towns(bool(MainMenu.new_city_options["computer_towns"]))
	_is_players_city = true
	if on_plot:
		world_host.save_and_record_current()
	else:
		save_city()
	if own_land or on_plot:
		# A new city opens paused, so the player can look and plan before time starts.
		top_bar.select_speed(0)
	if own_land:
		world_host.panel.show_page("Land")
	_finish_loading()


func _set_city_option(key: String, value: Variant) -> void:
	if key == "computer_towns":
		world_host.set_computer_towns(bool(value))
	else:
		CityOptions.set_value(sim_world, key, value)


## The mayor has resigned: the city is saved as it is and left behind.
func _leave_city() -> void:
	if _save_failure_dialog != null and _save_failure_dialog.visible:
		return
	if _is_players_city and not save_city():
		_show_save_failure(_finish_leave_city)
		return
	_finish_leave_city()


func _finish_leave_city() -> void:
	_is_players_city = false
	_show_region_home(false)
	main_menu.show_message("You left %s. Start a new city, or load an earlier save." % sim_world.city_name)


## target_plot: a sample city opened from a plot of the region map; it takes that plot and starts paused.
func _load_city(path: String, target_plot: int = -1) -> void:
	if _loading_in_progress:
		return
	await _show_wait("Opening your city...")
	# Read the chosen save before preserving the current city. It may be the
	# very autosave that _keep_city() would replace.
	var world: SimWorld = SaveLoad.load_from_file(path)
	if world == null:
		main_menu.show_message("This save could not be opened. It may be damaged or too old.")
		_finish_loading(false)
		return
	await _loading_step(1, "Preserving your saved cities...")
	var played_path: String = path
	var make_sample_copy: bool = SaveFiles.SAMPLE_CITIES.values().has(path)
	var on_region_plot: bool = target_plot >= 0 and world_host != null and world_host.region != null and target_plot < world_host.region.plots.size()
	if on_region_plot:
		# The sample is a city of its own: it takes the plot it was opened from, with its own land.
		world.wide.land_from_region = false
		world.wide.region_seed = world_host.region.seed_value
		world.wide.plot_id = target_plot
	if path == SaveFiles.RESIDENTIAL_SAMPLE and world.wide.land_from_region:
		await _warm_loading_region(world, world.wide.region_seed)
		var sample_region: RegionMap = RegionMap.load_or_create(world.wide.region_seed)
		if world.wide.plot_id < 0 or world.wide.plot_id >= sample_region.plots.size():
			# The sample was made on a bigger region than this version draws for its seed: play it as a city of its own
			# (it used to stop with a script error here, and the player got no city).
			world.wide.land_from_region = false
			world.wide.plot_id = -1
			sample_region = null
		var copy_path: String = str(sample_region.plots[world.wide.plot_id].get("save", "")) if sample_region != null else ""
		if not copy_path.is_empty():
			for candidate: String in SaveFiles.newest_paths(copy_path):
				var existing: SimWorld = SaveLoad.load_from_file(candidate)
				if existing != null:
					world = existing
					played_path = candidate
					make_sample_copy = false
					break
	if _is_players_city and _unsaved_seconds > 0.0:
		var recovery: String = SaveFiles.before_load_path(sim_world.city_name, path)
		if not SaveLoad.save_to_file(sim_world, recovery, sim_world.city_name + " (before loading)", CityMap.save_thumbnail(sim_world)):
			main_menu.show_message("Your current city could not be saved for recovery. Free some disk space and try again.")
			_finish_loading(false)
			return
	if make_sample_copy:
		world.city_name = SaveFiles.unique_name(world.city_name)
		SaveFiles.ensure_dir()
		played_path = SaveFiles.path_for(world.city_name)
		if not SaveLoad.save_to_file(world, played_path, "", CityMap.save_thumbnail(world)):
			main_menu.show_message("The sample city could not be copied to your saves.")
			_finish_loading(false)
			return
	if not path.ends_with(".city"):
		world.city_name = SaveFiles.unique_name("My First City")
	var went_back: bool = _is_players_city and sim_world.city_name == world.city_name
	# Old saves may be assigned a region/plot on bind; keep both identities.
	var source: Dictionary = {"region": world.wide.region_seed, "plot": world.wide.plot_id}
	await bind_world(world)
	_is_players_city = true
	SaveFiles.remember_played(world, played_path, _last_played_marker, source)
	if make_sample_copy:
		world_host.record_now()
	if on_region_plot:
		# Like every new city, a sample from the region map opens paused so the player can look first.
		top_bar.select_speed(0)
	if went_back:
		# Going back within one city has to stick, even when the player leaves it again at once.
		_unsaved_seconds = 0.001
	_finish_loading()


var _loading_overlay: LoadingOverlay


var _loading_in_progress: bool = false
var _quit_after_loading: bool = false
var _loading_stage_started: int = 0
var _loading_stage_name: String = ""


## Keep the cover up until the whole operation, including binding and saving, finishes.
func _show_wait(text: String) -> void:
	if _ui_hidden:
		set_ui_hidden(false)
	if _loading_overlay == null:
		_loading_overlay = LoadingOverlay.new()
		add_child(_loading_overlay)
	_loading_in_progress = true
	camera_rig.input_enabled = false
	_loading_overlay.begin(text)
	await get_tree().process_frame
	await get_tree().process_frame
	_loading_stage_started = Time.get_ticks_usec()
	_loading_stage_name = text


## Draw a real completed-stage count before starting the next group of work.
## Direct calls from tests and capture tools remain synchronous.
func _loading_step(completed: int, message: String) -> void:
	if not _loading_in_progress:
		return
	_log_loading_stage()
	_loading_overlay.step(completed, message)
	await get_tree().process_frame
	await get_tree().process_frame
	_loading_stage_started = Time.get_ticks_usec()
	_loading_stage_name = message


## Cold natural-region generation is pure data: do it on a private worker,
## never touching the scene or shared cache until it has returned.
func _warm_loading_region(world: SimWorld, seed: int) -> void:
	if not _loading_in_progress or seed == RegionLand.MUMBAI_SEED or RegionNatural.is_cached(seed):
		return
	var saved_region: RegionMap = RegionMap.load_saved(seed)
	if saved_region != null and saved_region.layout != "natural" and not (world.wide.land_from_region and world.wide.region_land_version == RegionLand.NATURAL_VERSION):
		# Older packed regions with actual cities need no natural terrain.
		return
	var worker: Thread = Thread.new()
	var error: Error = worker.start(func() -> RegionNatural: return RegionNatural.new(seed))
	if error != OK:
		# Normal synchronous generation remains the safe fallback.
		return
	while worker.is_alive():
		await get_tree().process_frame
	var natural: RegionNatural = worker.wait_to_finish() as RegionNatural
	if natural != null:
		RegionNatural.remember_prepared(natural)


func _log_loading_stage() -> void:
	if _loading_stage_started > 0:
		print("LOAD STAGE ", _loading_stage_name, ": ", (Time.get_ticks_usec() - _loading_stage_started) / 1000.0, " ms")


func _finish_loading(success: bool = true) -> void:
	if not _loading_in_progress:
		return
	_log_loading_stage()
	_loading_in_progress = false
	camera_rig.input_enabled = not main_menu.is_open()
	_loading_overlay.finish(success)
	if _quit_after_loading:
		_quit_after_loading = false
		_quit_game.call_deferred()


func save_city() -> bool:
	return _write_city_save(SaveFiles.path_for(sim_world.city_name))


func _write_city_save(path: String) -> bool:
	SaveFiles.ensure_dir()
	var ok: bool = SaveLoad.save_to_file(sim_world, path, "", CityMap.save_thumbnail(sim_world))
	if ok:
		if _is_players_city:
			SaveFiles.remember_played(sim_world, path, _last_played_marker)
		_unsaved_seconds = 0.0
	return ok


## Manual saves (menu and F5) ask before replacing the named save. Automatic
## recovery copies and the existing confirmed quit path remain independent.
var _overwrite_dialog: ConfirmationDialog

func _request_manual_save(from_menu: bool, slot: String = "") -> void:
	if is_instance_valid(_overwrite_dialog):
		return
	var path: String = SaveFiles.path_for(sim_world.city_name) if slot.is_empty() else SaveFiles.named_path(slot)
	if path.is_empty():
		main_menu.show_message("Enter a valid save name.")
		return
	var city: SimWorld = sim_world
	var finish: Callable = func() -> void:
		if sim_world != city:
			return
		var saved: bool = save_city() if slot.is_empty() else _write_city_save(path)
		var message: String = "Saving failed. Is the disk full?"
		if saved:
			message = "City saved." if slot.is_empty() else "Saved “%s”." % slot
		if from_menu:
			main_menu.show_message(message)
		else:
			top_bar.show_status(message)
	if not FileAccess.file_exists(path):
		finish.call()
		return
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	_overwrite_dialog = dialog
	dialog.title = "Replace saved city?"
	dialog.dialog_text = "Replace the named save for %s with the city as it is now? Automatic copies and checkpoints are kept." % sim_world.city_name
	if not slot.is_empty():
		dialog.title = "Replace named copy?"
		dialog.dialog_text = "Replace “%s” with the current city?" % slot
	dialog.ok_button_text = "Replace save"
	dialog.cancel_button_text = "Cancel"
	dialog.exclusive = true
	dialog.theme = UiTheme.get_theme()
	add_child(dialog)
	var dismiss: Callable = func() -> void:
		dialog.hide()
		dialog.queue_free()
	dialog.confirmed.connect(func() -> void:
		dismiss.call()
		finish.call())
	dialog.canceled.connect(dismiss)
	dialog.close_requested.connect(dismiss)
	dialog.popup_centered(Vector2i(480, 0))


## Every city has its own automatic copy, next to the save the player made.
func _autosave(background: bool = true) -> bool:
	SaveFiles.ensure_dir()
	SaveLoad.wait_for_write()
	if not SaveLoad.last_write_ok:
		top_bar.show_status("The last automatic save failed. Is the disk full?")
	var ok: bool = SaveLoad.save_rotating_auto(sim_world, SaveFiles.auto_path(sim_world.city_name), CityMap.save_thumbnail(sim_world), background)
	if ok:
		_unsaved_seconds = 0.0
		_last_auto_month = sim_world.month_count
	return ok


func _autosave_due() -> bool:
	return _unsaved_seconds >= AUTOSAVE_SECONDS or sim_world.month_count - _last_auto_month >= AUTOSAVE_MONTHS


## Save and Quit keeps the named save as before and also a rolling recovery copy.
func _save_on_quit() -> bool:
	return save_city() and _autosave(false)


## Sets this moment aside under a name, to go back to later. False when it could not be written.
func _keep_checkpoint(label: String, automatic: bool) -> bool:
	var text: String = label.strip_edges()
	if text.is_empty():
		text = "%s, %s" % [sim_world.city_name, UiTheme.date_text(sim_world.month_count)]
	var path: String = SaveFiles.new_checkpoint_path(sim_world.city_name, automatic)
	var ok: bool = SaveLoad.save_to_file(sim_world, path, text, CityMap.save_thumbnail(sim_world))
	if automatic:
		_history_seconds = 0.0
		if ok:
			SaveFiles.trim_history(sim_world.city_name)
		else:
			top_bar.show_status("A checkpoint could not be kept. Is the disk full?")
	return ok


## Before another city takes its place. Only the automatic copy changes, so going back to an older save still works.
func _keep_city() -> void:
	if _is_players_city and _unsaved_seconds > 0.0:
		_autosave()


func _quit_game() -> void:
	if _loading_in_progress:
		_quit_after_loading = true
		return
	if _quit_dialog != null or (_save_failure_dialog != null and _save_failure_dialog.visible):
		return
	var dialog := ConfirmationDialog.new()
	_quit_dialog = dialog
	dialog.title = "Quit Syncity Unlimited?"
	dialog.dialog_text = "Save this city before quitting?" if _is_players_city else "Quit the game?"
	dialog.ok_button_text = "Save and quit" if _is_players_city else "Quit"
	dialog.cancel_button_text = "Keep playing" if _is_players_city else "Cancel"
	var prompt_theme: Theme = UiTheme.get_theme().duplicate() as Theme
	prompt_theme.set_stylebox("panel", "AcceptDialog", UiTheme.box(UiTheme.WINDOW_BG, 0, 16))
	prompt_theme.set_color("font_focus_color", "Button", UiTheme.TEXT)
	dialog.theme = prompt_theme
	var confirm: Button = dialog.get_ok_button()
	confirm.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.PICKED, UiTheme.RADIUS_BUTTON, 12))
	confirm.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.PICKED.lightened(0.08), UiTheme.RADIUS_BUTTON, 12))
	confirm.add_theme_color_override("font_color", UiTheme.ON_PICKED)
	confirm.add_theme_color_override("font_hover_color", UiTheme.ON_PICKED)
	UiTheme.enable_keyboard(confirm)
	dialog.exclusive = true
	dialog.confirmed.connect(func() -> void:
		_dismiss_quit(dialog)
		if _is_players_city and not _save_on_quit():
			_show_save_failure(_finish_quit)
		else:
			_finish_quit())
	if _is_players_city:
		dialog.add_button("Quit without saving", false, "discard")
		dialog.custom_action.connect(func(choice: StringName) -> void:
			if choice == &"discard":
				_dismiss_quit(dialog)
				_finish_quit())
	dialog.canceled.connect(_dismiss_quit.bind(dialog))
	dialog.close_requested.connect(_dismiss_quit.bind(dialog))
	add_child(dialog)
	dialog.popup_centered(Vector2i(444, 0))


func _dismiss_quit(dialog: ConfirmationDialog) -> void:
	if _quit_dialog != dialog:
		return
	_quit_dialog = null
	dialog.hide()
	dialog.queue_free()


## The player decides what to do with unsaved progress before we change cities or quit.
func _show_save_failure(action: Callable) -> void:
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	_save_failure_dialog = dialog
	dialog.title = "City could not be saved"
	dialog.dialog_text = "Your city is still open. Check that the save folder is writable and that there is free disk space."
	dialog.ok_button_text = "Try again"
	dialog.cancel_button_text = "Keep playing"
	dialog.dialog_hide_on_ok = false
	dialog.exclusive = true
	var name_edit: LineEdit = LineEdit.new()
	name_edit.placeholder_text = "Another city name"
	name_edit.text = SaveFiles.unique_name(sim_world.city_name + " copy")
	# The name box sits under the message. Added by itself it would lie on top of the words.
	var holder: VBoxContainer = VBoxContainer.new()
	holder.alignment = BoxContainer.ALIGNMENT_END
	holder.add_child(name_edit)
	dialog.add_child(holder)
	dialog.min_size = Vector2i(720, 190)
	dialog.add_button("Save under another name", false, "save_as")
	dialog.add_button("Leave without saving", false, "discard")
	dialog.confirmed.connect(func() -> void:
		if (_save_on_quit() if action == _finish_quit else save_city()):
			_complete_save_exit(dialog, action)
		else:
			dialog.dialog_text = "Saving still failed. Your city is still open."
	)
	dialog.custom_action.connect(func(choice: StringName) -> void:
		if choice == &"discard":
			_complete_save_exit(dialog, action)
		elif choice == &"save_as":
			var new_name: String = name_edit.text.strip_edges()
			if new_name.is_empty() or new_name == sim_world.city_name or SaveFiles.unique_name(new_name) != new_name:
				dialog.dialog_text = "Choose a new city name which is not already in use."
			elif _save_city_under_name(new_name):
				_complete_save_exit(dialog, action)
			else:
				dialog.dialog_text = "Saving under that name failed. Your city is still open."
	)
	dialog.canceled.connect(_dismiss_save_failure.bind(dialog))
	dialog.close_requested.connect(_dismiss_save_failure.bind(dialog))
	add_child(dialog)
	dialog.popup_centered()


func _rename_city(words: String) -> String:
	var new_name: String = words.strip_edges().left(48)
	if new_name.is_empty():
		return "Enter a city name."
	if new_name == sim_world.city_name:
		return "The city already has this name."
	if SaveFiles.unique_name(new_name) != new_name:
		return "That name is already used by a saved city."
	if not _save_city_under_name(new_name):
		return "Could not save the renamed city. The old name is kept."
	if _is_players_city:
		world_host.record_now()
	top_bar.refresh()
	return "City renamed. Older saves are kept."


func _save_city_under_name(new_name: String) -> bool:
	var old_name: String = sim_world.city_name
	sim_world.city_name = new_name
	if save_city():
		return true
	sim_world.city_name = old_name
	return false


func _dismiss_save_failure(dialog: ConfirmationDialog) -> void:
	if _save_failure_dialog == dialog:
		_save_failure_dialog = null
	dialog.queue_free()


func _complete_save_exit(dialog: ConfirmationDialog, action: Callable) -> void:
	_dismiss_save_failure(dialog)
	action.call()


func _finish_quit() -> void:
	ai_player.switch_off()
	SaveLoad.wait_for_write()
	CrashLog.end()
	if sound_bank != null:
		sound_bank.finish()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit_game()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or main_menu.is_open():
		return
	if key.keycode == KEY_ESCAPE:
		if _back_from_city():
			get_viewport().set_input_as_handled()
	elif key.keycode == KEY_F5 and not _ui_hidden:
		_request_manual_save(false)
	elif key.keycode == KEY_F12:
		take_photo()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_H and not (key.ctrl_pressed or key.alt_pressed or key.meta_pressed):
		_toggle_ui_hidden_key()
		get_viewport().set_input_as_handled()


## The city owns the Back key even when a tool has disabled build input.
## Keep modal confirmations and the region screen in charge of their own Back key.
func _back_from_city() -> bool:
	if main_menu.is_open():
		return false
	if world_host != null and world_host.region_screen != null and world_host.region_screen.visible:
		return false
	if (_quit_dialog != null and _quit_dialog.visible) or (_save_failure_dialog != null and _save_failure_dialog.visible) or (_overwrite_dialog != null and _overwrite_dialog.visible) or (consequence_card != null and consequence_card.visible):
		return false
	# The final debt letter requires an explicit recovery or resignation choice.
	if resign_panel != null and resign_panel.is_open():
		return true
	if _ui_hidden:
		if not _taking_photo:
			set_ui_hidden(false)
		return true
	if wheel != null and wheel.is_open():
		wheel.back()
		return true
	if windows.close_open():
		return true
	if cheat_panel != null and not cheat_panel.active_deposit_brush().is_empty():
		cheat_panel.cancel_deposit_brush()
		return true
	if world_host != null and world_host.tools != null and world_host.tools.is_active():
		world_host.tools.set_none()
		return true
	if tool_controller.put_tool_away():
		return true
	# A drawer can be opened even when every choice is unavailable.
	if toolbar.cards_are_open():
		toolbar.fold_tray()
		return true
	main_menu.toggle_visible()
	return true


func bind_world(p_world: SimWorld) -> void:
	await _loading_step(2, "Preparing region terrain...")
	await _warm_loading_region(p_world, p_world.wide.region_seed if p_world.wide.region_seed != 0 else WorldHost.DEFAULT_REGION_SEED)
	await _loading_step(2, "Drawing the terrain...")
	consequence_card.hide()
	sim_world = p_world
	_last_auto_month = sim_world.month_count
	_showcase = false
	_is_players_city = false
	_days_due = 0.0
	_parts_run = 0
	_rescue_due = false
	_unsaved_seconds = 0.0
	_history_seconds = 0.0
	sim_world.tick_passed.connect(func(_t: int) -> void:
		if _rescue_due:
			_rescue_due = false
			SaveFiles.ensure_dir()
			SaveLoad.save_to_file(sim_world, SaveFiles.rescue_path(sim_world.city_name), "", CityMap.save_thumbnail(sim_world))
	)
	sim_world.milestones.milestone_unlocked.connect(func(_id: String, _name: String) -> void: sfx.play("goal"))
	sim_world.goal_reached.connect(func(_title: String, _prize: int) -> void: sfx.play("goal"))
	sim_world.fires.fire_started.connect(func(_building_id: int) -> void: sfx.play("siren"))
	map_view.build(sim_world.terrain)
	var spec: Dictionary = sim_world.wide.land_gen
	if not spec.is_empty():
		map_view.set_region_land(LandGen.source(spec), spec["origin"] as Vector2i)
	await _loading_step(3, "Preparing nature...")
	if nature_view != null:
		nature_view.setup(sim_world, map_view)
	await _loading_step(4, "Preparing streets...")
	road_mesh_builder.setup(sim_world)
	road_mesh_builder.rebuild_all()
	zone_overlay.setup(sim_world)
	await _loading_step(5, "Preparing buildings...")
	building_view.setup(sim_world)
	await _loading_step(6, "Preparing utilities and services...")
	utility_view.setup(sim_world, building_view.get_facade_material())
	service_view.setup(sim_world, building_view.get_facade_material())
	if extension_view == null:
		extension_view = ExtensionView.new()
		extension_view.name = "ExtensionView"
		add_child(extension_view)
	extension_view.setup(sim_world, building_view.get_facade_material())
	if yard_view == null:
		yard_view = YardView.new()
		yard_view.name = "YardView"
		add_child(yard_view)
	yard_view.setup(sim_world, building_view.get_facade_material())
	if slum_view == null:
		slum_view = SlumView.new()
		slum_view.name = "SlumView"
		add_child(slum_view)
	slum_view.setup(sim_world, building_view.get_facade_material())
	await _loading_step(7, "Preparing transport and people...")
	car_sampler.setup(sim_world)
	car_sampler.day_night = day_night
	car_sampler.camera_rig = camera_rig
	if pedestrian_view == null:
		pedestrian_view = PedestrianView.new()
		pedestrian_view.name = "PedestrianView"
		add_child(pedestrian_view)
	pedestrian_view.setup(sim_world)
	if graphics != null:
		graphics.pedestrians = pedestrian_view
	pedestrian_view.max_people = roundi(PedestrianView.MAX_PEOPLE * GraphicsItems.crowd_scale(settings.crowd_level))
	if animal_view == null:
		animal_view = AnimalView.new()
		animal_view.name = "AnimalView"
		add_child(animal_view)
	animal_view.setup(sim_world)
	if farm_view == null:
		farm_view = FarmView.new()
		farm_view.name = "FarmView"
		add_child(farm_view)
	farm_view.setup(sim_world)
	if toll_view == null:
		toll_view = TollView.new()
		toll_view.name = "TollView"
		add_child(toll_view)
	toll_view.setup(sim_world)
	if wear_view == null:
		wear_view = WearView.new()
		wear_view.name = "WearView"
		add_child(wear_view)
	wear_view.setup(sim_world)
	if transit_view == null:
		transit_view = TransitView.new()
		transit_view.name = "TransitView"
		add_child(transit_view)
		transit_view.routes_wanted = _working_on_transit
	transit_view.setup(sim_world)
	await _loading_step(8, "Preparing city activity...")
	if ambient_view == null:
		ambient_view = AmbientView.new()
		ambient_view.name = "AmbientView"
		add_child(ambient_view)
	ambient_view.setup(sim_world)
	if fire_view == null:
		fire_view = FireView.new()
		fire_view.name = "FireView"
		add_child(fire_view)
	fire_view.setup(sim_world)
	if industry_smoke == null:
		industry_smoke = IndustrySmoke.new()
		industry_smoke.name = "IndustrySmoke"
		add_child(industry_smoke)
	industry_smoke.setup(sim_world, building_view)
	if emergency_view == null:
		emergency_view = EmergencyView.new()
		emergency_view.name = "EmergencyView"
		add_child(emergency_view)
	emergency_view.setup(sim_world)
	if refuse_view == null:
		refuse_view = RefuseView.new()
		refuse_view.name = "RefuseView"
		add_child(refuse_view)
	refuse_view.setup(sim_world)
	if goods_view == null:
		goods_view = GoodsView.new()
		goods_view.name = "GoodsView"
		add_child(goods_view)
	goods_view.setup(sim_world, transit_view)
	await _loading_step(9, "Preparing lighting and camera...")
	info_view_overlay.setup(sim_world)
	if ambience != null:
		ambience.set_world(sim_world)
	info_view_bar.setup(info_view_overlay)
	route_overlay.setup(sim_world.terrain)
	building_info_panel.setup(sim_world, tool_controller, extension_view)
	problem_icons.setup(sim_world)
	day_night.setup(sim_world, world_env, sun_light, camera_rig)
	day_night.set_road_furniture(road_mesh_builder.get_furniture())
	road_mesh_builder.get_furniture().lane_places = car_sampler.get_places()
	day_night.register_terrain_material(map_view.get_terrain_material())
	day_night.register_water_material(map_view.get_water_material())
	day_night.register_facade_material(building_view.get_facade_material())
	day_night.register_facade_material(building_view.get_abandoned_facade_material())
	for mat: ShaderMaterial in car_sampler.get_night_materials():
		day_night.register_facade_material(mat)
	_apply_settings(settings, true)
	var cam_cfg: Dictionary = sim_world.tuning.get("camera", {}) as Dictionary
	var world_w: float = float(sim_world.width) * sim_world.terrain.tile_size
	var world_h: float = float(sim_world.height) * sim_world.terrain.tile_size
	camera_rig.building_bounds_at = building_view.camera_bounds_at
	camera_rig.configure(world_w, world_h, cam_cfg, sim_world.terrain)
	# Map tuning supplies a default. The player's preference wins after binding a city.
	camera_rig.edge_pan_enabled = settings.edge_pan
	# New land starts one step closer, so the first streets are easy to see.
	camera_rig.start_at(_city_middle(), 95.0 if sim_world.buildings.is_empty() else 300.0)
	await _loading_step(10, "Connecting city tools...")
	tool_controller.setup(sim_world, camera_rig)
	toolbar.setup(tool_controller, utility_view)
	toolbar.set_dock_right(settings.build_dock_right)
	_setup_wheel()
	top_bar.setup(sim_world)
	budget_panel.setup(sim_world)
	if transit_panel == null:
		transit_panel = TransitPanel.new()
		transit_panel.name = "TransitPanel"
		add_child(transit_panel)
		toolbar.lines_panel_requested.connect(func() -> void: transit_panel.toggle_visible())
	transit_panel.layer = 3  # above the adviser chip, which would cover its header
	transit_panel.setup(sim_world, toolbar, tool_controller)
	if traffic_panel == null:
		traffic_panel = TrafficPanel.new()
		traffic_panel.name = "TrafficPanel"
		add_child(traffic_panel)
		toolbar.jams_panel_requested.connect(func() -> void: traffic_panel.toggle_visible())
	traffic_panel.setup(sim_world, camera_rig)
	if lane_panel == null:
		lane_panel = LanePanel.new()
		lane_panel.name = "LanePanel"
		add_child(lane_panel)
		tool_controller.junction_clicked.connect(lane_panel.show_junction)
	lane_panel.setup(sim_world)
	lane_panel.set_build_dock_right(settings.build_dock_right)
	if vehicle_panel == null:
		vehicle_panel = VehiclePanel.new()
		vehicle_panel.name = "VehiclePanel"
		add_child(vehicle_panel)
		tool_controller.vehicle_clicked.connect(func(i: int) -> void:
			person_panel.close()
			vehicle_panel.show_vehicle(i))
	if person_panel == null:
		person_panel = PersonPanel.new()
		person_panel.name = "PersonPanel"
		add_child(person_panel)
		tool_controller.person_clicked.connect(func(info: Dictionary) -> void:
			vehicle_panel.close()
			person_panel.show_person(info))
	tool_controller.car_sampler = car_sampler
	tool_controller.pedestrian_view = pedestrian_view
	vehicle_panel.setup(sim_world, car_sampler, camera_rig)
	person_panel.setup(sim_world, camera_rig, day_night)
	await _loading_step(11, "Connecting city reports...")
	guide.setup(sim_world, settings.show_guide)
	guide.set_build_dock_right(settings.build_dock_right)
	notices.setup(sim_world)
	notices.set_build_dock(settings.build_dock_right, toolbar.cards_are_open())
	notices.avoid_guide(guide._panel)
	advisor_panel.setup(sim_world)
	advisor_panel.set_build_dock_right(settings.build_dock_right)
	news_ticker.setup(sim_world, day_night)
	if not toolbar._preview_row.visibility_changed.is_connected(_update_news_visibility):
		toolbar._preview_row.visibility_changed.connect(_update_news_visibility)
	_update_news_visibility()
	graph_panel.setup(sim_world)
	plan_bar.setup(sim_world, tool_controller, camera_rig, plan_view)
	undo_bar.setup(sim_world, plan_bar)
	city_map.setup(sim_world, camera_rig, info_view_overlay)
	city_map.set_build_dock(settings.build_dock_right, toolbar.cards_are_open())
	info_view_bar.map_toggle = city_map.toggle_map
	city_map.set_time_mode(settings.time_of_day_mode)
	_apply_wheel_look()
	camera_bookmarks.setup(camera_rig, sim_world.seed_value)
	cheat_panel.setup(sim_world, world_host.tools, building_view, camera_rig)
	demand_panel.setup(sim_world)
	resign_panel.setup(sim_world, notices)
	tool_hint.setup(tool_controller, toolbar)
	await _loading_step(12, "Connecting the region...")
	world_host.bind(sim_world)
	await _loading_step(13, "Finishing the city...")
	_watch_windows()
	var adviser_window: Control = advisor_panel.get_window_control()
	if not adviser_window.visibility_changed.is_connected(_update_guide_visibility):
		adviser_window.visibility_changed.connect(_update_guide_visibility)
	if not city_map._map_panel.visibility_changed.is_connected(_update_guide_visibility):
		city_map._map_panel.visibility_changed.connect(_update_guide_visibility)
	if not lane_panel.get_window_control().visibility_changed.is_connected(_update_guide_visibility):
		lane_panel.get_window_control().visibility_changed.connect(_update_guide_visibility)
	_update_guide_visibility()
	main_menu.close()


## The wheel is the build menu. Starting the game with "-- --old-menu" brings back the side rail.
func _setup_wheel() -> void:
	if OS.get_cmdline_user_args().has("--old-menu"):
		return
	if wheel == null:
		wheel = WheelMenu.new()
		wheel.name = "WheelMenu"
		add_child(wheel)
		wheel.clicked.connect(func() -> void: toolbar.clicked.emit())
		toolbar.visibility_changed.connect(func() -> void:
			wheel.visible = toolbar.visible
			if not wheel.visible:
				wheel.close())
	toolbar.set_wheel_mode(true)
	if not windows.changed.is_connected(_on_window_for_wheel):
		windows.changed.connect(_on_window_for_wheel)
	wheel.setup(toolbar, tool_controller)
	wheel.visible = toolbar.visible


## The rest of the playing screen in the wheel look: a bare top line, no bottom bar, round Map and
## Undo, advisers behind the bulb and a short building card. Runs once the panels exist.
func _apply_wheel_look() -> void:
	if wheel == null:
		return
	top_bar.set_wheel_line(advisor_panel.toggle_next, advisor_panel.new_tip_count, {
		"News": func() -> void: news_ticker.history_requested.emit(),
		"Warnings": func() -> void: news_ticker.warnings_requested.emit(),
	})
	top_bar.wheel_line().menu_changed.connect(_update_guide_visibility)
	news_ticker.tuck_away()
	city_map.make_round()
	undo_bar.make_round()
	advisor_panel.hide_chip()
	building_info_panel.set_compact(true)
	if not wheel.opened_changed.is_connected(_on_wheel_opened):
		wheel.opened_changed.connect(_on_wheel_opened)


## Nothing else sits over the wheel.
func _on_wheel_opened(open: bool) -> void:
	city_map.set_button_hidden(open)
	undo_bar.set_buttons_hidden(open)
	if top_bar.banners != null:
		top_bar.banners.visible = not open
	if notices != null:
		notices.visible = not open and toolbar.visible
	if open and top_bar.wheel_line() != null:
		top_bar.wheel_line().close_menu()


func _on_window_for_wheel(window: Control) -> void:
	if wheel != null:
		# The short building card leaves the Build button where it is.
		wheel.set_blocked(window != null and window != building_info_panel.get_window_control())


func _update_guide_visibility() -> void:
	var adviser_window: Control = advisor_panel.get_window_control()
	guide.set_obscured(windows.is_side_report(windows.open_window()) or
		(adviser_window != null and adviser_window.visible) or
		(top_bar.wheel_line() != null and top_bar.wheel_line().menu_open()) or
		(lane_panel != null and lane_panel.get_window_control().visible) or
		(settings.build_dock_right and city_map._map_panel != null and city_map._map_panel.visible))


## The panels build their windows when they get their first city, so this runs after that.
func _update_news_visibility() -> void:
	news_ticker.set_obscured(toolbar._preview_row != null and toolbar._preview_row.visible)


func _watch_windows() -> void:
	for panel: Node in [budget_panel, graph_panel, demand_panel, cheat_panel, advisor_panel, building_info_panel, vehicle_panel, person_panel, transit_panel, traffic_panel, lane_panel, world_host.panel] as Array[Node]:
		windows.watch(panel.call("get_window_control") as Control, Callable(panel, "close"), panel not in [demand_panel, advisor_panel, lane_panel])
	windows.watch(city_map.get_window_control(), city_map.close)
	windows.set_build_dock_right(settings.build_dock_right)


## Middle of what has been built, or good building land when the map is empty.
func _city_middle() -> Vector3:
	var middle: Vector2i = sim_world.terrain.find_start_tile() if sim_world.buildings.is_empty() else Vector2i.ZERO
	if not sim_world.buildings.is_empty():
		var sum: Vector2i = Vector2i.ZERO
		for b_v: Variant in sim_world.buildings.values():
			sum += (b_v as Dictionary)["origin"] as Vector2i
		middle = sum / sim_world.buildings.size()
	return sim_world.terrain.tile_to_world(middle.x, middle.y)


## Counteract automatic canvas stretch while keeping at least 1280x720 logical space.
func _apply_ui_scale(s: GameSettings) -> void:
	var win: Window = get_window()
	# Changing the scale also counts as a resize, so it is only set when it really differs.
	var wanted: float = GameSettings.interface_content_scale(Vector2(win.size), s.ui_scale_percent)
	if not is_equal_approx(win.content_scale_factor, wanted):
		win.content_scale_factor = wanted
	if not win.size_changed.is_connected(_on_window_resized):
		win.size_changed.connect(_on_window_resized)


func _on_window_resized() -> void:
	if settings != null:
		_apply_ui_scale(settings)


func _apply_settings(s: GameSettings, force: bool = false) -> void:
	s.apply_shortcuts()
	var current: Dictionary = _settings_snapshot(s)
	var previous: Dictionary = {} if force else _applied_settings
	_applied_settings = current
	var time_changed: bool = previous.get("time") != current["time"]
	if city_map != null and time_changed:
		city_map.set_time_mode(s.time_of_day_mode)
	if day_night != null and time_changed:
		day_night.apply_time_mode(s.time_of_day_mode)
		day_night.set_cycle_enabled(s.day_night_enabled)
	graphics.apply(s, force)
	if previous.get("pace") != current["pace"]:
		GraphicsApplier.apply_pace(s)
	if previous.get("weather") != current["weather"] and world_host != null and world_host.weather_view != null:
		var integrated: bool = RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
		world_host.weather_view.particle_quality = mini(s.weather_level, 1) if integrated else s.weather_level
	if previous.get("colour_blind") != current["colour_blind"]:
		UiTheme.set_colour_blind(s.colour_blind, not force, self)
	if previous.get("frosted") != current["frosted"]:
		UiTheme.set_frosted_panels(bool(current["frosted"]))
	if previous.get("reduce_motion") != current["reduce_motion"]:
		UiTheme.set_reduce_motion(s.reduce_motion)
	if ui_mode != null:
		ui_mode.settings = s
		if time_changed or previous.get("menu_mode") != current["menu_mode"]:
			ui_mode.apply_immediate()
	if previous.get("ui_scale") != current["ui_scale"]:
		_apply_ui_scale(s)
	if previous.get("edge_pan") != current["edge_pan"]:
		camera_rig.edge_pan_enabled = s.edge_pan
	if previous.get("camera_pan_percent") != current["camera_pan_percent"]:
		camera_rig.pan_speed_multiplier = float(s.camera_pan_percent) / 100.0
	if previous.get("city_view") != current["city_view"]:
		camera_rig.set_city_view(s.city_view)
	if previous.get("sound") != current["sound"]:
		sfx.enabled = s.sound
	if previous.get("audio") != current["audio"]:
		AudioMixer.apply(s)
	if music != null:
		if previous.get("music_enabled") != current["music_enabled"]:
			music.enabled = bool(current["music_enabled"])
		if previous.get("playlist") != current["playlist"]:
			music.choose(s.music_choice, s.music_skipped)
	if previous.get("fullscreen") != current["fullscreen"] or previous.get("window_size_choice") != current["window_size_choice"]:
		_apply_window_preference(s)


## Do not request an OS window in the headless test runner.
func _apply_window_preference(s: GameSettings) -> void:
	if DisplayServer.get_name() == "headless" or not get_viewport() is Window:
		return
	if s.fullscreen:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if s.window_size_choice == 0:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_MAXIMIZED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		return
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var size: Vector2i = GameSettings.fitted_window_size(s.window_size_choice, usable.size)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(usable.position + (usable.size - size) / 2)


## Settings are edited in place. Keep values from the last application so subsequent clicks
## can compare them even when the settings object itself has not changed.
static func _settings_snapshot(s: GameSettings) -> Dictionary:
	return {
		"time": [s.time_of_day_mode, s.day_night_enabled],
		"colour_blind": s.colour_blind,
		"frosted": s.frosted_panels and s.quality_preset > GameSettings.QualityPreset.LOW,
		"reduce_motion": s.reduce_motion,
		"menu_mode": s.menu_colours,
		"ui_scale": s.ui_scale_percent,
		"edge_pan": s.edge_pan,
		"camera_pan_percent": s.camera_pan_percent,
		"city_view": s.city_view,
		"sound": s.sound,
		"audio": [s.sound, s.master_volume, s.music_volume, s.ambience_volume, s.effects_volume],
		"music_enabled": s.music_on and s.sound,
		"playlist": [s.music_choice, s.music_skipped.duplicate()],
		"fullscreen": s.fullscreen,
		"window_size_choice": s.window_size_choice,
		"pace": [s.frame_limit, s.vsync],
		"weather": s.weather_level,
	}


## Give traffic, rain and turbine rotors the same speed as a game day.
func _step_visual_clock(delta: float) -> float:
	var day_seconds: float = 0.0
	var speed: float = 0.0
	if sim_world != null and _sim_speed > 0 and _quit_dialog == null and not main_menu.is_open() and not resign_panel.is_open() and not consequence_card.visible and (_save_failure_dialog == null or not _save_failure_dialog.visible):
		var timing: Dictionary = sim_world.tuning.get("time", {}) as Dictionary
		day_seconds = seconds_per_day(timing, _sim_speed)
		speed = seconds_per_day(timing, 1) / day_seconds
	car_sampler.animation_speed = speed
	world_host.weather_view.set_animation_speed(speed)
	MovingParts.speed = speed
	PedestrianView.speed = speed
	AnimalView.speed = speed
	GoodsView.speed = speed
	AmbientView.speed = speed
	EmergencyView.speed = speed
	RefuseView.speed = speed
	IndustrySmoke.speed = speed
	utility_view.advance_turbines(delta * speed)
	if farm_view != null:
		farm_view.animation_speed = speed
	return day_seconds


static func seconds_per_day(timing: Dictionary, speed: int) -> float:
	match speed:
		2:
			return float(timing.get("tick_seconds_2x", 0.25))
		3:
			return float(timing.get("tick_seconds_4x", 0.125))
		_:
			return float(timing.get("tick_seconds_1x", 0.5))


func _process(delta: float) -> void:
	if _loading_in_progress:
		return
	if UiTheme.palette_pending():
		UiTheme.step_palette()
	if graphics != null:
		main_menu.set_applying(graphics.is_applying() or UiTheme.palette_pending())
	var step_sec: float = _step_visual_clock(delta)
	if _quit_dialog != null:
		return
	if consequence_card.visible:
		return
	if _save_failure_dialog != null and _save_failure_dialog.visible:
		return
	if vehicle_panel != null:
		vehicle_panel.update_follow()
	if person_panel != null:
		person_panel.update_follow(delta)
	if _is_players_city and not main_menu.is_open():
		_unsaved_seconds += delta
		if _autosave_due():
			_autosave()
		_history_seconds += delta
		if _history_seconds >= HISTORY_SECONDS:
			_keep_checkpoint("", true)
	if ai_player != null and ai_player.runs_the_clock:
		_days_due = 0.0
		_parts_run = 0
		return
	if step_sec <= 0.0:
		return
	# A slow computer lets the city run a little slower instead of piling up work it can never finish.
	_days_due = minf(_days_due + delta / step_sec, 1.5)
	# Each day is done in small parts spread over its time, so that heavy days don't freeze the picture.
	var began: int = Time.get_ticks_usec()
	_advance_due_parts(began)
	if Time.get_ticks_usec() - began < 2000:
		sim_world.work_ahead(2500)
	# After a heavy part of the day the views wait for the next frame with their own work.
	if Time.get_ticks_usec() - began > 4000:
		FrameShare.use_up()


func _advance_due_parts(began: int) -> void:
	while _days_due * float(SimWorld.DAY_PARTS) >= float(_parts_run + 1):
		if sim_world.advance_part():
			_days_due -= 1.0
			_parts_run = 0
		else:
			_parts_run += 1
		# Always make progress, but leave remaining parts for the next picture after a heavy part.
		if Time.get_ticks_usec() - began >= 4000:
			break
