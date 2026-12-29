class_name TestFault4ZoningThreeTiles
extends RefCounted
## Tests Fault 4: zoning 3 low density tiles builds on all that can build; if one cannot, the game says why.


static func run(assert_fn: Callable) -> void:
	_test_three_tiles_along_road_all_build(assert_fn)
	_test_three_tiles_perpendicular_yard_explains_why(assert_fn)
	_test_unpowered_tile_explains_why(assert_fn)


static func _test_three_tiles_along_road_all_build(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(10, 4), "street")
	# Power reaching the road
	world.command_bus.place_service(Vector2i(2, 3), "wind_turbine")

	# Zone 3 low-density residential tiles in a line along the road (x=5, 6, 7 at y=5)
	world.command_bus.zone_area(Rect2i(5, 5, 3, 1), Zones.Type.RESIDENTIAL_LOW)

	# Verify all 3 tiles are formed into separate 1x1 lots rather than a 2x1 lot + 1x1 lot
	for x: int in range(5, 8):
		var lot: Dictionary = world.lot_subdivider.get_lot_at(x, 5)
		assert_fn.call(not lot.is_empty(), "Tile (%d, 5) belongs to a lot" % x)
		var sz: Vector2i = lot.get("size", Vector2i.ZERO) as Vector2i
		assert_fn.call(sz == Vector2i(1, 1), "Tile (%d, 5) lot is 1x1 square (%s)" % [x, str(sz)])

	# Step one month of growth
	world.tick(30)
	GrowthSystem.step_month(world)

	# Verify all 3 tiles that can build have built
	var built_count: int = 0
	for x: int in range(5, 8):
		if not world.get_building_at(x, 5).is_empty():
			built_count += 1
	assert_fn.call(built_count == 3, "Zoning 3 low density tiles along road builds on all 3 (built %d of 3)" % built_count)


static func _test_three_tiles_perpendicular_yard_explains_why(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(10, 4), "street")
	world.command_bus.place_service(Vector2i(2, 3), "wind_turbine")

	# Zone 3 tiles perpendicular to road: (5, 5), (5, 6), (5, 7)
	world.command_bus.zone_area(Rect2i(5, 5, 1, 3), Zones.Type.RESIDENTIAL_LOW)

	# (5, 5) touches road -> 1x1 lot
	var front_lot: Dictionary = world.lot_subdivider.get_lot_at(5, 5)
	assert_fn.call(not front_lot.is_empty(), "Frontage tile (5, 5) has a lot")

	# (5, 6) and (5, 7) are yards behind the plot
	var yard_owner_6: Dictionary = world.lot_subdivider.yard_owner(5, 6)
	assert_fn.call(not yard_owner_6.is_empty(), "Tile (5, 6) is a yard for the front plot")

	# Query the yard tile: game must explain why it cannot build
	var q6: Dictionary = Query.at(world, Vector2i(5, 6))
	var verdict6: String = str(q6["verdict"])
	assert_fn.call(verdict6.contains("yard") and (verdict6.contains("road") or verdict6.contains("street")),
		"Yard tile (5, 6) query explains why it cannot build (%s)" % verdict6)
	assert_fn.call(not bool(q6.get("verdict_ok", false)), "Yard tile verdict_ok is false")

	# Step one month: front tile builds
	world.tick(30)
	GrowthSystem.step_month(world)
	assert_fn.call(not world.get_building_at(5, 5).is_empty(), "Front tile (5, 5) built successfully")
	assert_fn.call(world.get_building_at(5, 6).is_empty(), "Yard tile (5, 6) did not build")


static func _test_unpowered_tile_explains_why(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	# Road with no power connection
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(10, 4), "street")
	world.command_bus.zone_area(Rect2i(5, 5, 3, 1), Zones.Type.RESIDENTIAL_LOW)

	# Query an unpowered tile: must explain power is missing
	var q: Dictionary = Query.at(world, Vector2i(5, 5))
	var verdict: String = str(q["verdict"])
	assert_fn.call(verdict.contains("power") or verdict.contains("Power"),
		"Unpowered tile explains power is missing (%s)" % verdict)
	assert_fn.call(not bool(q.get("verdict_ok", false)), "Unpowered tile verdict_ok is false")
