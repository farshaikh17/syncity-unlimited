class_name TestZoning
extends RefCounted
## Unit tests for zoning and lot subdivision ensuring lots are 1x1..4x4 and always touch a road.


static func run(assert_fn: Callable) -> void:
	_test_lots_touch_road_and_subdivide(assert_fn)
	_test_road_removal_clears_dependent_lots(assert_fn)
	_test_zoning_skips_roads_and_water(assert_fn)


static func _test_lots_touch_road_and_subdivide(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 2), Vector2i(10, 2), "street")
	# Paint 6 rows deep south of the road (y = 3..8); only rows 3..6 should form lots.
	world.command_bus.zone_area(Rect2i(2, 3, 8, 6), Zones.Type.RESIDENTIAL_LOW)

	assert_fn.call(not world.lot_subdivider.lots.is_empty(), "Zoning next to road creates subdivided lots")
	for lid_v: Variant in world.lot_subdivider.lots.keys():
		var lot: Dictionary = world.lot_subdivider.lots[lid_v] as Dictionary
		var sz: Vector2i = lot["size"] as Vector2i
		assert_fn.call(sz.x >= 1 and sz.x <= 4 and sz.y >= 1 and sz.y <= 4, "Lot size %s is within 1x1..4x4" % str(sz))
		assert_fn.call(world.lot_subdivider.lot_touches_road(lot, world.road_graph), "Lot %d touches a road" % int(lid_v))

	assert_fn.call(world.lot_subdivider.get_lot_at(4, 3).size() > 0, "Frontage tile (4,3) belongs to a lot")
	assert_fn.call(world.lot_subdivider.get_lot_at(4, 8).is_empty(), "Tile 6 rows deep (4,8) has no lot without road")


static func _test_road_removal_clears_dependent_lots(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(6, 5), "street")
	world.command_bus.zone_area(Rect2i(2, 6, 4, 2), Zones.Type.COMMERCIAL_MEDIUM)
	assert_fn.call(not world.lot_subdivider.lots.is_empty(), "Commercial lots formed next to road")
	world.command_bus.bulldoze(Rect2i(2, 5, 5, 1))
	assert_fn.call(world.lot_subdivider.lots.is_empty(), "Bulldozing adjacent road removes dependent lots")


static func _test_zoning_skips_roads_and_water(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(4, 4), Vector2i(4, 8), "street")
	world.command_bus.zone_area(Rect2i(4, 4, 2, 2), Zones.Type.INDUSTRIAL_HIGH)
	assert_fn.call(int(world.zone_layer.get_value(4, 4)) == Zones.Type.NONE, "Zoning does not overwrite road tile")
	assert_fn.call(int(world.zone_layer.get_value(5, 4)) == Zones.Type.INDUSTRIAL_HIGH, "Zoning paints non-road tile")
