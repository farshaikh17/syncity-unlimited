class_name TestAutoBridge
extends RefCounted
## One road tool: a road over water becomes a bridge and a road through a hill a tunnel by itself, on flat land it stays on the ground.


static func _level_land(world: SimWorld, x0: int, x1: int, h: float) -> void:
	for x: int in range(x0, x1 + 1):
		for y: int in range(world.height + 1):
			world.terrain.set_corner_height(x, y, h)


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.milestones.unlock_all()
	world.funds = 5000000
	world.terrain.heights.fill(2.0)
	var rg: RoadGraph = world.road_graph
	var flat: Array[Vector2i] = TilePicking.axis_line_to_tiles(Vector2i(2, 5), Vector2i(10, 5), Rect2i(0, 0, 64, 64))
	assert_fn.call(RoadBuilder.resolve_level(world, flat, "road", "auto") == RoadGraph.LEVEL_GROUND, "Auto keeps a road on flat land on the ground")

	_level_land(world, 20, 30, -6.0) # a river
	var across: Array[Vector2i] = TilePicking.axis_line_to_tiles(Vector2i(14, 10), Vector2i(36, 10), Rect2i(0, 0, 64, 64))
	assert_fn.call(RoadBuilder.resolve_level(world, across, "road", "auto") == RoadGraph.LEVEL_BRIDGE, "Auto builds a bridge over water")
	assert_fn.call(RoadBuilder.resolve_level(world, across, "road", "ground") == RoadGraph.LEVEL_GROUND, "A chosen level is still obeyed")
	var funds: int = world.funds
	var ok: bool = RoadBuilder.place(world, {"start": Vector2i(14, 10), "end": Vector2i(36, 10), "road_type": "road", "level": "auto"})
	assert_fn.call(ok and rg.get_level(Vector2i(25, 10)) == RoadGraph.LEVEL_BRIDGE and world.funds < funds, "The auto road is placed as a bridge and charged: %s" % world.last_action_error)

	_level_land(world, 20, 30, 2.0)
	_level_land(world, 20, 30, 40.0) # a ridge too tall to level
	var through: Array[Vector2i] = TilePicking.axis_line_to_tiles(Vector2i(14, 30), Vector2i(36, 30), Rect2i(0, 0, 64, 64))
	assert_fn.call(RoadBuilder.resolve_level(world, through, "road", "auto") == RoadGraph.LEVEL_TUNNEL, "Auto digs a tunnel through a hill")
	var ok2: bool = RoadBuilder.place(world, {"start": Vector2i(14, 30), "end": Vector2i(36, 30), "road_type": "road", "level": "auto"})
	assert_fn.call(ok2 and rg.get_level(Vector2i(25, 30)) == RoadGraph.LEVEL_TUNNEL, "The auto road is placed as a tunnel: %s" % world.last_action_error)
	assert_fn.call(ToolState.new().road_level == "auto", "Auto is the tool's default")
