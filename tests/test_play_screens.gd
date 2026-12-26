class_name TestPlayScreens
extends RefCounted
## Build menu, guide, warnings, save list, hints next to the mouse, and the start spot on a new map.


static func run(assert_fn: Callable) -> void:
	_cards_fit_the_screen(assert_fn)
	_test_build_menu(assert_fn)
	_test_guide(assert_fn)
	_test_warnings(assert_fn)
	_test_start_menu(assert_fn)
	_test_save_list(assert_fn)
	_test_hints(assert_fn)
	_test_start_tile(assert_fn)
	assert_fn.call(UiTheme.money(-1234567) == "-$1,234,567" and UiTheme.date_text(13) == "Feb, Year 2", "Money and dates are easy to read")


static func _flat_world() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	return world


static func _test_build_menu(assert_fn: Callable) -> void:
	var world: SimWorld = _flat_world()
	var rig: CameraRig = CameraRig.new()
	var tc: ToolController = ToolController.new()
	tc.setup(world, rig)
	var bar: BottomToolbar = BottomToolbar.new()
	bar.setup(tc)
	bar.open_category("roads")
	assert_fn.call(tc.tool_state.mode == ToolState.Mode.ROAD and tc.tool_state.road_type == "street", "Opening a category picks its first tool")
	bar.open_tool("homes", "Apartments")
	assert_fn.call(tc.tool_state.zone_type == Zones.Type.RESIDENTIAL_LOW, "A locked tool can't be picked")
	world.milestones.unlock_all()
	bar.open_tool("homes", "Apartments")
	assert_fn.call(tc.tool_state.zone_type == Zones.Type.RESIDENTIAL_MEDIUM, "It can once it is unlocked")
	tc.put_tool_away()
	assert_fn.call(bar.get_open_category() == "select" and tc.tool_state.mode == ToolState.Mode.NONE, "Putting the tool away returns the menu to Select")
	var missing: Array[String] = []
	for items_v: Variant in BottomToolbar.ITEMS.values():
		for item: Dictionary in (items_v as Array):
			if item.has("service") and not world.utilities.has_def(str(item["service"])) and not world.services.has_def(str(item["service"])):
				missing.append(str(item["service"]))
	assert_fn.call(missing.is_empty(), "Every build card belongs to a real building (missing: %s)" % str(missing))
	bar.free()
	tc.free()
	rig.free()


static func _test_guide(assert_fn: Callable) -> void:
	var world: SimWorld = _flat_world()
	assert_fn.call(GuidePanel.first_open_step(world) == 0, "The guide starts with roads")
	world.command_bus.place_road(Vector2i(10, 10), Vector2i(30, 10), "street")
	world.command_bus.place_service(Vector2i(20, 20), "wind_turbine")
	assert_fn.call(GuidePanel.first_open_step(world) == 1, "A power plant away from the road doesn't count")
	world.command_bus.place_service(Vector2i(10, 9), "wind_turbine")
	assert_fn.call(GuidePanel.first_open_step(world) == 2, "A power plant beside the road does")
	world.command_bus.zone_area(Rect2i(11, 11, 12, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(24, 11, 6, 2), Zones.Type.INDUSTRIAL_LOW)
	world.command_bus.zone_area(Rect2i(12, 8, 6, 2), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.place_service(Vector2i(20, 9), "water_tower")
	assert_fn.call(GuidePanel.first_open_step(world) == 6, "Then homes, work, shops and water, and then it waits for people")
	# A second street of homes, as the guide asks when people keep coming.
	world.command_bus.place_road(Vector2i(10, 10), Vector2i(10, 16), "street")
	world.command_bus.place_road(Vector2i(10, 16), Vector2i(30, 16), "street")
	world.command_bus.zone_area(Rect2i(11, 14, 18, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(11, 17, 18, 2), Zones.Type.RESIDENTIAL_LOW)
	world.tick(30 * 24)
	assert_fn.call(world.demand_model.pop_total >= 60, "A town built by following the guide grows (%d people in 2 years)" % world.demand_model.pop_total)


static func _test_warnings(assert_fn: Callable) -> void:
	var world: SimWorld = _flat_world()
	assert_fn.call(Notices.find_warnings(world).is_empty(), "A new city has no warnings")
	world.funds = -10
	world.demand_model.pop_total = 400
	world.demand_model.worker_total = 200
	var ids: Array = Notices.find_warnings(world).map(func(w: Dictionary) -> String: return str(w["id"]))
	assert_fn.call(ids == ["debt", "jobs"], "Debt and missing jobs are reported, most urgent first (%s)" % str(ids))
	assert_fn.call(Notices.names_for(["zone_medium", "school", "police_station"]).has("Apartments"), "Goals list what they open in the build menu's words")


static func _test_start_menu(assert_fn: Callable) -> void:
	var menu := MainMenu.new()
	menu.city_name = func() -> String: return "Oakhaven"
	menu.city_snapshot = func() -> Dictionary: return {"population": 460, "year": 3}
	menu.show_start(true)
	var labels: Array[String] = []
	for child: Node in menu._body.find_children("*", "Label", true, false):
		labels.append((child as Label).text)
	assert_fn.call("Oakhaven" in labels and "460 people · Year 3" in labels, "Continue shows the actual city's name, population and year")
	var continued: Array[bool] = []
	menu.closed.connect(func() -> void: continued.append(true))
	for child: Node in menu._body.find_children("*", "Button", true, false):
		if (child as Button).text == "Continue":
			(child as Button).pressed.emit()
			break
	assert_fn.call(continued.size() == 1 and not menu.is_open(), "Continue returns to the city already open")
	assert_fn.call(MainMenu.save_kind({"path": "user://saves/town.auto.city", "is_auto": true}) == "Autosave" and MainMenu.save_kind({"path": SaveFiles.BEFORE_LOAD_DIR.path_join("town.city")}) == "Recovery copy", "Load distinguishes autosaves from recovery copies")
	menu.free()


static func _test_save_list(assert_fn: Callable) -> void:
	var dir: String = "user://test_saves"
	DirAccess.make_dir_recursive_absolute(dir)
	var world: SimWorld = _flat_world()
	world.city_name = "Oakhaven"
	SaveLoad.save_to_file(world, dir.path_join("Oakhaven.city"))
	var bad: FileAccess = FileAccess.open(dir.path_join("broken.city"), FileAccess.WRITE)
	bad.store_string("not a city")
	bad.close()
	var found: Array[Dictionary] = SaveFiles.list(dir)
	assert_fn.call(found.size() == 1 and str(found[0]["name"]) == "Oakhaven" and not bool(found[0]["is_auto"]), "The load list shows good saves and skips broken files")
	assert_fn.call(SaveFiles.path_for("a/b:c").get_file().is_valid_filename() and SaveFiles.path_for("autosave") != SaveFiles.AUTOSAVE, "Any city name gives a safe file name")
	SaveLoad.save_in_background(world, dir.path_join(SaveFiles.auto_path("Oakhaven").get_file()))
	SaveLoad.wait_for_write()
	var autos: Array[Dictionary] = SaveFiles.list(dir).filter(func(e: Dictionary) -> bool: return bool(e["is_auto"]))
	assert_fn.call(SaveLoad.last_write_ok and autos.size() == 1 and str(autos[0]["name"]) == "Oakhaven", "The automatic copy of a city is listed next to its save")
	assert_fn.call(SaveFiles.auto_path("Oakhaven") != SaveFiles.auto_path("Riverton") and SaveFiles.path_for("Oakhaven.auto") != SaveFiles.auto_path("Oakhaven"), "Two cities never share an automatic save")
	world.funds += 777
	SaveLoad.save_to_file(world, dir.path_join("Oakhaven.auto.city"))
	var newest: SimWorld = SaveFiles.load_newest(dir.path_join("Oakhaven.city"))
	assert_fn.call(newest != null and newest.funds == world.funds, "Going back to a city opens its newest copy")
	bad = FileAccess.open(dir.path_join("Oakhaven.auto.city"), FileAccess.WRITE)
	bad.store_string("not a city")
	bad.close()
	newest = SaveFiles.load_newest(dir.path_join("Oakhaven.city"))
	assert_fn.call(newest != null and newest.funds == world.funds - 777, "When one copy is damaged the other one opens")
	SaveLoad.save_in_background(world, "user://no_such_folder/x.city")
	SaveLoad.wait_for_write()
	assert_fn.call(not SaveLoad.last_write_ok, "An automatic save that fails is noticed")
	SaveLoad.last_write_ok = true
	for file_name: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file_name))
	DirAccess.remove_absolute(dir)


static func _test_hints(assert_fn: Callable) -> void:
	var world: SimWorld = _flat_world()
	world.command_bus.place_road(Vector2i(10, 10), Vector2i(30, 10), "street")
	var rig: CameraRig = CameraRig.new()
	var tc: ToolController = ToolController.new()
	tc.setup(world, rig)
	var seen: Array = ["", true]
	tc.preview_changed.connect(func(text: String, ok: bool) -> void:
		seen[0] = text
		seen[1] = ok)
	tc.tool_state.service_id = "wind_turbine"
	tc.tool_state.set_mode(ToolState.Mode.UTILITY)
	tc.tool_state.update_hover(Vector2i(20, 20))
	tc._refresh_highlight()
	assert_fn.call(bool(seen[1]) and str(seen[0]).contains("Not beside a road"), "The hint warns when a plant is not beside a road")
	tc.tool_state.update_hover(Vector2i(20, 10))
	tc._refresh_highlight()
	assert_fn.call(not bool(seen[1]) and not str(seen[0]).is_empty(), "A blocked spot turns red and says why (%s)" % str(seen[0]))
	tc.tool_state.set_mode(ToolState.Mode.ZONE)
	tc.tool_state.begin_drag(Vector2i(35, 35))
	tc.tool_state.update_hover(Vector2i(38, 38))
	tc._refresh_highlight()
	assert_fn.call(str(seen[0]).contains("No road here yet"), "Zoning far from any road says that the land waits for one")
	tc.free()
	rig.free()


static func _test_start_tile(assert_fn: Callable) -> void:
	for seed_val: int in [4242, 7, 99]:
		var world: SimWorld = SimWorld.new(seed_val, 128, 128)
		var t: Vector2i = world.terrain.find_start_tile()
		var wet: int = 0
		for y: int in range(-8, 9):
			for x: int in range(-8, 9):
				wet += 1 if world.terrain.is_water_tile(t.x + x, t.y + y) else 0
		assert_fn.call(wet == 0, "Map %d opens on dry building land" % seed_val)


## A normal laptop screen is 1280 units wide; the side buttons and the advisors take 208 of them and the frame 20 more.
static func _cards_fit_the_screen(assert_fn: Callable) -> void:
	var fits: bool = true
	for room: float in [1052.0, 1292.0, 1692.0]:
		for items_v: Variant in BottomToolbar.ITEMS.values():
			var count: int = (items_v as Array).size()
			if count == 0:
				continue
			var layout: Vector2 = BottomToolbar.card_layout(count, room)
			if layout.x * layout.y + (layout.x - 1.0) * BottomToolbar.CARD_GAP > room or ceili(float(count) / layout.x) > 3:
				fits = false
	assert_fn.call(fits, "Every build menu fits on the screen in at most three rows")
