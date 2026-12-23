class_name TestWalkPaths
extends RefCounted
## Footpaths and cycle paths: dragged out tile by tile, kept, undone, and used instead of the car for short trips.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	world.command_bus.place_road(Vector2i(5, 20), Vector2i(40, 20), "road")
	var history: UndoHistory = UndoHistory.new(world)
	var home: Vector2i = Vector2i(10, 20)
	var work: Vector2i = Vector2i(30, 20)

	assert_fn.call(WalkPaths.share(world, home, work) == 0.0, "With no path everybody drives")
	var funds: int = world.funds
	assert_fn.call(world.command_bus.build_path(Vector2i(8, 21), Vector2i(32, 21), "footpath"), "A footpath is dragged beside the road")
	assert_fn.call(funds - world.funds == 25 * 40 and world.services.tile_to_service[21 * 48 + 20] >= 0, "It costs by the tile and takes the ground")
	assert_fn.call(WalkPaths.share(world, home, work) == WalkPaths.SHARE, "A short trip along it is walked")
	assert_fn.call(WalkPaths.share(world, home, Vector2i(45, 20)) == 0.0, "Too far to walk")
	assert_fn.call(not world.command_bus.build_path(Vector2i(8, 20), Vector2i(32, 20), "footpath"), "Not on the road itself")

	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(WalkPaths.share(loaded, home, work) == WalkPaths.SHARE, "Kept in a saved city")
	history.undo()
	assert_fn.call(world.services.tile_to_service[21 * 48 + 20] < 0 and world.funds == funds, "Undo takes the whole drag back")

	assert_fn.call(world.command_bus.build_path(Vector2i(8, 18), Vector2i(32, 18), "cycle_path"), "A cycle path")
	assert_fn.call(WalkPaths.share(world, home, work) == WalkPaths.SHARE, "People cycle by it")

	var rg: RoadGraph = world.road_graph
	var room: float = float(rg.edges[rg.get_edge_for_tile(Vector2i(20, 20))]["capacity"])
	assert_fn.call(world.command_bus.dispatch(CommandBus.CommandType.TRANSIT, {"op": "build_line", "mode": "bus", "stops": [Vector2i(10, 20), Vector2i(30, 20)], "vehicles": 4}), "A bus line: %s" % world.last_action_error)
	var halted: float = float(rg.edges[rg.get_edge_for_tile(Vector2i(20, 20))]["capacity"])
	assert_fn.call(is_equal_approx(halted, room * RoadGraph.STOPPED_BUS_KEEPS), "A bus halting in the lane costs the street room")
	world.command_bus.build_path(Vector2i(8, 21), Vector2i(32, 21), "footpath")
	assert_fn.call(is_equal_approx(float(rg.edges[rg.get_edge_for_tile(Vector2i(20, 20))]["capacity"]), room), "Beside a footpath it pulls in, and the cars pass")
