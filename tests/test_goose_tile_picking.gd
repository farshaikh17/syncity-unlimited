class_name TestGooseTilePicking extends RefCounted
## Tests for sim/tile_picking.gd: ray_to_tile(), rect_between(), rect_to_tiles(), axis_line_to_tiles().

static func run(assert_fn: Callable) -> void:
	var sim_dir = DirAccess.open("res://sim")
	if sim_dir != null:
		load("res://sim/noise_pollution.gd")
		for f in sim_dir.get_files():
			if f.ends_with(".gd") and f != "noise_pollution.gd" and f != "sim_world.gd":
				load("res://sim/" + f)
		load("res://sim/sim_world.gd")
		sim_dir = null

	# 1. rect_between() returns a Rect2i
	var r: Rect2i = TilePicking.rect_between(Vector2i(0, 0), Vector2i(10, 10), Rect2i(0, 0, 100, 100))
	assert_fn.call(r is Rect2i, "TilePicking: rect_between() returns a Rect2i")

	# 2. rect_to_tiles() returns an Array
	var tiles: Array = TilePicking.rect_to_tiles(Vector2i(0, 0), Vector2i(2, 2), Rect2i(0, 0, 100, 100))
	assert_fn.call(tiles is Array, "TilePicking: rect_to_tiles() returns an Array")

	# 3. axis_line_to_tiles() returns an Array
	var line: Array = TilePicking.axis_line_to_tiles(Vector2i(0, 0), Vector2i(5, 0), Rect2i(0, 0, 100, 100))
	assert_fn.call(line is Array, "TilePicking: axis_line_to_tiles() returns an Array")

	# 4. rect_between() clamps to bounds
	var r2: Rect2i = TilePicking.rect_between(Vector2i(-5, -5), Vector2i(105, 105), Rect2i(0, 0, 100, 100))
	assert_fn.call(r2.position.x >= 0 and r2.position.y >= 0, "TilePicking: rect_between() clamps position to bounds")

	# 5. rect_to_tiles() with same start and end returns one tile
	var single: Array = TilePicking.rect_to_tiles(Vector2i(3, 3), Vector2i(3, 3), Rect2i(0, 0, 100, 100))
	assert_fn.call(single.size() == 1, "TilePicking: rect_to_tiles() same point returns 1 tile")

	# 6. axis_line_to_tiles() horizontal line returns multiple tiles
	assert_fn.call(line.size() >= 2, "TilePicking: axis_line_to_tiles() horizontal line returns multiple tiles")

	# 7. axis_line_to_tiles() vertical line
	var vline: Array = TilePicking.axis_line_to_tiles(Vector2i(3, 0), Vector2i(3, 5), Rect2i(0, 0, 100, 100))
	assert_fn.call(vline.size() >= 2, "TilePicking: axis_line_to_tiles() vertical line returns multiple tiles")

	# 8. ray_to_tile() returns a Vector2i
	var v: Vector2i = TilePicking.ray_to_tile(Vector3(0, 0, 0), Vector3(1, 0, 0), null, 8000.0)
	assert_fn.call(v is Vector2i, "TilePicking: ray_to_tile() returns a Vector2i")

