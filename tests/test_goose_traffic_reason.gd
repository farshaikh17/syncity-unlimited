extends RefCounted


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(21, 64, 64)
	world.terrain.heights.fill(3.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	var bus: CommandBus = world.command_bus
	var graph: RoadGraph = world.road_graph
	bus.place_road(Vector2i(5, 20), Vector2i(55, 20), "road")
	var route: Array[Vector2i] = []
	for x: int in range(5, 56):
		route.append(Vector2i(x, 20))
	var interior: Array[Vector2i] = route.slice(1, route.size() - 1)
	var part: Array[Vector2i] = interior.slice(0, 10)
	var free: float = TrafficReason.car_minutes(world, route)
	var whole_interior: float = TrafficReason.car_minutes(world, interior)
	var partial: float = TrafficReason.car_minutes(world, part)
	assert_fn.call(whole_interior > 0.0 and is_equal_approx(partial, whole_interior * 10.0 / float(interior.size())), "A trip using part of a road pays only for that share of the drive")
	assert_fn.call(TrafficReason.car_minutes(world, [Vector2i(4, 4)]) == 0.0, "Off-road tiles do not add travel minutes")
	assert_fn.call(TrafficReason.explain(world, [route[0]], 0).is_empty(), "A single tile has no commute reason")
	var edge_id: int = graph.get_edge_for_tile(Vector2i(22, 20))
	world.traffic.edge_volumes[edge_id] = 6000.0
	assert_fn.call(TrafficReason.car_minutes(world, route) > free, "Heavy measured traffic adds time to the same drive")
	assert_fn.call(TrafficReason.explain(world, route, 0).contains("no transit lines"), "The drive explains that no route exists")

	bus.build_transit_line("bus", [Vector2i(43, 20), Vector2i(55, 20)], -1, "Eastern Shuttle")
	var line_id: int = int(world.transit.lines.keys()[0])
	assert_fn.call(TrafficReason.explain(world, route, 0).contains("close enough to home"), "A route far from home is distinguished from missing transit")
	bus.remove_transit_line(line_id)
	bus.build_transit_line("bus", [Vector2i(5, 20), Vector2i(17, 20)], -1, "Western Shuttle")
	assert_fn.call(TrafficReason.explain(world, route, 0).contains("close enough to work"), "A route far from work identifies the other missing stop")
	bus.build_transit_line("tram", [Vector2i(5, 20), Vector2i(55, 20)], -1, "Crosstown")
	var reason: String = TrafficReason.explain(world, route, 0)
	assert_fn.call(reason.begins_with("Takes Crosstown to work"), "The chosen transit option names the route that connects both ends")
	assert_fn.call(reason == TrafficReason.explain(world, route, 0) and reason.contains("to park"), "The same resident gets a stable reason that includes parking time")
