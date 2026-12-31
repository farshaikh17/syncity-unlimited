class_name TerrainMap
extends RefCounted
## Pure simulation terrain heightmap: corner elevations, water mask, and tile/world conversions.

var width: int
var height: int
var tile_size: float
var chunk_size: int
var sea_level: float
var heights: PackedFloat32Array = PackedFloat32Array()
## Tiles that rise more than this cannot be built on. Endless for land made before V3-500, so old cities keep every plot.
var max_build_rise: float = INF
## One byte a tile, 1 outside the city limits of a land with its own shape. Empty: the whole map is the city. Not saved, it
## follows from the region (RegionNatural.outside_mask).
var outside: PackedByteArray = PackedByteArray()
## Hot ground tiles where geothermal plants can be built. Computed from terrain features,
## not stored in saves: old saves get it added on load without terrain changes.
var hot_ground: PackedByteArray = PackedByteArray()


func _init(p_width: int = 256, p_height: int = 256, p_tile_size: float = 8.0, p_chunk_size: int = 32, p_sea_level: float = 0.0) -> void:
	width = maxi(1, p_width)
	height = maxi(1, p_height)
	tile_size = maxf(0.5, p_tile_size)
	chunk_size = maxi(1, p_chunk_size)
	sea_level = p_sea_level
	heights.resize((width + 1) * (height + 1))
	heights.fill(2.0)
	hot_ground.resize((width + 1) * (height + 1))
	hot_ground.fill(0)


func generate_from_seed(p_seed: int, cfg: Dictionary = {}) -> void:
	var base_elev: float = float(cfg.get("base_elevation", 2.0))
	var hill_max: float = float(cfg.get("max_hill_height", 28.0))
	var water_depth: float = float(cfg.get("water_depth", -8.0))
	var flat_radius: float = float(cfg.get("flat_center_radius", 44.0))
	var freq: float = float(cfg.get("noise_frequency", 0.012))

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = p_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = freq
	noise.fractal_octaves = 3

	var cx_center: float = float(width) * 0.5
	var cy_center: float = float(height) * 0.5
	var max_dist: float = maxf(1.0, Vector2(cx_center, cy_center).length())

	for cy: int in range(height + 1):
		var row_offset: int = cy * (width + 1)
		for cx: int in range(width + 1):
			var dist: float = Vector2(float(cx) - cx_center, float(cy) - cy_center).length()
			var blend: float = clampf((dist - flat_radius) / maxf(1.0, max_dist - flat_radius), 0.0, 1.0)
			var n: float = noise.get_noise_2d(float(cx), float(cy))
			var h: float = base_elev + n * hill_max * (0.15 + 0.85 * blend)
			if n < -0.35 and dist > flat_radius * 0.7:
				h = lerpf(base_elev, water_depth, clampf((-0.35 - n) / 0.45, 0.0, 1.0))
			heights[row_offset + cx] = h


func in_tile_bounds(tx: int, ty: int) -> bool:
	return tx >= 0 and tx < width and ty >= 0 and ty < height


func get_corner_height(cx: int, cy: int) -> float:
	var clamped_x: int = clampi(cx, 0, width)
	var clamped_y: int = clampi(cy, 0, height)
	return heights[clamped_y * (width + 1) + clamped_x]


func set_corner_height(cx: int, cy: int, value: float) -> void:
	if cx < 0 or cx > width or cy < 0 or cy > height:
		return
	heights[cy * (width + 1) + cx] = value


func get_tile_height(tx: int, ty: int) -> float:
	var h00: float = get_corner_height(tx, ty)
	var h10: float = get_corner_height(tx + 1, ty)
	var h01: float = get_corner_height(tx, ty + 1)
	var h11: float = get_corner_height(tx + 1, ty + 1)
	return (h00 + h10 + h01 + h11) * 0.25


func is_water_tile(tx: int, ty: int) -> bool:
	if not in_tile_bounds(tx, ty):
		return false
	return get_tile_height(tx, ty) < sea_level


## True when this tile is hot ground where a geothermal plant can be built.
func is_hot_ground(tx: int, ty: int) -> bool:
	if not in_tile_bounds(tx, ty):
		return false
	return hot_ground[ty * (width + 1) + tx] == 1


## Mark this tile as hot ground (or not).
func set_hot_ground(tx: int, ty: int, value: bool) -> void:
	if tx < 0 or tx > width or ty < 0 or ty > height:
		return
	hot_ground[ty * (width + 1) + tx] = 1 if value else 0


func tile_to_world(tx: int, ty: int, sample_height: bool = true) -> Vector3:
	var wx: float = (float(tx) + 0.5) * tile_size
	var wz: float = (float(ty) + 0.5) * tile_size
	var wy: float = get_tile_height(tx, ty) if sample_height else sea_level
	return Vector3(wx, wy, wz)


func world_to_tile(world_pos: Vector3) -> Vector2i:
	return Vector2i(floori(world_pos.x / tile_size), floori(world_pos.z / tile_size))


func get_chunk_count_x() -> int:
	return ceili(float(width) / float(chunk_size))


func get_chunk_count_y() -> int:
	return ceili(float(height) / float(chunk_size))


## Metres between the lowest and the highest corner of a tile.
func tile_rise(tx: int, ty: int) -> float:
	var a: float = get_corner_height(tx, ty)
	var b: float = get_corner_height(tx + 1, ty)
	var c: float = get_corner_height(tx, ty + 1)
	var d: float = get_corner_height(tx + 1, ty + 1)
	return maxf(maxf(a, b), maxf(c, d)) - minf(minf(a, b), minf(c, d))


func is_outside_limits(tx: int, ty: int) -> bool:
	return not outside.is_empty() and in_tile_bounds(tx, ty) and outside[ty * width + tx] != 0


func is_too_steep(tx: int, ty: int) -> bool:
	return max_build_rise < INF and tile_rise(tx, ty) > max_build_rise


## The best place to start a town: dry, fairly flat land, as close to the middle as possible.
func find_start_tile() -> Vector2i:
	const REACH: int = 16
	const STEP: int = 4
	var middle: Vector2i = Vector2i(width / 2, height / 2)
	var best: Vector2i = middle
	var best_score: float = INF
	for y: int in range(mini(REACH, height / 2), maxi(height - REACH, height / 2 + 1), STEP):
		for x: int in range(mini(REACH, width / 2), maxi(width - REACH, width / 2 + 1), STEP):
			var score: float = Vector2(x - middle.x, y - middle.y).length() * 0.25
			var base: float = get_tile_height(x, y)
			for oy: int in range(-REACH, REACH + 1, STEP):
				for ox: int in range(-REACH, REACH + 1, STEP):
					if not in_tile_bounds(x + ox, y + oy):
						continue
					var h: float = get_tile_height(x + ox, y + oy)
					score += 4.0 if h < sea_level + 0.6 else minf(2.0, absf(h - base) * 0.12)
			if score < best_score:
				best_score = score
				best = Vector2i(x, y)
	return best


func to_bytes() -> PackedByteArray:
	return heights.to_byte_array()
