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

	_check_drag_quotes(assert_fn)


static func _check_drag_quotes(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(22, 48, 48)
	world.terrain.heights.fill(3.0)
	world.milestones.unlock_all()
	world.options.small_streets = true
	world.funds = 100000
	world.command_bus.place_road(Vector2i(5, 9), Vector2i(35, 9), "street")
	var tool: ToolController = ToolController.new()
	tool.setup(world, null)
	var area: Rect2i = Rect2i(10, 10, 15, 12)
	var first: Vector2i = area.position
	var last: Vector2i = area.end - Vector2i.ONE
	var tiles: Array[Vector2i] = []
	for y: int in range(first.y, area.end.y):
		for x: int in range(first.x, area.end.x):
			tiles.append(Vector2i(x, y))
	tool.tool_state.set_mode(ToolState.Mode.ZONE)
	tool.tool_state.zone_type = Zones.Type.RESIDENTIAL_LOW
	tool.tool_state.begin_drag(first)
	tool.tool_state.update_hover(last)
	var expected: int = ZoneStreets.cost_of(world, ZoneStreets.plan(world, area, Zones.Type.RESIDENTIAL_LOW))
	world.funds = expected - 1
	var quote: String = tool._describe_preview(tiles)
	check.call(expected > 0 and quote.contains("Zone cost: " + UiTheme.money(expected)) and quote.contains("Not enough money") and not tool._preview_ok, "Paid grid drag quotes exact cost and sets the red state one dollar short")
	check.call(not world.command_bus.zone_area(area, Zones.Type.RESIDENTIAL_LOW, true), "The quoted unaffordable grid is rejected by the actual command")
	world.funds = expected
	quote = tool._describe_preview(tiles)
	check.call(tool._preview_ok and not quote.contains("Not enough money"), "Exact funding clears the red zone state")
	tool._streets_off = true
	world.funds = 0
	quote = tool._describe_preview(tiles)
	check.call(tool._preview_ok and quote.contains("Zone cost: $0") and tool._zone_street_tiles.is_empty(), "Shift zoning is free and quotes no streets at zero funds")
	tool._streets_off = false
	world.funds = expected
	check.call(world.command_bus.zone_area(area, Zones.Type.RESIDENTIAL_LOW, true) and world.funds == 0, "The exact preview budget pays for the actual grid")
	quote = tool._describe_preview(tiles)
	check.call(quote.contains("Zone cost: $0") and tool._preview_ok, "Re-zoning has zero cost")
	tool.tool_state.cancel_drag()
	tool.tool_state.set_mode(ToolState.Mode.ROAD)
	tool.tool_state.road_level = "ground"
	tool.tool_state.road_type = "street"
	var road: Array[Vector2i] = [Vector2i(4, 30), Vector2i(5, 30), Vector2i(6, 30), Vector2i(7, 30)]
	tool.tool_state.begin_drag(road[0])
	tool.tool_state.update_hover(road.back())
	var price: int = int(RoadBuilder.check(world, road, "street", RoadGraph.LEVEL_GROUND)["cost"])
	world.funds = price - 1
	quote = tool._describe_preview(road)
	check.call(price > 0 and quote.contains("Build cost: " + UiTheme.money(price)) and quote.contains("Not enough money") and not tool._preview_ok, "Road drag shows the actual quote and red state when short")
	world.funds = price
	quote = tool._describe_preview(road)
	check.call(tool._preview_ok and world.command_bus.place_road(road[0], road.back(), "street") and world.funds == 0, "Road quote matches the actual charged amount")
	tool.free()
