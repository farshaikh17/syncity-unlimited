extends RefCounted


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(20, 48, 48)
	world.terrain.heights.fill(3.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	var bus: CommandBus = world.command_bus
	var compare: TrafficCompare = TrafficCompare.new(world)
	bus.place_road(Vector2i(6, 10), Vector2i(35, 10), "road")
	assert_fn.call(compare.before.is_empty() and not compare.ready(), "Road construction with no workers has no comparison")
	world.traffic.total_workers = 100
	world.traffic.unemployed_workers = 25
	world.transit.total_daily_riders = 12
	world.buildings[1] = {"residents": 40, "abandoned": false, "last_commute_minutes": 5.0}
	world.buildings[2] = {"residents": 60, "abandoned": false, "last_commute_minutes": 15.0}
	world.buildings[3] = {"residents": 100, "abandoned": true, "last_commute_minutes": 100.0}
	world.buildings[4] = {"residents": 100, "abandoned": false, "last_commute_minutes": INF}
	var before: Dictionary = TrafficCompare.numbers(world)
	assert_fn.call(is_equal_approx(float(before["minutes"]), 11.0), "Commutes are weighted by reachable residents in occupied homes")
	assert_fn.call(is_equal_approx(float(before["jobs"]), 75.0), "The comparison reports employment as a percentage")
	assert_fn.call(int(before["riders"]) == 12, "The comparison includes the current daily riders")

	assert_fn.call(bus.build_transit_line("bus", [Vector2i(8, 10), Vector2i(33, 10)]), "A bus route is built through the normal command")
	assert_fn.call(compare.before == before and not compare.ready(), "The transit edit preserves the previous figures until a count")
	var with_bus: Dictionary = TrafficCompare.numbers(world)
	assert_fn.call(int(with_bus["upkeep"]) > int(before["upkeep"]), "A route adds its own upkeep to the road cost")
	world.traffic.counted += 1
	assert_fn.call(compare.ready(), "The next completed count publishes the comparison")
	assert_fn.call(not bus.build_transit_line("bus", [Vector2i(8, 10)]) and compare.before == before and compare.ready(), "Rejecting a route does not reset the last comparison")
	var line_id: int = int(world.transit.lines.keys()[0])
	assert_fn.call(bus.remove_transit_line(line_id) and compare.before == with_bus and not compare.ready(), "Canceling the route starts a new comparison from the higher upkeep")
	assert_fn.call(TrafficCompare.numbers(world)["upkeep"] == before["upkeep"], "Removing the route restores the original upkeep")
