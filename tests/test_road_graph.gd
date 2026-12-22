class_name TestRoadGraph
extends RefCounted
## Unit tests for RoadGraph nodes/edges, T-junction, cross, edge split on removal, cost, and upkeep.


static func run(assert_fn: Callable) -> void:
	_test_t_junction_and_cross(assert_fn)
	_test_removal_splits_edge(assert_fn)
	_test_cost_upkeep_and_water_block(assert_fn)


static func _test_t_junction_and_cross(assert_fn: Callable) -> void:
	var rg: RoadGraph = RoadGraph.new(32, 32, 8.0)
	rg.place_road_line(Vector2i(2, 5), Vector2i(8, 5), "street")
	assert_fn.call(rg.nodes.size() == 2 and rg.edges.size() == 1, "Straight road creates 2 nodes and 1 edge")

	rg.place_road_line(Vector2i(5, 5), Vector2i(5, 9), "street")
	assert_fn.call(rg.nodes.has(Vector2i(5, 5)), "T-junction promotes (5, 5) to intersection node")
	assert_fn.call(rg.nodes.size() == 4 and rg.edges.size() == 3, "T-junction has 4 nodes and 3 edges")

	rg.place_road_line(Vector2i(5, 1), Vector2i(5, 5), "street")
	assert_fn.call(rg.nodes.size() == 5 and rg.edges.size() == 4, "4-way cross has 5 nodes and 4 edges")
	var path: Dictionary = rg.find_shortest_path(Vector2i(2, 5), Vector2i(5, 1))
	assert_fn.call(bool(path["reachable"]), "Pathfinding traverses 4-way cross")


static func _test_removal_splits_edge(assert_fn: Callable) -> void:
	var rg: RoadGraph = RoadGraph.new(32, 32, 8.0)
	rg.place_road_line(Vector2i(2, 4), Vector2i(8, 4), "road")
	assert_fn.call(rg.edges.size() == 1, "Initial straight road has 1 edge")
	rg.remove_rect(Rect2i(5, 4, 1, 1))
	assert_fn.call(rg.edges.size() == 2, "Removing middle tile splits 1 edge into 2 edges")
	var disconnected: Dictionary = rg.find_shortest_path(Vector2i(2, 4), Vector2i(8, 4))
	assert_fn.call(not bool(disconnected["reachable"]), "Pathfinding confirms split segments are disconnected")


static func _test_cost_upkeep_and_water_block(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	var start_funds: int = world.funds
	var ok: bool = world.command_bus.place_road(Vector2i(1, 1), Vector2i(4, 1), "avenue")
	assert_fn.call(ok and world.funds == start_funds - 200, "Placing 4 avenue tiles deducts 4 * 50 = 200")
	assert_fn.call(world.road_graph.total_upkeep() == 16, "4 avenue tiles have upkeep 4 * 4 = 16")

	world.terrain.set_corner_height(10, 10, -10.0)
	world.terrain.set_corner_height(11, 10, -10.0)
	world.terrain.set_corner_height(10, 11, -10.0)
	world.terrain.set_corner_height(11, 11, -10.0)
	var water_ok: bool = world.command_bus.place_road(Vector2i(10, 10), Vector2i(12, 10), "street")
	assert_fn.call(not water_ok, "Road placement rejects water tiles")
