class_name TilePicking
extends RefCounted
## Pure ray-to-tile picking and rectangle/line tile list helpers.


static func ray_to_tile(ray_origin: Vector3, ray_dir: Vector3, terrain: TerrainMap, max_dist: float = 8000.0) -> Vector2i:
	if terrain == null or ray_dir.length_squared() < 0.000001:
		return Vector2i(-1, -1)
	var dir: Vector3 = ray_dir.normalized()
	if dir.y >= -0.001:
		return Vector2i(-1, -1)

	var step: float = terrain.tile_size * 0.5
	var prev_t: float = 0.0
	var t: float = step
	var hit_t: float = -1.0

	while t <= max_dist:
		var pos: Vector3 = ray_origin + dir * t
		var tile: Vector2i = terrain.world_to_tile(pos)
		var ground_y: float = terrain.get_tile_height(tile.x, tile.y) if terrain.in_tile_bounds(tile.x, tile.y) else terrain.sea_level
		if pos.y <= ground_y:
			hit_t = _refine_hit(ray_origin, dir, prev_t, t, terrain)
			break
		prev_t = t
		t += step

	if hit_t < 0.0:
		hit_t = (terrain.sea_level - ray_origin.y) / dir.y
		if hit_t < 0.0 or hit_t > max_dist:
			return Vector2i(-1, -1)

	var hit_tile: Vector2i = terrain.world_to_tile(ray_origin + dir * hit_t)
	return hit_tile if terrain.in_tile_bounds(hit_tile.x, hit_tile.y) else Vector2i(-1, -1)


static func _refine_hit(origin: Vector3, dir: Vector3, lo: float, hi: float, terrain: TerrainMap) -> float:
	var a: float = lo
	var b: float = hi
	for _i: int in range(8):
		var mid: float = (a + b) * 0.5
		var pos: Vector3 = origin + dir * mid
		var tile: Vector2i = terrain.world_to_tile(pos)
		var ground_y: float = terrain.get_tile_height(tile.x, tile.y) if terrain.in_tile_bounds(tile.x, tile.y) else terrain.sea_level
		if pos.y <= ground_y:
			b = mid
		else:
			a = mid
	return (a + b) * 0.5


static func rect_between(a: Vector2i, b: Vector2i, bounds: Rect2i) -> Rect2i:
	var min_x: int = mini(a.x, b.x)
	var min_y: int = mini(a.y, b.y)
	var max_x: int = maxi(a.x, b.x)
	var max_y: int = maxi(a.y, b.y)
	var raw: Rect2i = Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
	return raw.intersection(bounds)


static func rect_to_tiles(a: Vector2i, b: Vector2i, bounds: Rect2i) -> Array[Vector2i]:
	var clipped: Rect2i = rect_between(a, b, bounds)
	var result: Array[Vector2i] = []
	if not clipped.has_area():
		return result
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			result.append(Vector2i(x, y))
	return result


static func axis_line_to_tiles(start: Vector2i, end: Vector2i, bounds: Rect2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var dx: int = end.x - start.x
	var dy: int = end.y - start.y
	if absi(dx) >= absi(dy):
		var step_x: int = 1 if dx >= 0 else -1
		for x: int in range(start.x, end.x + step_x, step_x):
			var pt: Vector2i = Vector2i(x, start.y)
			if bounds.has_point(pt):
				result.append(pt)
	else:
		var step_y: int = 1 if dy >= 0 else -1
		for y: int in range(start.y, end.y + step_y, step_y):
			var pt: Vector2i = Vector2i(start.x, y)
			if bounds.has_point(pt):
				result.append(pt)
	return result
