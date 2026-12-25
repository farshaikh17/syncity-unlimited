extends RefCounted


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(22, 48, 48)
	world.terrain.heights.fill(3.0)
	world.milestones.enforce_unlocks = false
	var bus: CommandBus = world.command_bus
	var area: Rect2i = Rect2i(20, 19, 18, 15)
	var zone: int = Zones.Type.RESIDENTIAL_LOW
	assert_fn.call(ZoneStreets.plan(world, area, zone).is_empty(), "An isolated new block has no street preview")
	assert_fn.call(bus.zone_area(area, zone, true, true), "The isolated block can still be zoned with turned streets")
	assert_fn.call(world.wide.waiting_zones.size() == 1 and world.road_graph.road_tiles.is_empty(), "The turned grid waits for a connection before building")
	world.funds = 150
	assert_fn.call(bus.place_road(Vector2i(5, 25), Vector2i(19, 25), "street") and world.funds == 0, "The approach road can be funded on its own")
	assert_fn.call(world.wide.waiting_zones.size() == 1 and world.road_graph.road_tiles.size() == 15, "An unfunded grid stays in the queue without partially building")
	var expected: Array[Array] = ZoneStreets.plan(world, area, zone, true, true)
	var tiles: Dictionary = ZoneStreets.tiles_of(expected)
	var cost: int = ZoneStreets.cost_of(world, expected)
	assert_fn.call(tiles.size() > 15 and cost == tiles.size() * 10, "The waiting quote charges every unique street tile once")
	world.funds = cost - 1
	ZoneStreets.serve_waiting(world)
	assert_fn.call(world.funds == cost - 1 and world.wide.waiting_zones.size() == 1, "One dollar below the quote still leaves the full grid waiting")
	world.funds = cost
	ZoneStreets.serve_waiting(world)
	assert_fn.call(world.funds == 0 and world.wide.waiting_zones.is_empty(), "The precise budget funds and removes the waiting grid")
	var actual: Dictionary = {}
	for tile: Vector2i in world.road_graph.road_tiles.keys():
		if area.has_point(tile):
			actual[tile] = true
	assert_fn.call(actual == tiles, "The completed block builds the original turned preview")
