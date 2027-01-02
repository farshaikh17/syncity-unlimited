class_name TestNewPlayerClarity
extends RefCounted
## Verification tests for T-025: power warnings/overlay, full toolbar buttons, road failure reasons, RCI scaling, milestone label.


static func run(assert_fn: Callable) -> void:
	_test_no_power_overlay_and_warning(assert_fn)
	_test_toolbar_has_all_required_buttons(assert_fn)
	_test_nothing_stays_locked(assert_fn)
	_test_road_failure_reasons(assert_fn)
	_test_rci_bar_scaling(assert_fn)
	_test_milestone_label_format(assert_fn)


static func _test_no_power_overlay_and_warning(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	var overlay: ZoneOverlay = ZoneOverlay.new()
	overlay.setup(world)
	var top_bar: TopBar = TopBar.new()
	top_bar.setup(world)

	world.command_bus.place_road(Vector2i(4, 10), Vector2i(12, 10), "street")
	world.command_bus.zone_area(Rect2i(5, 11, 4, 2), Zones.Type.RESIDENTIAL_LOW)
	assert_fn.call(world.count_unpowered_zoned_tiles() == 8, "Unpowered zoned tiles counted accurately (8)")
	assert_fn.call(overlay.is_tile_marked_no_power(5, 11), "ZoneOverlay marks unpowered zoned tile red")
	assert_fn.call(top_bar.get_power_warning_text().contains("beside a road"), "TopBar explains how to bring power to unpowered zones")

	world.command_bus.place_service(Vector2i(3, 11), "wind_turbine")
	world.command_bus.place_service(Vector2i(4, 11), "power_line")
	assert_fn.call(world.count_unpowered_zoned_tiles() == 0, "Connecting power clears unpowered tile count")
	assert_fn.call(not overlay.is_tile_marked_no_power(5, 11), "ZoneOverlay clears red mark once tile has power")
	assert_fn.call(top_bar.get_power_warning_text().is_empty(), "TopBar hides No Power warning once all zoned tiles are powered")

	overlay.free()
	top_bar.free()


static func _test_toolbar_has_all_required_buttons(assert_fn: Callable) -> void:
	var toolbar: BottomToolbar = BottomToolbar.new()
	var tc: ToolController = ToolController.new()
	toolbar.setup(tc)
	var expected: Array[String] = ["Small Homes", "Apartments", "Towers", "Shopping Centre", "Offices", "Factories", "Heavy Industry", "Gas Plant", "Wind Turbine", "Water Tower", "Water Pump", "Police", "Clinic"]
	var missing: Array[String] = []
	for lbl: String in expected:
		if not toolbar.has_button_label(lbl):
			missing.append(lbl)
	assert_fn.call(missing.is_empty(), "Toolbar exposes all missing build buttons (missing: %s)" % str(missing))
	toolbar.free()
	tc.free()


## Every card opens at some size of city. Traffic lights and stop signs once had no size to open at, so they never did.
static func _test_nothing_stays_locked(assert_fn: Callable) -> void:
	var toolbar: BottomToolbar = BottomToolbar.new()
	var tc: ToolController = ToolController.new()
	tc.sim_world = SimWorld.new(42, 16, 16)
	toolbar.setup(tc)
	var stuck: Array[String] = []
	for tray_v: Variant in BottomToolbar.ITEMS.values():
		for item: Dictionary in tray_v as Array:
			if toolbar._lock_reason(item) == "Locked":
				stuck.append(str(item["label"]))
	assert_fn.call(stuck.is_empty(), "Every build card says when it opens (stuck: %s)" % str(stuck))
	toolbar.free()
	tc.free()


static func _test_road_failure_reasons(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 32, 32)
	world.terrain.heights.fill(2.0)
	var top_bar: TopBar = TopBar.new()
	top_bar.setup(world)

	# Locked
	world.funds = 50000
	var ok_locked: bool = world.command_bus.place_road(Vector2i(4, 4), Vector2i(6, 4), "avenue")
	assert_fn.call(ok_locked and not top_bar.get_status_message().contains("Locked"), "An avenue needs no unlocking (%s)" % top_bar.get_status_message())

	# Water
	world.terrain.set_corner_height(10, 10, -5.0)
	world.terrain.set_corner_height(11, 10, -5.0)
	world.terrain.set_corner_height(10, 11, -5.0)
	world.terrain.set_corner_height(11, 11, -5.0)
	var ok_water: bool = world.command_bus.place_road(Vector2i(9, 10), Vector2i(11, 10), "street")
	assert_fn.call(not ok_water and top_bar.get_status_message().contains("water"), "Water road failure reports reason (%s)" % top_bar.get_status_message())

	# Slope
	world.terrain.set_corner_height(20, 20, 15.0)
	var ok_slope: bool = world.command_bus.place_road(Vector2i(19, 20), Vector2i(21, 20), "street")
	assert_fn.call(not ok_slope and top_bar.get_status_message().contains("steep"), "Steep slope road failure reports reason (%s)" % top_bar.get_status_message())

	# Cost
	world.funds = 5
	var ok_cost: bool = world.command_bus.place_road(Vector2i(4, 14), Vector2i(8, 14), "street")
	assert_fn.call(not ok_cost and top_bar.get_status_message().contains("Not enough funds"), "Insufficient funds road failure reports reason (%s)" % top_bar.get_status_message())

	top_bar.free()


static func _test_rci_bar_scaling(assert_fn: Callable) -> void:
	var dm: DemandModel = DemandModel.new(9.0)
	var tuning: Dictionary = Tuning.load_from_file()
	dm.recompute({}, tuning) # pop=0 -> raw_r=+200, raw_i=+150
	assert_fn.call(dm.bar_r >= 0.7, "R bar visibly responds to +200 starter demand (%.2f)" % dm.bar_r)
	assert_fn.call(dm.bar_i >= 0.5, "I bar visibly responds to +150 starter demand (%.2f)" % dm.bar_i)
	assert_fn.call(absf(dm.bar_c) < 0.05, "C bar stays centered at 0 demand (%.2f)" % dm.bar_c)


static func _test_milestone_label_format(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(11, 32, 32)
	var top_bar: TopBar = TopBar.new()
	top_bar.setup(world)
	assert_fn.call(top_bar.get_milestone_text() == "Next: Small Village at 60", "Milestone label reads Next target (%s)" % top_bar.get_milestone_text())
	world.milestones.evaluate(15000)
	world.demand_model.pop_total = 15000
	top_bar.refresh()
	assert_fn.call(top_bar.get_milestone_text() == "World City (Max)", "Milestone label handles max rank (%s)" % top_bar.get_milestone_text())
	top_bar.free()
