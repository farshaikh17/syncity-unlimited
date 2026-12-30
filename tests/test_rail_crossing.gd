class_name TestRailCrossing
extends RefCounted
## A road can pass over the old railway on a bridge, but never lie on it or end on it.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	for y: int in range(0, 40):
		world.transit.historic_rail[Vector2i(30, y)] = true
	assert_fn.call(not world.command_bus.place_road(Vector2i(20, 10), Vector2i(40, 10), "street"), "Rail crossing: not on the ground")
	assert_fn.call(not world.command_bus.place_shaped_road(Vector2i(20, 12), Vector2i(30, 12), "street", "straight", false, "bridge"), "Rail crossing: a bridge cannot end on the railway")
	assert_fn.call(not world.command_bus.place_shaped_road(Vector2i(30, 5), Vector2i(30, 25), "street", "straight", false, "bridge"), "Rail crossing: a bridge cannot run along it")
	assert_fn.call(world.command_bus.place_shaped_road(Vector2i(20, 20), Vector2i(40, 20), "street", "straight", false, "auto"), "Rail crossing: auto builds a bridge over it")
	assert_fn.call(world.road_graph.get_level(Vector2i(30, 20)) == RoadGraph.LEVEL_BRIDGE, "Rail crossing: the road is raised there")
