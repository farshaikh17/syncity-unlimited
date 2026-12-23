extends RefCounted
## Highway tolls: placing and upgrading them, the queue a booth makes, what they earn, and saving.


static func run(assert_fn: Callable) -> void:
	var world := SimWorld.new(1, 64, 64)
	world.terrain.heights.fill(10.0)
	world.milestones.enforce_unlocks = false
	world.funds = 1000000
	assert_fn.call(world.command_bus.place_road(Vector2i(10, 20), Vector2i(30, 20), "highway"), "A highway for the tolls")
	var rg: RoadGraph = world.road_graph
	var at := Vector2i(20, 20)
	var eid: int = rg.get_edge_for_tile(at)
	var free_minutes: float = rg.get_edge_minutes(eid, 0.0)
	var room: float = float(rg.edges[eid]["capacity"])
	var funds: int = world.funds
	assert_fn.call(world.command_bus.toll_click(at) and world.funds == funds - Tolls.BOOTH_COST, "A click builds a booth")
	var booth_minutes: float = rg.get_edge_minutes(eid, 0.0)
	assert_fn.call(booth_minutes > free_minutes and float(rg.edges[eid]["capacity"]) < room, "A booth slows the road")
	assert_fn.call(world.command_bus.toll_click(Vector2i(22, 20)) and rg.extras.toll[at] == Tolls.AUTO and rg.extras.toll.size() == 1, "A second click makes that booth automatic")
	assert_fn.call(rg.get_edge_minutes(eid, 0.0) < booth_minutes and is_equal_approx(float(rg.edges[eid]["capacity"]), room), "An automatic toll takes no room and has no queue")
	var cheap: float = rg.get_edge_minutes(eid, 0.0)
	assert_fn.call(world.command_bus.set_toll_price(6) and rg.get_edge_minutes(eid, 0.0) > cheap, "A dearer toll puts drivers off")
	world.traffic.edge_volumes[eid] = 500.0
	assert_fn.call(Tolls.month_income(world) == 500 * 6 * 2 - 60, "Cars pay, less the running costs")
	SaveLoad.save_to_file(world, "user://tolls_test.city")
	var again: SimWorld = SaveLoad.load_from_file("user://tolls_test.city")
	assert_fn.call(again.road_graph.extras.toll.get(at) == Tolls.AUTO and again.road_graph.extras.toll_price == 6, "Tolls are saved")
	assert_fn.call(world.command_bus.toll_click(at) and rg.extras.toll.is_empty() and is_equal_approx(rg.get_edge_minutes(eid, 0.0), free_minutes), "A third click removes it")
	world.command_bus.place_road(Vector2i(10, 30), Vector2i(30, 30), "road")
	assert_fn.call(not world.command_bus.toll_click(Vector2i(20, 30)), "Only highways take a toll")
