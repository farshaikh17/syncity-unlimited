extends RefCounted
## The new dock must change presentation, not the placement tool catalogue.


static func run(check: Callable) -> void:
	var controller: ToolController = ToolController.new()
	controller.sim_world = SimWorld.new(42, 16, 16)
	controller.sim_world.options.beginner = false
	var toolbar: BottomToolbar = BottomToolbar.new()
	toolbar.setup(controller)
	toolbar.open_category("roads")
	var state: ToolState = controller.tool_state
	var selected: String = state.road_type
	check.call(toolbar._root_box.get_child(0) == toolbar._dock_panel and toolbar._root_box.anchor_left == 0.0,
		"The rail starts on the left, next to the open drawer")
	var changes: Array[bool] = []
	toolbar.dock_side_changed.connect(func(right: bool) -> void: changes.append(right))
	toolbar._dock_button_side.pressed.emit()
	check.call(toolbar._root_box.get_child(1) == toolbar._dock_panel and toolbar._root_box.anchor_right == 1.0 and changes == [true],
		"Dock right mirrors the actual rail and drawer and emits the preference")
	check.call(state.mode == ToolState.Mode.ROAD and state.road_type == selected and toolbar._tray.visible,
		"Mirroring preserves the active road and open drawer")
	toolbar._dock_button_side.pressed.emit()
	check.call(toolbar._root_box.anchor_left == 0.0 and changes == [true, false],
		"The same control returns the rail to the left")
	check.call(toolbar._tray_row.columns == 1 and toolbar._card_scroll.follow_focus,
		"Cards are arranged as one keyboard-scrollable column")
	var keys: bool = true
	for btn: Button in toolbar._category_buttons.values():
		keys = keys and btn.focus_mode == Control.FOCUS_ALL
	for btn: Button in toolbar._cards.keys():
		keys = keys and btn.focus_mode == Control.FOCUS_ALL
	check.call(keys, "Rail and drawer tools are reachable by keyboard")
	toolbar.fold_tray()
	check.call(not toolbar._tray.visible and toolbar._root_box.offset_right - toolbar._root_box.offset_left == float(UiTheme.metrics_for_window()["rail_width"]),
		"Closing the drawer leaves only the side rail")
	toolbar.press_category("roads")
	check.call(toolbar._tray.visible and state.road_type == selected, "The rail restores the drawer without replacing the active tool")
	controller.sim_world.milestones.unlock_all()
	toolbar.open_tool("roads", "Boulevard")
	check.call(state.mode == ToolState.Mode.ROAD and state.road_type == "boulevard" and not state.one_way, "Six-lane drawer row uses the existing boulevard tool")
	toolbar.open_tool("roads", "One-way Road")
	check.call(state.road_type == "road" and state.one_way and state.road_level == "ground", "One-way drawer row sets the existing one-way placement flag")
	toolbar.open_tool("roads", "Bridge")
	check.call(state.road_type == "road" and not state.one_way and state.road_level == "bridge", "Bridge drawer row uses the existing bridge placement level")
	toolbar.open_tool("roads", "Tunnel")
	check.call(state.road_level == "tunnel", "Tunnel drawer row uses the existing tunnel placement level")
	toolbar.open_tool("roads", "Road")
	check.call(state.road_level == "auto" and not state.one_way, "A normal road restores automatic bridge detection and two-way placement")
	# Both junction-control tools must be on the first page of the same drawer.
	toolbar.open_category("roads")
	var controls: Button = toolbar._subtab_buttons["traffic"]
	check.call(controls.text == "Traffic controls", "Roads names the junction-control section clearly")
	controls.pressed.emit()
	check.call(toolbar.get_open_category() == "traffic" and toolbar._page == 0, "Roads opens Traffic controls without paging")
	var signs: Dictionary = {"junction_lights": "lights", "junction_stop": "stop"}
	for btn: Button in toolbar._cards:
		var item: Dictionary = toolbar._cards[btn]
		var id: String = str(item.get("tool", ""))
		if signs.has(id):
			check.call(btn.visible and not btn.disabled, "First Traffic controls page offers " + str(item["label"]))
			btn.pressed.emit()
			check.call(state.mode == ToolState.Mode.JUNCTION and state.junction_control == signs[id], "Selecting " + str(item["label"]) + " arms the correct junction action")
			signs.erase(id)
	check.call(signs.is_empty(), "Both signs and signals are available together")
	var world: SimWorld = controller.sim_world
	world.terrain.heights.fill(12.0)
	world.funds = 100000
	world.command_bus.place_road(Vector2i(2, 8), Vector2i(13, 8), "street")
	world.command_bus.place_road(Vector2i(8, 2), Vector2i(8, 13), "street")
	var offers: Array[Dictionary] = RoadActions.offers(world, Vector2i(8, 8))
	var ids: Array[String] = []
	for offer: Dictionary in offers:
		ids.append(str(offer["id"]))
	check.call(ids.has("control:lights") and ids.has("control:stop") and absi(ids.find("control:lights") - ids.find("control:stop")) == 1,
		"The clicked junction also offers both adjacent controls")
	var all_pictured: bool = true
	for cat: String in BottomToolbar.ITEMS.keys():
		toolbar.open_category(cat)
		for btn: Button in toolbar._cards:
			var pic: CardPicture = btn.get_child(0).get_child(0) as CardPicture
			all_pictured = all_pictured and pic.has_picture()
	check.call(all_pictured, "Every catalogue row resolves to an existing model image or explicit tool illustration")
	var mesh_icons: bool = true
	for id: String in ["street", "road", "avenue", "boulevard", "grand_boulevard", "highway", "expressway", "one_way", "bridge", "tunnel", "roundabout", "ramp", "interchange", "cloverleaf", "trumpet", "footbridge", "flyover"]:
		var asset: String = "res://assets/cards/" + id + ".png"
		var icon: Image = Image.load_from_file(asset)
		mesh_icons = mesh_icons and ResourceLoader.exists(asset) and icon != null and icon.get_size() == Vector2i(256, 152) and icon.get_used_rect().get_area() > 100
	check.call(mesh_icons, "Road and bridge tool rows use nonempty renderings of the actual game mesh")
	var path: String = "user://test-build-dock-settings.json"
	var settings: GameSettings = GameSettings.new()
	settings.build_dock_right = true
	var wrote: bool = settings.save_to_file(path)
	var loaded: GameSettings = GameSettings.new()
	check.call(wrote and loaded.load_from_file(path) and loaded.build_dock_right, "Right docking survives a settings reload")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string('{"graphics_version":2,"quality_preset":1}')
		file.close()
	check.call(loaded.load_from_file(path) and not loaded.build_dock_right, "Old settings default safely to the left dock")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var advisers: AdvisorPanel = AdvisorPanel.new()
	advisers.setup(controller.sim_world)
	advisers.set_build_dock_right(false)
	check.call(advisers._chip.anchor_right == 1.0 and advisers._chip.offset_right == -UiTheme.SCREEN_EDGE and advisers._panel.anchor_right == 1.0,
		"Adviser chip and panel sit opposite the left build drawer")
	advisers.set_build_dock_right(true)
	check.call(advisers._chip.anchor_left == 0.0 and advisers._chip.offset_left == UiTheme.SCREEN_EDGE and advisers._panel.anchor_left == 0.0,
		"Adviser chip and panel follow the opposite side when the build drawer moves")
	advisers.free()
	toolbar.free()
	controller.free()
