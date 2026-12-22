class_name TestZoneStreets
extends RefCounted
## Large new zones get small streets inside, so the land in the middle is used too.


static func run(assert_fn: Callable) -> void:
	for road_side: int in range(4):
		_test_block(assert_fn, Vector2i(20, 20), road_side, Zones.Type.RESIDENTIAL_LOW)
	_test_block(assert_fn, Vector2i(30, 13), 1, Zones.Type.COMMERCIAL_LOW)
	_test_block(assert_fn, Vector2i(24, 24), 0, Zones.Type.INDUSTRIAL_LOW)
	_test_sizes(assert_fn)
	_test_stub_road_is_joined(assert_fn)
	_test_left_alone(assert_fn)
	_test_money_and_water(assert_fn)


static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	return world


static func _test_block(assert_fn: Callable, size: Vector2i, road_side: int, zone: int) -> void:
	var world: SimWorld = _world()
	var rect: Rect2i = Rect2i(Vector2i(10, 10), size)
	match road_side:
		0: world.command_bus.place_road(Vector2i(8, rect.end.y), Vector2i(rect.end.x + 4, rect.end.y), "street")
		1: world.command_bus.place_road(Vector2i(8, 9), Vector2i(rect.end.x + 4, 9), "street")
		2: world.command_bus.place_road(Vector2i(9, 8), Vector2i(9, rect.end.y + 4), "street")
		3: world.command_bus.place_road(Vector2i(rect.end.x, 8), Vector2i(rect.end.x, rect.end.y + 4), "street")
	var lines: Array[Array] = ZoneStreets.plan(world, rect, zone)
	var cost: int = ZoneStreets.cost_of(world, lines)
	var before: int = world.funds
	assert_fn.call(world.command_bus.zone_area(rect, zone, true), "Zone of %s with streets is accepted" % str(size))
	assert_fn.call(before - world.funds == cost and cost > 0, "The streets cost what the hint says (%d)" % cost)
	world.command_bus.place_service(Vector2i(10, 7) if road_side == 1 else (Vector2i(7, 10) if road_side == 2 else rect.end + Vector2i(2, 2)), "wind_turbine")
	var streets: int = 0
	var in_lot: int = 0
	var powered: int = 0
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if world.road_graph.has_road(Vector2i(x, y)):
				streets += 1
				continue
			if world.lot_subdivider.tile_to_lot[y * world.width + x] >= 0:
				in_lot += 1
			if world.lot_has_power(Vector2i(x, y)):
				powered += 1
	var land: int = rect.get_area() - streets
	assert_fn.call(in_lot >= land * 95 / 100, "Road side %d, %s: nearly all land has a plot (%d of %d)" % [road_side, str(size), in_lot, land])
	assert_fn.call(powered == land, "Road side %d, %s: the new streets are joined to the road" % [road_side, str(size)])
	assert_fn.call(streets * 100 < rect.get_area() * 35, "Streets take under 35%% of the land (%d of %d)" % [streets, rect.get_area()])


static func _test_sizes(assert_fn: Callable) -> void:
	for w: int in range(3, 31):
		for h: int in [3, 5, 8, 12, 17]:
			var world: SimWorld = _world()
			world.command_bus.place_road(Vector2i(5, 9), Vector2i(45, 9), "street")
			var rect: Rect2i = Rect2i(10, 10, w, h)
			world.command_bus.zone_area(rect, Zones.Type.RESIDENTIAL_LOW, true)
			var left: int = 0
			for y: int in range(rect.position.y, rect.end.y):
				for x: int in range(rect.position.x, rect.end.x):
					if world.lot_subdivider.tile_to_lot[y * world.width + x] < 0 and not world.road_graph.has_road(Vector2i(x, y)):
						left += 1
			if left * 10 > rect.get_area():
				assert_fn.call(false, "Zone %d x %d leaves %d tiles without a plot" % [w, h, left])
				return
	assert_fn.call(true, "Every zone size from 3 x 3 to 30 x 17 is used almost fully")


static func _test_stub_road_is_joined(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_road(Vector2i(17, 2), Vector2i(17, 9), "street")
	world.command_bus.place_service(Vector2i(18, 3), "wind_turbine")
	world.command_bus.zone_area(Rect2i(10, 10, 20, 14), Zones.Type.RESIDENTIAL_LOW, true)
	assert_fn.call(world.lot_has_power(Vector2i(28, 22)), "A road that only touches the zone at one spot is linked to its streets")


static func _test_left_alone(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_road(Vector2i(8, 9), Vector2i(40, 9), "street")
	assert_fn.call(ZoneStreets.plan(world, Rect2i(10, 10, 20, 2), Zones.Type.RESIDENTIAL_LOW).is_empty(), "A narrow strip beside a road needs no streets")
	assert_fn.call(ZoneStreets.plan(world, Rect2i(10, 10, 20, 20), Zones.Type.NONE).is_empty(), "Removing zones builds nothing")
	var roads: int = world.road_graph.road_tiles.size()
	world.command_bus.zone_area(Rect2i(10, 10, 20, 20), Zones.Type.RESIDENTIAL_LOW)
	assert_fn.call(world.road_graph.road_tiles.size() == roads, "Without asking for streets none are built")
	assert_fn.call(ZoneStreets.plan(world, Rect2i(10, 10, 20, 20), Zones.Type.RESIDENTIAL_MEDIUM).is_empty(), "Changing a zone that exists adds no streets")


static func _test_money_and_water(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_road(Vector2i(8, 9), Vector2i(40, 9), "street")
	world.funds = 5
	assert_fn.call(not world.command_bus.zone_area(Rect2i(10, 10, 20, 20), Zones.Type.RESIDENTIAL_LOW, true), "Too little money for the streets stops the zone")
	assert_fn.call(world.funds == 5 and int(world.zone_layer.get_value(12, 12)) == Zones.Type.NONE, "Nothing is spent or zoned then")
	world.funds = 100000
	for y: int in range(14, 18):
		for x: int in range(14, 20):
			world.terrain.heights[y * (world.terrain.width + 1) + x] = -8.0
	world.command_bus.zone_area(Rect2i(10, 10, 20, 20), Zones.Type.RESIDENTIAL_LOW, true)
	var wet: int = 0
	for t: Vector2i in world.road_graph.road_tiles:
		if world.terrain.is_water_tile(t.x, t.y):
			wet += 1
	assert_fn.call(wet == 0, "No street is laid on water")
