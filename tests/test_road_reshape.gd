class_name TestRoadReshape
extends RefCounted
## Taking lanes out of a road for something in the middle: less room for cars, a nicer street, kept when saved, and undone with "open".


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	var rg: RoadGraph = world.road_graph
	world.command_bus.place_road(Vector2i(5, 10), Vector2i(35, 10), "avenue")
	world.command_bus.place_road(Vector2i(5, 20), Vector2i(35, 20), "road")
	world.command_bus.place_shaped_road(Vector2i(5, 30), Vector2i(35, 30), "road", "straight", true)
	var full: float = _room(rg, Vector2i(20, 10))

	var history: UndoHistory = UndoHistory.new(world)
	world.command_bus.reshape_road(Vector2i(20, 10), Vector2i(20, 10), "trees")
	history.undo()
	assert_fn.call(rg.extras.middle.is_empty() and is_equal_approx(_room(rg, Vector2i(20, 10)), full), "Undo takes the middle out again")

	var funds: int = world.funds
	assert_fn.call(world.command_bus.reshape_road(Vector2i(20, 10), Vector2i(20, 10), "park"), "An avenue gets a park down the middle")
	assert_fn.call(funds - world.funds == 31 * 60 and str(rg.extras.middle[Vector2i(20, 10)]) == "park", "It costs by the tile")
	assert_fn.call(is_equal_approx(_room(rg, Vector2i(20, 10)), full * 0.5), "It keeps one lane each way")
	assert_fn.call(not world.command_bus.reshape_road(Vector2i(20, 20), Vector2i(20, 20), "park"), "A two lane road has none to spare")
	var one_way_full: float = _room(rg, Vector2i(20, 30))
	assert_fn.call(world.command_bus.reshape_road(Vector2i(20, 30), Vector2i(20, 30), "cycle"), "A one-way road gets a cycle path")
	assert_fn.call(is_equal_approx(_room(rg, Vector2i(20, 30)), one_way_full * 0.75), "Some of its drivers cycle instead")

	rg.rebuild_graph()
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(loaded.road_graph.extras.middle.size() == rg.extras.middle.size() and is_equal_approx(_room(loaded.road_graph, Vector2i(20, 10)), full * 0.5), "It is kept in a saved city")

	LandValueSystem.step_base_rows(world, 0, world.height)
	var with_park: float = world.land_value_layer.get_value(20, 10)
	assert_fn.call(world.command_bus.reshape_road(Vector2i(20, 10), Vector2i(20, 10), "open"), "The lanes can be given back")
	LandValueSystem.step_base_rows(world, 0, world.height)
	assert_fn.call(is_equal_approx(_room(rg, Vector2i(20, 10)), full) and world.land_value_layer.get_value(20, 10) < with_park, "Room returns and the park's value goes with it")


static func _room(rg: RoadGraph, t: Vector2i) -> float:
	return float(rg.edges[rg.get_edge_for_tile(t)]["capacity"])
