class_name TestFlyovers
extends RefCounted
## Flyovers: along a road and over its junctions, which then pass more cars; a second one crosses higher; kept, undone and taken down.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	var rg: RoadGraph = world.road_graph
	world.command_bus.place_road(Vector2i(5, 20), Vector2i(40, 20), "avenue")
	world.command_bus.place_road(Vector2i(20, 5), Vector2i(20, 40), "avenue")
	var node: Vector2i = Vector2i(20, 20)
	var before: Dictionary = rg.junction_info(node, {})
	var room: float = float(rg.edges[rg.get_edge_for_tile(Vector2i(12, 20))]["capacity"])
	var history: UndoHistory = UndoHistory.new(world)

	assert_fn.call(not world.command_bus.build_flyover(Vector2i(18, 20), Vector2i(23, 20)), "A short stub is refused")
	var funds: int = world.funds
	assert_fn.call(world.command_bus.build_flyover(Vector2i(8, 20), Vector2i(32, 20)), "A flyover goes along the road, over the junction")
	assert_fn.call(funds - world.funds == 25 * 400 and rg.get_road_type(Vector2i(12, 20)) == "avenue", "It costs by the tile and the road stays below")
	var one: Dictionary = rg.junction_info(node, {})
	assert_fn.call(float(one["limit"]) > float(before["limit"]) and float(one["delay_min"]) < float(before["delay_min"]), "The junction below passes more cars and keeps them less")
	assert_fn.call(float(rg.edges[rg.get_edge_for_tile(Vector2i(12, 20))]["capacity"]) > room, "The stretch under it has two more lanes")

	assert_fn.call(world.command_bus.build_flyover(Vector2i(20, 8), Vector2i(20, 32)), "A second one crosses it")
	assert_fn.call(Flyovers.level_at(rg, node, Flyovers.NORTH_SOUTH) == 2 and Flyovers.level_at(rg, node, Flyovers.EAST_WEST) == 1, "Higher up")
	assert_fn.call(float(rg.junction_info(node, {})["limit"]) > float(one["limit"]), "The junction clears further")

	rg.rebuild_graph()
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(loaded.road_graph.extras.flyover == rg.extras.flyover and is_equal_approx(float(loaded.road_graph.junction_info(node, {})["limit"]), float(rg.junction_info(node, {})["limit"])), "Both are kept in a saved city")

	history.undo()
	assert_fn.call(Flyovers.level_at(rg, node, Flyovers.NORTH_SOUTH) == 0 and Flyovers.level_at(rg, node, Flyovers.EAST_WEST) == 1, "Undo takes the last one away")
	assert_fn.call(world.command_bus.build_flyover(Vector2i(12, 20), Vector2i(13, 20)) and rg.extras.flyover.is_empty(), "Dragging along one takes it all down")
	assert_fn.call(is_equal_approx(float(rg.junction_info(node, {})["limit"]), float(before["limit"])), "And the junction is as it was")

	world.command_bus.place_road(Vector2i(5, 30), Vector2i(40, 30), "road")
	assert_fn.call(not world.command_bus.reshape_road(Vector2i(10, 30), Vector2i(15, 30), "parking"), "A plain street has no lane to spare")
	assert_fn.call(world.command_bus.build_flyover(Vector2i(8, 30), Vector2i(18, 30)), "A flyover over a plain street")
	var full: float = float(rg.edges[rg.get_edge_for_tile(Vector2i(12, 30))]["capacity"])
	assert_fn.call(world.command_bus.reshape_road(Vector2i(10, 30), Vector2i(15, 30), "parking"), "The ground under it takes parking")
	assert_fn.call(rg.extras.middle.get(Vector2i(12, 30)) == "parking" and not rg.extras.middle.has(Vector2i(8, 30)), "Under the deck, not under the start of a ramp")
	assert_fn.call(is_equal_approx(float(rg.edges[rg.get_edge_for_tile(Vector2i(12, 30))]["capacity"]), full), "Cars lose no room to it")
	assert_fn.call(world.command_bus.build_flyover(Vector2i(12, 30), Vector2i(13, 30)) and not rg.extras.middle.has(Vector2i(12, 30)), "Taking the flyover down gives the cars their lane back")

	# Round a bend, with the metro above, and a slip ramp part way.
	world.command_bus.place_road(Vector2i(4, 44), Vector2i(30, 44), "avenue")
	world.command_bus.place_road(Vector2i(30, 44), Vector2i(30, 32), "avenue")
	world.funds = 10000000
	var corner: Vector2i = Vector2i(30, 44)
	assert_fn.call(world.command_bus.build_flyover(Vector2i(8, 44), Vector2i(30, 34)), "A flyover follows the road round a bend: %s" % world.last_action_error)
	assert_fn.call(Flyovers.is_turn(rg, corner) and Flyovers.run_from(rg, Vector2i(8, 44), 1).has(Vector2i(30, 34)), "One deck from end to end")
	assert_fn.call(Flyovers.deck_heights(rg, Vector2i(29, 44), Flyovers.EAST_WEST) == Vector2(5, 5), "Still high up to the bend")
	assert_fn.call(bool(world.transit.plan(world, "monorail", [Vector2i(6, 44), Vector2i(30, 33)])["ok"]), "A monorail runs the same way")
	var over: float = float(rg.edges[rg.get_edge_for_tile(Vector2i(18, 44))]["capacity"])
	assert_fn.call(world.command_bus.build_flyover(Vector2i(18, 44), Vector2i(18, 44)), "A click adds a slip ramp: %s" % world.last_action_error)
	assert_fn.call(float(rg.edges[rg.get_edge_for_tile(Vector2i(18, 44))]["capacity"]) > over, "More cars get through there")
	assert_fn.call(not world.command_bus.build_flyover(Vector2i(8, 44), Vector2i(8, 44)), "No ramp where the deck is still climbing")
	assert_fn.call(world.command_bus.build_flyover(Vector2i(18, 44), Vector2i(18, 44)) and is_equal_approx(float(rg.edges[rg.get_edge_for_tile(Vector2i(18, 44))]["capacity"]), over), "A second click takes the ramp down")
	assert_fn.call(world.command_bus.build_flyover(Vector2i(10, 44), Vector2i(12, 44)) and not rg.extras.flyover.has(corner) and not rg.extras.flyover.has(Vector2i(30, 36)), "Dragging along it takes all of it down, past the bend")
