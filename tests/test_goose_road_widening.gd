extends RefCounted


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(19, 48, 48)
	world.terrain.heights.fill(3.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	var graph: RoadGraph = world.road_graph
	var hot: Vector2i = Vector2i(14, 10)
	var warm: Vector2i = Vector2i(14, 16)
	var quiet: Vector2i = Vector2i(14, 22)
	for y: int in [10, 16, 22]:
		world.command_bus.place_road(Vector2i(6, y), Vector2i(26, y), "street")
	var hot_id: int = graph.get_edge_for_tile(hot)
	var warm_id: int = graph.get_edge_for_tile(warm)
	var quiet_id: int = graph.get_edge_for_tile(quiet)
	world.traffic.edge_volumes[hot_id] = 950.0
	world.traffic.edge_volumes[warm_id] = 850.0
	world.traffic.edge_volumes[quiet_id] = 530.0
	var funds: int = world.funds
	var all: Dictionary = RoadWidening.plan(world, funds)
	var single_cost: int = 21 * int(graph.get_road_def("road")["cost"])
	assert_fn.call(int(all["roads"]) == 2 and int(all["cost"]) == 2 * single_cost, "Two equal-length full streets are each priced as 21 road tiles")
	assert_fn.call(not (all["tiles"] as Dictionary).has(quiet), "A street below the widening threshold stays out of the quote")
	assert_fn.call(world.funds == funds and graph.get_road_type(hot) == "street", "Getting the quote changes neither funds nor road type")
	var short: Dictionary = RoadWidening.plan(world, single_cost - 1)
	assert_fn.call(int(short["roads"]) == 0 and int(short["left"]) == 2, "A one-dollar shortfall leaves both complete roads pending")
	var single: Dictionary = RoadWidening.plan(world, single_cost)
	assert_fn.call(int(single["roads"]) == 1 and int(single["left"]) == 1, "An exact single-road budget buys one road and leaves one pending")
	assert_fn.call((single["tiles"] as Dictionary).get(hot) == "road" and not (single["tiles"] as Dictionary).has(warm), "The larger traffic ratio gets the one affordable upgrade")

	world.funds = single_cost
	assert_fn.call(world.command_bus.widen_full_roads() and world.funds == 0, "The accepted quote spends exactly the available money")
	assert_fn.call(graph.get_road_type(hot) == "road" and graph.get_road_type(warm) == "street", "Only the funded upgrade changes the network")
	assert_fn.call(float(world.traffic.edge_volumes.get(graph.get_edge_for_tile(hot), 0.0)) == 950.0, "The widened street keeps its measured traffic")
