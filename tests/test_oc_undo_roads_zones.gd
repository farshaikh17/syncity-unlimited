class_name TestOCUndoRoadsZones
extends RefCounted
## V3-824 undo_roads_zones: roads and zoning cost what they say and undo back to the same map
## and money; bulldozing removes what it touches and is part of undo, so it can be taken back.

static func _city() -> SimWorld:
	var world: SimWorld = SimWorld.new(5, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 1_000_000
	world.milestones.unlock_all()
	return world


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	var start: int = world.funds
	var u: UndoHistory = world.undo_history

	assert_fn.call(world.command_bus.place_road(Vector2i(10, 40), Vector2i(30, 40), "street"), "Undo roads zones: a road is built")
	var after_road: int = world.funds
	var road_tiles: int = world.road_graph.road_tiles.size()
	assert_fn.call(after_road < start and road_tiles > 0 and u.can_undo(), "Undo roads zones: the road costs money and can be undone")
	u.undo()
	assert_fn.call(world.road_graph.road_tiles.size() == 0, "Undo roads zones: undo removes the road")
	assert_fn.call(world.funds == start, "Undo roads zones: undo gives the money back (%d vs %d)" % [world.funds, start])

	var before_zone: int = world.funds
	assert_fn.call(world.command_bus.zone_area(Rect2i(10, 41, 20, 3), Zones.Type.RESIDENTIAL_LOW), "Undo roads zones: a zone is painted")
	var after_zone: int = world.funds
	var zoned: int = 0
	for y: int in range(41, 44):
		for x: int in range(10, 30):
			if int(world.zone_layer.get_value(x, y)) == Zones.Type.RESIDENTIAL_LOW:
				zoned += 1
	assert_fn.call(zoned > 0 and u.can_undo(), "Undo roads zones: the zone paints land and can be undone")
	u.undo()
	var left: int = 0
	for y: int in range(41, 44):
		for x: int in range(10, 30):
			if int(world.zone_layer.get_value(x, y)) != Zones.Type.NONE:
				left += 1
	assert_fn.call(left == 0, "Undo roads zones: undo clears the zone (%d left)" % left)
	assert_fn.call(world.funds == before_zone, "Undo roads zones: undo gives the zone money back (%d vs %d)" % [world.funds, before_zone])

	# Bulldozing removes what it touches and is part of undo, so it can be taken back.
	assert_fn.call(world.command_bus.place_road(Vector2i(10, 40), Vector2i(30, 40), "street"), "Undo roads zones: another road is built")
	var steps_before: int = u.undo_count()
	var road_tiles_before: int = world.road_graph.road_tiles.size()
	assert_fn.call(world.command_bus.bulldoze(Rect2i(10, 40, 21, 1)), "Undo roads zones: bulldozing removes the road")
	assert_fn.call(world.road_graph.road_tiles.size() == 0, "Undo roads zones: bulldozing clears the road tiles")
	assert_fn.call(u.undo_count() == steps_before + 1, "Undo roads zones: bulldozing is an undo step")
	u.undo()
	assert_fn.call(world.road_graph.road_tiles.size() == road_tiles_before, "Undo roads zones: undo brings the bulldozed road back")
	assert_fn.call(u.can_redo(), "Undo roads zones: the undone bulldoze can be redone")
