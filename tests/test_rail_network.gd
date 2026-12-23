class_name TestRailNetwork
extends RefCounted
## One connected rail system: monorail, stations that several kinds share, and rail hung under a road bridge.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.funds = 900000
	var rg: RoadGraph = world.road_graph
	world.command_bus.place_road(Vector2i(5, 10), Vector2i(35, 10), "avenue")

	assert_fn.call(world.command_bus.build_transit_line("metro", [Vector2i(8, 20), Vector2i(30, 20)]), "A metro line is built")
	assert_fn.call(world.transit.shared_station(world, "train", Vector2i(31, 21)) == Vector2i(30, 20), "A train station next to it snaps onto it")
	assert_fn.call(world.transit.shared_station(world, "train", Vector2i(36, 20)) == Vector2i(36, 20), "One further off stays where it was put")
	assert_fn.call(world.transit.shared_station(world, "bus", Vector2i(31, 21)) == Vector2i(31, 21), "A bus stop does not snap")

	assert_fn.call(world.command_bus.build_transit_line("monorail", [Vector2i(6, 10), Vector2i(34, 10)]), "A monorail runs over a wide road")
	assert_fn.call(rg.extras.rail.is_empty(), "It takes none of the road's lanes")
	assert_fn.call(world.command_bus.build_transit_line("monorail", [Vector2i(30, 20), Vector2i(30, 40)]), "A second line shares the metro's station")
	var link: Dictionary = world.transit.consider(world, Vector2i(8, 22), Vector2i(30, 42), 60.0)
	assert_fn.call(not link.is_empty() and (link["rides"] as Array).size() == 2, "Passengers change from one to the other")

	var saved: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(saved.transit.lines.size() == 3, "The lines are kept in a saved city")

	world.milestones.enforce_unlocks = true
	assert_fn.call(not world.command_bus.build_transit_line("monorail", [Vector2i(10, 30), Vector2i(20, 40)]), "A new hamlet cannot build one yet")
