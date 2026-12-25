class_name TestV3_600FlyoverCars
extends RefCounted


static func run(assert_fn: Callable) -> void:
	_check_ramp(assert_fn, false)
	_check_ramp(assert_fn, true)
	_check_deck_bend(assert_fn)


static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.funds = 1000000
	return world


static func _points(world: SimWorld, tiles: Array[Vector2i], key: int) -> PackedVector3Array:
	var sampler: CarSampler = CarSampler.new()
	sampler.setup(world)
	var points: PackedVector3Array = sampler._route_for(tiles, key)["pts"]
	sampler.free()
	return points


static func _check_ramp(assert_fn: Callable, back: bool) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_road(Vector2i(5, 20), Vector2i(40, 20), "avenue")
	world.command_bus.place_road(Vector2i(20, 5), Vector2i(20, 40), "avenue")
	assert_fn.call(world.command_bus.build_flyover(Vector2i(8, 20), Vector2i(32, 20)), "Build the lower flyover")
	assert_fn.call(world.command_bus.build_flyover(Vector2i(20, 8), Vector2i(20, 32)), "Build a higher crossing")

	# The low ramp comes down east. The junction at y=18 forces the high ramp north.
	var top: Vector2i = Vector2i(14, 20) if not back else Vector2i(20, 15)
	var down: Vector2i = Vector2i.RIGHT if not back else Vector2i.UP
	if back:
		world.command_bus.place_road(Vector2i(20, 18), Vector2i(24, 18), "road")
	var level: int = 2 if back else 1
	var steps: int = Flyovers.RAMP_TILES[level]
	var turn: Vector2i = top + down * (steps + 1)
	var side: Vector2i = Vector2i.RIGHT if back else Vector2i.DOWN
	world.command_bus.place_road(turn, turn + side * 3, "road")

	var tiles: Array[Vector2i] = []
	for i: int in range(-5, steps + 2):
		tiles.append(top + down * i)
	for i: int in range(1, 4):
		tiles.append(turn + side * i)
	var straight: Array[Vector2i] = []
	for i: int in range(-5, steps + 5):
		straight.append(top + down * i)
	var ground_before: PackedVector3Array = _points(world, tiles, 0)
	var deck_before: PackedVector3Array = _points(world, straight, 1)
	assert_fn.call(world.command_bus.build_flyover(top, top), "Add a level %d slip ramp: %s" % [level, world.last_action_error])
	var flags: int = int(world.road_graph.extras.flyover.get(top, 0))
	assert_fn.call(((flags & Flyovers.RAMP_BACK) != 0) == back, "Slip ramp points in the expected direction")
	assert_fn.call(_points(world, tiles, 0) == ground_before, "Ground traffic keeps its route under the flyover")
	assert_fn.call(_points(world, straight, 1) == deck_before, "Through traffic keeps the same deck path")

	var exit_points: PackedVector3Array = _points(world, tiles, 1)
	var last: Vector3 = exit_points[exit_points.size() - 1]
	assert_fn.call(is_equal_approx(last.y, 2.0 + CarSampler.ROAD_SURFACE_M), "Traffic leaves the slip ramp on the ground")
	tiles.reverse()
	var entry_points: PackedVector3Array = _points(world, tiles, 1)
	assert_fn.call(is_equal_approx(entry_points[0].y, last.y), "Traffic joins the slip ramp from the ground")
	var center: Vector3 = world.terrain.tile_to_world(top.x, top.y) + Vector3(side.x, 0.0, side.y) * 3.7
	var slope: float = Flyovers.HEIGHT_M[level] - 0.1
	for i: int in range(steps + 1):
		var expected: Vector3 = center + Vector3(down.x, 0.0, down.y) * world.terrain.tile_size * i
		expected.y += 0.34 + slope * (1.0 - float(i) / float(steps))
		assert_fn.call(_contains(exit_points, expected), "Level %d exit follows the asphalt at ramp sample %d" % [level, i])
		assert_fn.call(_contains(entry_points, expected), "Level %d entry follows the asphalt at ramp sample %d" % [level, i])

	var crossing: Array[Vector2i] = []
	for i: int in range(16, 25):
		crossing.append(Vector2i(20, i) if back else Vector2i(i, 20))
	var cross_points: PackedVector3Array = _points(world, crossing, 1)
	assert_fn.call(is_equal_approx(cross_points[5].y, 2.0 + CarSampler.ROAD_SURFACE_M + Flyovers.HEIGHT_M[level]),
		"Traffic keeps the level %d deck at the crossing" % level)


static func _contains(points: PackedVector3Array, expected: Vector3) -> bool:
	for point: Vector3 in points:
		if point.is_equal_approx(expected):
			return true
	return false


static func _check_deck_bend(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_road(Vector2i(4, 44), Vector2i(30, 44), "avenue")
	world.command_bus.place_road(Vector2i(30, 44), Vector2i(30, 32), "avenue")
	assert_fn.call(world.command_bus.build_flyover(Vector2i(8, 44), Vector2i(30, 34)), "Build a bent flyover")
	var tiles: Array[Vector2i] = [Vector2i(28, 44), Vector2i(29, 44), Vector2i(30, 44), Vector2i(30, 43), Vector2i(30, 42)]
	var points: PackedVector3Array = _points(world, tiles, 1)
	assert_fn.call(points.size() > tiles.size() + 1, "The deck path samples the curved bend")
	for i: int in range(1, points.size()):
		assert_fn.call(is_equal_approx(points[i].y, 2.0 + CarSampler.ROAD_SURFACE_M + Flyovers.HEIGHT_M[1]),
			"Point %d stays on the deck through the bend" % i)
