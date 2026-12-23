class_name TestHighSpeed
extends RefCounted
## High-speed trains: stations far apart, cheaper along a railway that is there, and on to the city next door from the map's edge.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.funds = 10000000
	var transit: TransitSystem = world.transit
	var near: Dictionary = transit.plan(world, "highspeed", [Vector2i(10, 30), Vector2i(20, 30)])
	assert_fn.call(not bool(near["ok"]), "Stations close together are refused")
	var alone: int = int(transit.plan(world, "highspeed", [Vector2i(1, 30), Vector2i(50, 30)])["cost"])
	assert_fn.call(world.command_bus.dispatch(CommandBus.CommandType.TRANSIT, {"op": "build_line", "mode": "train", "stops": [Vector2i(1, 30), Vector2i(50, 30)], "vehicles": 2}), "A train line: %s" % world.last_action_error)
	var shared: int = int(transit.plan(world, "highspeed", [Vector2i(1, 30), Vector2i(50, 30)])["cost"])
	assert_fn.call(shared < alone, "It is cheaper along the railway that is there")
	assert_fn.call(world.command_bus.dispatch(CommandBus.CommandType.TRANSIT, {"op": "build_line", "mode": "highspeed", "stops": [Vector2i(1, 30), Vector2i(50, 30)], "vehicles": 2}), "A high-speed line: %s" % world.last_action_error)
	assert_fn.call(transit.lines_next_door(world).size() == 2, "From the edge of the map it runs on next door")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(loaded.transit.lines.size() == 2, "Kept in a saved city")
