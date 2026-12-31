extends SceneTree
## A real Godot container-layout smoke check (no graphics device required).
## godot --headless --path . --script res://tools/check_main_screen_layout.gd

func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.city_name = "A very long city name at the edge of the region"
	world.funds = 987654321012345
	var top: TopBar = TopBar.new()
	viewport.add_child(top)
	top.setup(world)
	top.set_weather("Late winter: heavy snowfall and very strong winds across the city", "")
	var toolbar: BottomToolbar = BottomToolbar.new()
	viewport.add_child(toolbar)
	var controller: ToolController = ToolController.new()
	controller.sim_world = world
	controller.sim_world.milestones.unlock_all()
	toolbar.setup(controller)
	toolbar.open_category("select")
	var demand: DemandPanel = DemandPanel.new()
	viewport.add_child(demand)
	demand.setup(world)
	demand.set_anchor(top._demand_button)
	var fits: bool = true
	for screen: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		viewport.size = screen
		for i: int in range(3):
			await process_frame
		var header: Rect2 = (top.get_child(0) as Control).get_global_rect()
		var dock: Rect2 = toolbar._dock_panel.get_global_rect()
		print("Header: ", header, " Dock: ", dock, " at ", screen)
		fits = fits and header.position.x >= 0 and header.end.x <= screen.x + 1 and header.end.y <= UiTheme.TOP_HEIGHT + 1
		fits = fits and dock.position.x >= 0 and dock.end.x <= screen.x and dock.position.y >= header.end.y and dock.end.y <= screen.y
		for button: Button in toolbar._category_buttons.values():
			var label: Label = button.get_child(0).get_child(1) as Label
			fits = fits and label.get_combined_minimum_size().x <= button.size.x - 2.0
		demand.toggle_visible()
		await process_frame
		await process_frame
		for expanded: bool in [false, true]:
			if expanded:
				demand._details_button.pressed.emit()
				await process_frame
				await process_frame
			var panel: Rect2 = demand._panel.get_global_rect()
			var anchor: Rect2 = top._demand_button.get_global_rect()
			var inside: bool = panel.position.x >= 0 and panel.end.x <= screen.x + 1 and panel.position.y >= anchor.end.y and panel.end.y <= screen.y
			print("Demand panel ", expanded, " at ",screen,": ",panel, " anchor ",anchor," fits ",inside)
			fits = fits and inside
		demand._details_button.pressed.emit()
		demand.close()
	# The previous cloud picture showed the bridge row below the screen.
	# Open actual drawing controls at all supported sizes on both dock sides.
	for screen: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		viewport.size = screen
		for right: bool in [false, true]:
			toolbar.set_dock_right(right)
			toolbar.open_tool("roads", "Boulevard")
			for level: String in ["auto", "ground", "bridge"]:
				controller.tool_state.road_level = level
				toolbar._road_options.refresh()
				for i: int in range(5):
					await process_frame
				var options: Rect2 = toolbar._preview_row.get_global_rect()
				var panel: Rect2 = toolbar._options_panel.get_global_rect()
				var rail: Rect2 = toolbar._root_box.get_global_rect()
				var inside: bool = options.position.y >= 0.0 and options.end.y <= screen.y - UiTheme.SCREEN_EDGE + 1.0
				inside = inside and panel.end.y <= options.end.y + 1.0 and rail.end.y <= options.position.y
				if level != "ground":
					inside = inside and toolbar._road_options._bridge_row.get_global_rect().end.y <= options.end.y
				print("Road options ", screen, " right=", right, " ", level, ": ", options, " fits ", inside)
				fits = fits and inside
	toolbar.open_category("select")
	var guide: GuidePanel = GuidePanel.new()
	viewport.add_child(guide)
	guide.setup(world, true)
	for screen: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		viewport.size = screen
		for right: bool in [false, true]:
			toolbar.set_dock_right(right)
			toolbar.open_category("roads")
			guide.set_build_dock_right(right)
			for step: Dictionary in GuidePanel.STEPS:
				guide._title.text = str(step.title)
				guide._text.text = str(step.text)
				for i: int in range(3):
					await process_frame
				var panel: Rect2 = guide._panel.get_global_rect()
				var rail: Rect2 = toolbar._root_box.get_global_rect()
				var inside: bool = not panel.intersects(rail) and panel.position.x >= UiTheme.SCREEN_EDGE - 1 and panel.position.y >= UiTheme.TOP_HEIGHT and panel.end.x <= screen.x - UiTheme.SCREEN_EDGE + 1 and panel.end.y <= screen.y - UiTheme.DESK_HEIGHT
				inside = inside and panel.encloses(guide._button.get_global_rect()) and panel.encloses(guide._text.get_global_rect())
				print("Guide ", screen, " right=", right, " ", step.title, ": ", panel, " fits ", inside)
				fits = fits and inside
	guide.free()
	toolbar.open_category("select")
	# Four approaches of four lanes each, real command bus road/junction.
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(4, 20), Vector2i(40, 20), "grand_boulevard")
	world.command_bus.place_road(Vector2i(20, 4), Vector2i(20, 40), "grand_boulevard")
	var lanes: LanePanel = LanePanel.new()
	viewport.add_child(lanes)
	lanes.setup(world)
	for screen: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		viewport.size = screen
		for right: bool in [false, true]:
			toolbar.set_dock_right(right)
			toolbar.open_tool("traffic", "Turning lanes")
			lanes.set_build_dock_right(right)
			lanes.show_junction(Vector2i(20, 20))
			for i: int in range(5):
				await process_frame
			var panel: Rect2 = lanes._panel.get_global_rect()
			var rail: Rect2 = toolbar._root_box.get_global_rect()
			var inside: bool = lanes._panel.visible and not panel.intersects(rail) and panel.position.x >= UiTheme.SCREEN_EDGE - 1 and panel.end.x <= screen.x - UiTheme.SCREEN_EDGE + 1 and panel.end.y <= screen.y - UiTheme.DESK_HEIGHT + 1
			inside = inside and panel.encloses(lanes._foot.get_global_rect()) and panel.encloses(lanes._scroll.get_global_rect()) and lanes._rows.get_child_count() == 4
			for row: Control in lanes._rows.get_children():
				inside = inside and row.get_child_count() == 5 and row.get_global_rect().end.x <= lanes._scroll.get_global_rect().end.x + 1
			print("Lane window ", screen, " right=", right, ": ", panel, " fits ", inside)
			fits = fits and inside
	lanes.free()
	toolbar.open_category("select")
	fits = await _check_side_windows(viewport, world, toolbar) and fits
	fits = await _check_long_reports(viewport, world, toolbar) and fits
	controller.free()
	# Exercise the actual Settings page at each effective logical viewport size.
	var settings: GameSettings = GameSettings.new()
	var menu: MainMenu = MainMenu.new()
	viewport.add_child(menu)
	menu.setup(settings)
	menu.show_start(true)
	menu._open("settings")
	for screen: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		var fit: float = minf(screen.x / 1280.0, screen.y / 720.0)
		for percent: int in [75, 100, 125]:
			var physical_scale: float = fit * GameSettings.interface_content_scale(Vector2(screen), percent)
			viewport.size = Vector2i(Vector2(screen) / physical_scale)
			for i: int in range(4):
				await process_frame
			var rect: Rect2 = menu._panel.get_global_rect()
			var inside: bool = rect.position.x >= 0 and rect.end.x <= viewport.size.x + 1 and rect.position.y >= 0 and rect.end.y <= viewport.size.y + 1
			inside = inside and absf(rect.get_center().x - viewport.size.x * 0.5) <= 2.0
			inside = inside and absf(rect.get_center().y - viewport.size.y * 0.5) <= 2.0
			for section: String in MainMenu.SETTINGS_SECTIONS:
				menu._settings_buttons[section].pressed.emit()
				for i: int in range(3):
					await process_frame
				var section_page: Control = menu._settings_pages[section]
				var tab: Control = menu._settings_buttons[section]
				inside = inside and section_page.visible and section_page.get_global_rect().end.x <= rect.end.x and tab.get_global_rect().end.y <= rect.end.y
			menu._settings_buttons["Interface"].pressed.emit()
			for i: int in range(3):
				await process_frame
			for name_part: String in ["Small", "Medium", "Big"]:
				var button: Button = menu.find_child("InterfaceSize" + name_part, true, false) as Button
				inside = inside and button.get_global_rect().position.x >= rect.position.x and button.get_global_rect().end.x <= rect.end.x and button.size.y >= 38.0
			print("Settings geometry ", screen, " ", percent, ": ", rect, " fits ", inside)
			fits = fits and inside
	print("Main screen geometry fits: ", fits)
	viewport.free()
	quit(0 if fits else 1)

## Use real Godot containers and actual panel open/close handlers, not mock rectangles.
func _check_side_windows(viewport: SubViewport, world: SimWorld, toolbar: BottomToolbar) -> bool:
	var keeper: WindowKeeper = WindowKeeper.new()
	viewport.add_child(keeper)
	var budget: BudgetPanel = BudgetPanel.new()
	viewport.add_child(budget)
	budget.setup(world)
	var graphs: GraphPanel = GraphPanel.new()
	viewport.add_child(graphs)
	graphs.setup(world)
	var cheats: CheatPanel = CheatPanel.new()
	viewport.add_child(cheats)
	cheats.setup(world, null, null)
	var map: CityMap = CityMap.new()
	viewport.add_child(map)
	map.setup(world, null)
	var advisers: AdvisorPanel = AdvisorPanel.new()
	viewport.add_child(advisers)
	advisers.setup(world)
	keeper.changed.connect(advisers.make_room_for)
	var notices: Notices = Notices.new()
	viewport.add_child(notices)
	notices.setup(world)
	keeper.changed.connect(notices.make_room_for)
	for panel: CanvasLayer in [budget, graphs, cheats]:
		keeper.watch(panel.call("get_window_control") as Control, Callable(panel, "close"), true)
	keeper.watch(map.get_window_control(), map.close)
	var fits: bool = true
	for screen: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		viewport.size = screen
		for right: bool in [false, true]:
			toolbar.set_dock_right(right)
			advisers.set_build_dock_right(right)
			keeper.set_build_dock_right(right)
			toolbar.open_category("roads")
			toolbar.fold_tray()
			notices.set_build_dock(right, false)
			notices.show_notice("Test warning", "A warning must remain readable when a report is open.", UiTheme.WARN)
			for panel: CanvasLayer in [budget, graphs, cheats]:
				panel.call("toggle_visible")
				for i: int in range(5):
					await process_frame
				var rect: Rect2 = (panel.call("get_window_control") as Control).get_global_rect()
				var rail: Rect2 = toolbar._dock_panel.get_global_rect()
				var chip: Rect2 = advisers._chip.get_global_rect()
				var inside: bool = not rect.intersects(rail) and not chip.intersects(rect) and not chip.intersects(rail) and Rect2(Vector2.ZERO, Vector2(screen)).encloses(rect) and rect.end.y <= screen.y - UiTheme.DESK_HEIGHT + 1.0
				inside = inside and (absf(rect.position.x - UiTheme.SCREEN_EDGE) < 5.0 if right else absf(rect.end.x - screen.x + UiTheme.SCREEN_EDGE) < 5.0)
				var notice_rect: Rect2 = notices._box.get_global_rect()
				var notice_fit: bool = not notices._box.visible or (not notice_rect.intersects(rect) and not notice_rect.intersects(rail) and not notice_rect.intersects(chip) and Rect2(Vector2.ZERO, Vector2(screen)).encloses(notice_rect))
				inside = inside and notice_fit
				if panel == graphs and screen == Vector2i(1280, 720):
					var card: Node = notices._box.get_child(0)
					var tween: Tween = card.get_meta("notice_tween") as Tween
					inside = inside and not notices._box.visible and not tween.is_running()
				print("Notice clear or safely waiting: ", notice_fit, " ", notice_rect, " visible=", notices._box.visible)
				print("Report ", panel.get_script().get_global_name(), " ", screen, " right=", right, ": ", rect, " chip ", chip, " fits ", inside)
				fits = fits and inside
				if panel == cheats:
					var close: Button = cheats.find_child("CloseCheats", true, false) as Button
					close.pressed.emit()
					fits = fits and not cheats.is_open()
				else:
					keeper.close_open()
			for i: int in range(3):
				await process_frame
			fits = fits and notices._box.visible
			toolbar.open_category("roads")
			notices.set_build_dock(right, true)
			map.set_build_dock(right, true)
			map.toggle_map()
			for i: int in range(5):
				await process_frame
			var map_rect: Rect2 = map._map_panel.get_global_rect()
			var dock: Rect2 = toolbar._root_box.get_global_rect()
			var inside: bool = not map_rect.intersects(dock) and Rect2(Vector2.ZERO, Vector2(screen)).encloses(map_rect)
			print("Map ", screen, " right=", right, ": ", map_rect, " drawer ", dock, " fits ", inside)
			fits = fits and inside
			var close_map: Button = map.find_child("CloseMap", true, false) as Button
			close_map.pressed.emit()
			fits = fits and not map.is_map_open() and not map._map_btn.button_pressed
			map.toggle_map()
			graphs.toggle_visible()
			fits = fits and not map.is_map_open() and graphs.is_open()
			keeper.close_open()
			fits = fits and not graphs.is_open()
			toolbar.fold_tray()
	for panel: Node in [keeper, budget, graphs, cheats, map, advisers, notices]:
		panel.free()
	return fits


## The former fixed-height scroll areas cut off the empty transit guide, line
## upgrades and trade bottlenecks even with hundreds of free screen pixels.
func _check_long_reports(viewport: SubViewport, world: SimWorld, toolbar: BottomToolbar) -> bool:
	var keeper: WindowKeeper = WindowKeeper.new()
	viewport.add_child(keeper)
	var transit: TransitPanel = TransitPanel.new()
	viewport.add_child(transit)
	transit.setup(world, toolbar)
	var tools: WorldTools = WorldTools.new()
	tools.setup(world, null)
	var districts: DistrictView = DistrictView.new()
	var weather: WeatherView = WeatherView.new()
	var panel: WorldPanel = WorldPanel.new()
	viewport.add_child(panel)
	panel.setup(world, tools, districts, weather)
	keeper.watch(transit.get_window_control(), transit.close, true)
	keeper.watch(panel.get_window_control(), panel.close, true)
	var fits: bool = true
	for with_line: bool in [false, true]:
		if with_line:
			world.funds = 5000000
			fits = world.command_bus.build_transit_line("bus", [Vector2i(8, 20), Vector2i(32, 20)]) and fits
		for screen: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
			viewport.size = screen
			for right: bool in [false, true]:
				toolbar.set_dock_right(right)
				keeper.set_build_dock_right(right)
				toolbar.open_category("transit")
				transit.toggle_visible()
				for i: int in range(8):
					await process_frame
				var rect: Rect2 = transit._panel.get_global_rect()
				var scroll: Rect2 = transit._scroll.get_global_rect()
				var content: Rect2 = transit._list.get_global_rect()
				var rail: Rect2 = toolbar._dock_panel.get_global_rect()
				var inside: bool = rect.end.y <= toolbar.menu_top() - UiTheme.SCREEN_EDGE + 1 and not rect.intersects(rail) and Rect2(Vector2.ZERO, Vector2(screen)).encloses(rect)
				inside = inside and rect.encloses(scroll) and content.end.x <= scroll.end.x + 1.0
				# At 1080p all current single-line controls, or all guidance
				# for an empty city, should fit without needless scrolling.
				if screen.y >= 1080:
					inside = inside and content.end.y <= scroll.end.y + 1.0
				print("Transit report line=", with_line, " ", screen, " right=", right, ": ", rect, " scroll ", scroll, " content ", content, " fits ", inside)
				fits = fits and inside
				keeper.close_open()
				panel.show_page("Trade")
				for i: int in range(5):
					await process_frame
				rect = panel._panel.get_global_rect()
				var trade_scroll: ScrollContainer = panel._tabs.get_tab_control(WorldPanel.TABS.find("Trade")) as ScrollContainer
				var trade: VBoxContainer = panel._tab_boxes["Trade"]
				inside = not rect.intersects(rail) and Rect2(Vector2.ZERO, Vector2(screen)).encloses(rect) and rect.end.y <= screen.y - UiTheme.DESK_HEIGHT - UiTheme.SCREEN_EDGE + 1
				inside = inside and rect.encloses(trade_scroll.get_global_rect()) and trade.get_global_rect().end.x <= trade_scroll.get_global_rect().end.x + 1
				print("Trade report ", screen, " right=", right, ": ", rect, " fits ", inside)
				fits = fits and inside
				keeper.close_open()
				toolbar.fold_tray()
	for node: Node in [keeper, transit, panel, tools, districts, weather]:
		node.free()
	return fits
