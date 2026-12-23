class_name TestRealLand
extends RefCounted
## Roads over land that is not flat: tunnels through hills, bridges across valleys and long flyovers.


static func _raise(world: SimWorld, x0: int, x1: int, h: float) -> void:
	for x: int in range(x0, x1 + 1):
		for y: int in range(world.height + 1):
			world.terrain.set_corner_height(x, y, h)


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.terrain.heights.fill(2.0)
	var rg: RoadGraph = world.road_graph
	_raise(world, 20, 30, 20.0) # a ridge
	var tunnel: Dictionary = rg.place_tiles(TilePicking.axis_line_to_tiles(Vector2i(14, 10), Vector2i(36, 10), Rect2i(0, 0, 64, 64)), "road", world.terrain, {"level": RoadGraph.LEVEL_TUNNEL})
	assert_fn.call(bool(tunnel["valid"]), "A tunnel can be dug through a ridge: %s" % str(tunnel.get("reason", "")))
	assert_fn.call(is_equal_approx(rg.raised_y(Vector2i(25, 10), world.terrain), 2.0), "Inside the hill the road runs level, at the height of its mouths")
	assert_fn.call(is_nan(rg.raised_y(Vector2i(16, 10), world.terrain)), "Where there is no hill it stays on the ground")

	_raise(world, 20, 30, 2.0)
	_raise(world, 0, 18, 12.0)
	_raise(world, 36, 64, 12.0) # a valley between
	var bridge: Dictionary = rg.place_tiles(TilePicking.axis_line_to_tiles(Vector2i(12, 30), Vector2i(44, 30), Rect2i(0, 0, 64, 64)), "road", world.terrain, {"level": RoadGraph.LEVEL_BRIDGE})
	assert_fn.call(bool(bridge["valid"]), "A bridge can cross a valley: %s" % str(bridge.get("reason", "")))
	assert_fn.call(rg.raised_y(Vector2i(27, 30), world.terrain) >= 12.0, "The deck goes straight across instead of dipping to the valley floor")

	# A road from north to south meets one from west to east; a bridge runs along the first, over the junction and its arm.
	world.terrain.heights.fill(2.0)
	rg.place_road_line(Vector2i(6, 50), Vector2i(30, 50), "road", world.terrain)
	rg.place_road_line(Vector2i(16, 50), Vector2i(16, 60), "road", world.terrain)
	var over: Dictionary = rg.place_tiles(TilePicking.axis_line_to_tiles(Vector2i(16, 45), Vector2i(16, 63), Rect2i(0, 0, 64, 64)), "road", world.terrain, {"level": RoadGraph.LEVEL_BRIDGE})
	assert_fn.call(bool(over["valid"]), "A bridge can run over a junction and along its own road: %s" % str(over.get("reason", "")))
	assert_fn.call(rg.connects(Vector2i(16, 54), Vector2i(16, 55)) and rg.connects(Vector2i(15, 50), Vector2i(16, 50)), "The roads underneath still work")

	# A river with a bend: the straight line between the docks crosses the land inside the bend.
	world.terrain.heights.fill(2.0)
	for x: int in range(2, 41):
		for y: int in range(2, 41):
			var river: bool = (y >= 5 and y <= 9 and x <= 34) or (x >= 30 and x <= 34 and y >= 5 and y <= 36)
			if river:
				world.terrain.set_corner_height(x, y, -10.0)
	var way: Array[Vector2i] = TransitSystem.water_route(world.terrain, Vector2i(6, 10), Vector2i(28, 34))
	assert_fn.call(way.size() > 40 and way[0] == Vector2i(6, 10) and way[way.size() - 1] == Vector2i(28, 34), "A ferry follows the river round its bend")
	var dry: bool = false
	for i: int in range(1, way.size() - 1):
		dry = dry or not world.terrain.is_water_tile(way[i].x, way[i].y)
	var boat: Dictionary = world.transit.plan(world, "ferry", [Vector2i(6, 10), Vector2i(28, 34)], 2)
	assert_fn.call(not dry and bool(boat["ok"]), "and stays on the water all the way (dry %s, %s)" % [dry, str(boat.get("problem", ""))])

	# A steep bank in the way of an ordinary road: the land is cut and filled to an even climb.
	var hilly: SimWorld = SimWorld.new(5, 64, 64)
	hilly.terrain.heights.fill(2.0)
	_raise(hilly, 24, 64, 9.0)
	hilly.funds = 100000
	var undo: UndoHistory = UndoHistory.new(hilly)
	var top: float = hilly.terrain.get_tile_height(24, 10)
	assert_fn.call(hilly.command_bus.place_road(Vector2i(14, 10), Vector2i(34, 10), "road"), "A road climbs a steep bank by shaping it: %s" % hilly.last_action_error)
	var worst: float = 0.0
	for x: int in range(15, 35):
		worst = maxf(worst, absf(hilly.terrain.get_tile_height(x, 10) - hilly.terrain.get_tile_height(x - 1, 10)))
	assert_fn.call(worst <= Earthworks.GRADE_M + 0.01, "The shaped road climbs evenly (%.2f m a tile)" % worst)
	var spent: int = 100000 - hilly.funds
	assert_fn.call(spent > 25 * 21, "Moving the earth is paid for ($%d)" % spent)
	undo.undo()
	assert_fn.call(is_equal_approx(hilly.terrain.get_tile_height(24, 10), top) and hilly.funds == 100000, "Undo puts the land and the money back")
	_raise(hilly, 24, 64, 60.0)
	assert_fn.call(not hilly.command_bus.place_road(Vector2i(14, 10), Vector2i(34, 10), "road"), "A cliff is still too much for an ordinary road")
