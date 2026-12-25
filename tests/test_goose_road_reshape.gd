extends RefCounted


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(18, 48, 48)
	world.terrain.heights.fill(3.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	var bus: CommandBus = world.command_bus
	var graph: RoadGraph = world.road_graph
	var avenue: Vector2i = Vector2i(13, 12)
	var junction: Vector2i = Vector2i(20, 12)
	bus.place_road(Vector2i(5, 12), Vector2i(33, 12), "avenue")
	bus.place_road(Vector2i(20, 4), Vector2i(20, 18), "street")
	var plan: Dictionary = RoadReshape.plan(graph, avenue, avenue, "parking")
	var tiles: Array[Vector2i] = plan["tiles"]
	assert_fn.call(tiles.has(avenue), "Reshape preview includes the selected avenue")
	assert_fn.call(not tiles.has(junction), "Reshape preview keeps the crossing clear")
	assert_fn.call(int(plan["cost"]) == tiles.size() * 20, "Parking preview prices each changed tile at $20")

	var funds: int = world.funds
	var middle: Dictionary = graph.extras.middle.duplicate()
	assert_fn.call(not bus.reshape_road(avenue, avenue, "water"), "An unknown middle use is rejected")
	assert_fn.call(graph.extras.middle == middle and world.funds == funds, "Invalid middle uses leave both the road and funds alone")
	world.funds = int(plan["cost"]) - 1
	assert_fn.call(not bus.reshape_road(avenue, avenue, "parking") and graph.extras.middle == middle, "A shortfall of one dollar leaves every tile untouched")

	world.funds = int(plan["cost"])
	assert_fn.call(bus.reshape_road(avenue, avenue, "parking") and world.funds == 0, "Reshape works with exactly the quoted money")
	assert_fn.call(graph.extras.middle.get(avenue) == "parking" and not graph.extras.middle.has(junction), "Only the planned tiles receive the parking strip")
	var same_plan: Dictionary = RoadReshape.plan(graph, avenue, avenue, "parking")
	assert_fn.call(int(same_plan["cost"]) == 0 and (same_plan["tiles"] as Array).is_empty(), "Repeating a finished strip has no tiles to charge")
	assert_fn.call(bus.reshape_road(avenue, avenue, "open") and graph.extras.middle == middle, "Restoring the lanes needs no cash and removes the strip")
