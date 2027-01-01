class_name TestRoadGhost
extends RefCounted
## The preview of a road being drawn: its own shape, and rings where it joins the roads already there.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(3, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(30, 20), "road")
	var ghost: RoadGhost = RoadGhost.new()
	var bounds: Rect2i = Rect2i(0, 0, 48, 48)
	var ts: float = world.terrain.tile_size

	var tiles: Array[Vector2i] = RoadShapes.tiles_for(RoadShapes.Shape.STRAIGHT, Vector2i(20, 10), Vector2i(20, 30), bounds)
	ghost.show_road(world, tiles, "road", Color.CYAN)
	assert_fn.call(ghost.visible and ghost.mesh != null and ghost.mesh.get_surface_count() == 1, "Road preview: a road being drawn is shown")
	assert_fn.call(ghost.joins == ([Vector2i(20, 20)] as Array[Vector2i]), "Road preview: one ring where it crosses the old road (%s)" % str(ghost.joins))
	assert_fn.call(is_equal_approx(ghost.path[0].x, 20.5 * ts) and is_equal_approx(ghost.path[ghost.path.size() - 1].y, 30.5 * ts), "Road preview: it runs from end to end")

	var diagonal: Array[Vector2i] = RoadShapes.tiles_for(RoadShapes.Shape.FREE, Vector2i(2, 30), Vector2i(12, 40), bounds)
	var offsets: Dictionary = RoadShapes.true_offsets(RoadShapes.Shape.FREE, Vector2i(2, 30), Vector2i(12, 40), Vector2i(-1, -1), diagonal)
	ghost.show_road(world, diagonal, "street", Color.CYAN, RoadGraph.LEVEL_GROUND, offsets)
	var off_line: float = 0.0
	for p: Vector2 in ghost.path:
		off_line = maxf(off_line, absf((p.y / ts - 30.5) - (p.x / ts - 2.5)))
	assert_fn.call(off_line < 0.15, "Road preview: a diagonal is a straight strip, not a staircase (%.2f tiles off)" % off_line)
	assert_fn.call(ghost.joins.is_empty(), "Road preview: no ring where nothing is joined")

	var ring: Array[Vector2i] = RoadShapes.ring(Vector2i(36, 36), 3, bounds)
	ghost.show_road(world, ring, "road", Color.CYAN, RoadGraph.LEVEL_GROUND, {}, true)
	assert_fn.call(ghost.path[0].distance_to(ghost.path[ghost.path.size() - 1]) < 0.01, "Road preview: a roundabout is a closed ring")

	# A road drawn at a narrow angle into another turns in once, instead of creeping along it.
	var creeping: Array[Vector2i] = RoadShapes.tiles_for(RoadShapes.Shape.FREE, Vector2i(12, 14), Vector2i(28, 20), bounds)
	var met: Array[Vector2i] = RoadShapes.meet(creeping, world.road_graph)
	var touching: int = 0
	for t: Vector2i in met:
		if absi(t.y - 20) <= 1:
			touching += 1
	assert_fn.call(touching <= 2 and met[0] == creeping[0] and world.road_graph.has_road(met[met.size() - 1]), "Road preview: a narrow-angle road joins once (%d tiles beside or on the old road)" % touching)
	var beside: Array[Vector2i] = RoadShapes.tiles_for(RoadShapes.Shape.STRAIGHT, Vector2i(12, 21), Vector2i(28, 21), bounds)
	assert_fn.call(RoadShapes.meet(beside, world.road_graph) == beside, "Road preview: a road alongside another stays as drawn")
	var stub: Array[Vector2i] = RoadShapes.tiles_for(RoadShapes.Shape.STRAIGHT, Vector2i(16, 12), Vector2i(16, 21), bounds)
	assert_fn.call(RoadShapes.meet(stub, world.road_graph) == stub, "Road preview: a road that crosses and goes one tile past stays as drawn")

	ghost.clear()
	assert_fn.call(not ghost.visible and ghost.shown_tiles == 0, "Road preview: putting the tool away hides it")
	ghost.free()
