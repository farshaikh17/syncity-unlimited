extends RefCounted
## Funding affects the service, the cached planner and people's route choices.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = TestTransit._world()
	TestTransit._town(world)
	world.command_bus.build_transit_line("bus", [Vector2i(6, 20), Vector2i(77, 20)], 4)
	var home: Vector2i = Vector2i(5, 20)
	var goal: Vector2i = Vector2i(77, 20)
	var initial: Dictionary = world.transit.consider(world, home, goal, 8.0)
	var line: Dictionary = world.transit.lines[1]
	var initial_headway: float = float(line["headway"])
	world.traffic.dirty = false
	assert_fn.call(world.command_bus.set_funding("transit", 0.5), "Transit funding changes through the command bus")
	var reduced: Dictionary = world.transit.consider(world, home, goal, 8.0)
	var reduced_headway: float = float(line["headway"])
	assert_fn.call(reduced_headway > initial_headway, "Cut funding lengthens actual service headway immediately")
	assert_fn.call(float(reduced["minutes"]) > float(initial["minutes"]), "A previously cached route has a longer wait after funding falls")
	assert_fn.call(is_equal_approx(float(reduced["minutes"]) - float(initial["minutes"]), (reduced_headway - initial_headway) * 0.5), "Route choice uses the same effective headway as the service")
	assert_fn.call(float(reduced["share"]) < float(initial["share"]), "Longer waits reduce the share choosing transit")
	assert_fn.call(world.traffic.dirty, "Funding marks traffic for recalculation")
	world.command_bus.set_funding("transit", 1.0)
	var restored: Dictionary = world.transit.consider(world, home, goal, 8.0)
	assert_fn.call(is_equal_approx(float(restored["minutes"]), float(initial["minutes"])) and is_equal_approx(float(line["headway"]), initial_headway), "Restoring funding restores service and cached journey time")
