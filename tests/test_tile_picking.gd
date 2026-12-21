class_name TestTilePicking
extends RefCounted
## Unit tests for TilePicking rect/line helpers, ray-to-tile, and ToolState transitions.


static func run(assert_fn: Callable) -> void:
	_test_rect_to_tiles(assert_fn)
	_test_axis_line_to_tiles(assert_fn)
	_test_ray_to_tile(assert_fn)
	_test_tool_state_machine(assert_fn)


static func _test_rect_to_tiles(assert_fn: Callable) -> void:
	var bounds: Rect2i = Rect2i(0, 0, 16, 16)
	var single: Array[Vector2i] = TilePicking.rect_to_tiles(Vector2i(4, 5), Vector2i(4, 5), bounds)
	assert_fn.call(single.size() == 1 and single[0] == Vector2i(4, 5), "rect_to_tiles single tile returns 1 tile")

	var forward: Array[Vector2i] = TilePicking.rect_to_tiles(Vector2i(1, 2), Vector2i(3, 3), bounds)
	assert_fn.call(forward.size() == 6 and forward[0] == Vector2i(1, 2) and forward[5] == Vector2i(3, 3), "rect_to_tiles forward drag returns 3x2 tiles")

	var reverse: Array[Vector2i] = TilePicking.rect_to_tiles(Vector2i(3, 3), Vector2i(1, 2), bounds)
	assert_fn.call(reverse == forward, "rect_to_tiles reverse drag matches forward rect")

	var clipped: Array[Vector2i] = TilePicking.rect_to_tiles(Vector2i(-2, 0), Vector2i(1, 1), bounds)
	assert_fn.call(clipped.size() == 4, "rect_to_tiles clips to map bounds")


static func _test_axis_line_to_tiles(assert_fn: Callable) -> void:
	var bounds: Rect2i = Rect2i(0, 0, 16, 16)
	var horiz: Array[Vector2i] = TilePicking.axis_line_to_tiles(Vector2i(2, 5), Vector2i(6, 6), bounds)
	assert_fn.call(horiz.size() == 5 and horiz[4] == Vector2i(6, 5), "axis_line_to_tiles snaps horizontal drag")
	var vert: Array[Vector2i] = TilePicking.axis_line_to_tiles(Vector2i(3, 8), Vector2i(4, 5), bounds)
	assert_fn.call(vert.size() == 4 and vert[3] == Vector2i(3, 5), "axis_line_to_tiles snaps reverse vertical drag")


static func _test_ray_to_tile(assert_fn: Callable) -> void:
	var terrain: TerrainMap = TerrainMap.new(16, 16, 8.0, 16, 0.0)
	var origin: Vector3 = Vector3(28.0, 50.0, 36.0)
	var dir: Vector3 = Vector3(0.0, -1.0, 0.0)
	var hit: Vector2i = TilePicking.ray_to_tile(origin, dir, terrain)
	assert_fn.call(hit == Vector2i(3, 4), "ray_to_tile straight down hits expected tile (3, 4)")
	var miss: Vector2i = TilePicking.ray_to_tile(origin, Vector3(0.0, 1.0, 0.0), terrain)
	assert_fn.call(miss == Vector2i(-1, -1), "ray_to_tile upward ray returns (-1, -1)")


static func _test_tool_state_machine(assert_fn: Callable) -> void:
	var ts: ToolState = ToolState.new()
	var bounds: Rect2i = Rect2i(0, 0, 16, 16)
	assert_fn.call(ts.mode == ToolState.Mode.NONE, "ToolState starts in NONE mode")
	ts.set_mode(ToolState.Mode.ZONE)
	ts.begin_drag(Vector2i(2, 2))
	ts.update_hover(Vector2i(4, 3))
	assert_fn.call(ts.is_dragging and ts.get_preview_tiles(bounds).size() == 6, "ToolState ZONE drag previews 3x2 tiles")
	ts.set_mode(ToolState.Mode.BULLDOZE)
	assert_fn.call(not ts.is_dragging and ts.mode == ToolState.Mode.BULLDOZE, "ToolState mode switch cancels active drag")
