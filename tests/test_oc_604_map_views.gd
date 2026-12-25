class_name TestV3_604MapViews
extends RefCounted
## V3-604: Map views for water pollution, sewage and rubbish.
## Verifies that the Water Pollution and Sewage map views work correctly.

static func run(assert_fn: Callable) -> void:
	_view_modes_exist(assert_fn)
	_water_pollution_colours(assert_fn)
	_sewage_colours(assert_fn)
	_help_topic(assert_fn)

static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	return world


static func _view_modes_exist(assert_fn: Callable) -> void:
	# V3-604: Water Pollution and Sewage view modes must exist in the enum
	assert_fn.call(InfoViewOverlay.ViewMode.SEWAGE != InfoViewOverlay.ViewMode.NONE, "V3-604: SEWAGE view mode exists")
	assert_fn.call(InfoViewOverlay.ViewMode.WATER_POLLUTION != InfoViewOverlay.ViewMode.NONE, "V3-604: WATER_POLLUTION view mode exists")
	assert_fn.call(InfoViewOverlay.ViewMode.SEWAGE != InfoViewOverlay.ViewMode.WATER_POLLUTION, "V3-604: SEWAGE and WATER_POLLUTION are different")


static func _water_pollution_colours(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var overlay: InfoViewOverlay = InfoViewOverlay.new()
	overlay.setup(world)

	# Place an oil well (pollutes water) and tick to let pollution spread
	world.command_bus.place_service(Vector2i(10, 10), "oil_well")
	world.tick(60)  # Let pollution spread

	# Water pollution view should return a colour, not crash
	var col: Color = overlay.color_for_mode(InfoViewOverlay.ViewMode.WATER_POLLUTION, world, 10, 10)
	assert_fn.call(col != Color(0, 0, 0, 0), "V3-604: Water pollution view returns a colour")
	assert_fn.call(col.a > 0.0, "V3-604: Water pollution colour has alpha")

	# Default (no pollution) should be green-ish
	var clean_col: Color = overlay.color_for_mode(InfoViewOverlay.ViewMode.WATER_POLLUTION, world, 30, 30)
	assert_fn.call(clean_col.g > clean_col.r, "V3-604: Clean water is greenish")

	world.free()


static func _sewage_colours(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var overlay: InfoViewOverlay = InfoViewOverlay.new()
	overlay.setup(world)

	# Provide power and water so homes can grow and produce sewage
	world.command_bus.place_service(Vector2i(8, 8), "coal_plant")
	world.command_bus.place_service(Vector2i(26, 8), "water_tower")
	world.command_bus.place_road(Vector2i(5, 8), Vector2i(30, 8), "street")
	world.command_bus.zone_area(Rect2i(6, 9, 4, 2), Zones.Type.RESIDENTIAL_LOW)
	world.tick(120)  # Let buildings grow and produce sewage

	var found_building: bool = false
	for x in range(6, 10):
		for y in range(9, 11):
			var bid: int = world.tile_to_building[y * world.width + x]
			if bid >= 0:
				var b: Dictionary = world.buildings.get(bid, {}) as Dictionary
				if int(b.get("water_use", 0)) > 0:
					found_building = true
					var col: Color = overlay.color_for_mode(InfoViewOverlay.ViewMode.SEWAGE, world, x, y)
					assert_fn.call(col != Color(0, 0, 0, 0), "V3-604: Sewage view returns a colour for sewage-producing building")
					break

	assert_fn.call(found_building, "V3-604: Found a building with water use")

	world.free()


static func _help_topic(assert_fn: Callable) -> void:
	# V3-604: Help topics exist for water pollution and sewage
	var topics: Array[Dictionary] = HelpTopics.TOPICS
	var found_sewage: bool = false
	var found_water_pollution: bool = false
	for t: Dictionary in topics:
		var text: String = str(t.get("text", ""))
		var title: String = str(t.get("title", ""))
		if text.contains("sewage") or text.contains("Sewage"):
			found_sewage = true
		if text.contains("water pollution") or text.contains("Water Pollution"):
			found_water_pollution = true
	assert_fn.call(found_sewage, "V3-604: Help topic for sewage exists")
	assert_fn.call(found_water_pollution, "V3-604: Help topic for water pollution exists")
