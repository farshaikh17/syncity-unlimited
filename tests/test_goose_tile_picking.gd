class_name TestGooseTilePicking
extends RefCounted
## More checks for sim/tile_picking.gd: edges, lines that leave the map, and rays that are slanted or useless.
## test_tile_picking.gd covers the plain cases. Tiles are 8 wide here.

const BOUNDS: Rect2i = Rect2i(0, 0, 16, 16)
const OFF: Vector2i = Vector2i(-1, -1)


static func run(check: Callable) -> void:
	_rects(check)
	_lines(check)
	_rays(check)


static func _rects(check: Callable) -> void:
	check.call(TilePicking.rect_between(Vector2i(5, 9), Vector2i(2, 4), BOUNDS) == Rect2i(2, 4, 4, 6), "Tile picking: a drag up and left gives the same area, both ends included")
	check.call(TilePicking.rect_between(Vector2i(14, 14), Vector2i(20, 20), BOUNDS) == Rect2i(14, 14, 2, 2), "Tile picking: a drag past the far corner is cut at the map edge")
	check.call(TilePicking.rect_to_tiles(Vector2i(20, 20), Vector2i(22, 22), BOUNDS).is_empty(), "Tile picking: a drag wholly off the map picks nothing")


static func _lines(check: Callable) -> void:
	var diagonal: Array[Vector2i] = TilePicking.axis_line_to_tiles(Vector2i(2, 2), Vector2i(5, 5), BOUNDS)
	check.call(diagonal == [Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)], "Tile picking: an exact diagonal becomes a row")
	var left: Array[Vector2i] = TilePicking.axis_line_to_tiles(Vector2i(2, 7), Vector2i(-3, 7), BOUNDS)
	check.call(left == [Vector2i(2, 7), Vector2i(1, 7), Vector2i(0, 7)], "Tile picking: a line stops at the map edge and keeps its direction")
	var one: Array[Vector2i] = TilePicking.axis_line_to_tiles(Vector2i(4, 4), Vector2i(4, 4), BOUNDS)
	check.call(one == [Vector2i(4, 4)], "Tile picking: a line without a drag is one tile")


static func _rays(check: Callable) -> void:
	var terrain: TerrainMap = TerrainMap.new(16, 16, 8.0, 16, 0.0)
	var slanted: Vector2i = TilePicking.ray_to_tile(Vector3(4.0, 40.0, 36.0), Vector3(1.0, -1.0, 0.0), terrain)
	check.call(slanted == Vector2i(5, 4), "Tile picking: a 45 degree ray lands as far along as it was high (%s)" % slanted)
	var long_dir: Vector2i = TilePicking.ray_to_tile(Vector3(4.0, 40.0, 36.0), Vector3(50.0, -50.0, 0.0), terrain)
	check.call(long_dir == slanted, "Tile picking: the length of the direction makes no difference")
	check.call(TilePicking.ray_to_tile(Vector3(28.0, 50.0, 36.0), Vector3(1.0, 0.0, 0.0), terrain) == OFF, "Tile picking: a level ray hits no tile")
	check.call(TilePicking.ray_to_tile(Vector3(28.0, 50.0, 36.0), Vector3.ZERO, terrain) == OFF, "Tile picking: no direction hits no tile")
	check.call(TilePicking.ray_to_tile(Vector3(400.0, 50.0, 36.0), Vector3.DOWN, terrain) == OFF, "Tile picking: looking down beside the map hits no tile")
	check.call(TilePicking.ray_to_tile(Vector3(28.0, 50.0, 36.0), Vector3.DOWN, terrain, 10.0) == OFF, "Tile picking: ground farther than the ray's reach is not picked")
	check.call(TilePicking.ray_to_tile(Vector3(28.0, 50.0, 36.0), Vector3.DOWN, null) == OFF, "Tile picking: without a map nothing is picked")
