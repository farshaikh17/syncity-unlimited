class_name RegionLand
extends RefCounted
## One landscape for the whole region (V3-30). The height of every corner is a function of its place in the region, so two
## plots that touch share the same corner heights along the border, rivers and hills carry on across it, and the region map is
## drawn from the very same numbers. Pure simulation.

const CELL_TILES: int = 128
const BASE: float = 2.0
const HILL_MAX: float = 14.0
const WATER_DEPTH: float = -8.0

var region_seed: int
var _hills: FastNoiseLite
var _plains: FastNoiseLite
var _river: FastNoiseLite


func _init(p_region_seed: int) -> void:
	region_seed = p_region_seed
	_hills = FastNoiseLite.new()
	_hills.seed = p_region_seed
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_hills.frequency = 0.0075
	_hills.fractal_octaves = 3
	_plains = FastNoiseLite.new()
	_plains.seed = p_region_seed + 17
	_plains.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_plains.frequency = 0.0035
	_river = FastNoiseLite.new()
	_river.seed = p_region_seed + 99
	_river.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_river.frequency = 0.0055


## Height of the corner at region tile coordinates (gx, gy), in meters above the base.
func height(gx: int, gy: int) -> float:
	var n: float = _hills.get_noise_2d(float(gx), float(gy))
	var plain: float = smoothstep(-0.5, 0.1, _plains.get_noise_2d(float(gx), float(gy)))
	var amp: float = HILL_MAX * (0.07 + 0.93 * (1.0 - plain))
	var h: float = BASE + n * amp
	if n < -0.5:
		h = lerpf(h, lerpf(BASE, WATER_DEPTH, clampf((-0.5 - n) / 0.3, 0.0, 1.0)), 0.9)
	var rv: float = absf(_river.get_noise_2d(float(gx), float(gy)))
	if rv < 0.028:
		var carve: float = 1.0 - smoothstep(0.008, 0.028, rv)
		h = lerpf(h, -3.0, carve)
	return h


## Fills a terrain with the part of the region that starts at `origin` (region tile coordinates).
func fill(terrain: TerrainMap, origin: Vector2i) -> void:
	var stride: int = terrain.width + 1
	for cy: int in range(terrain.height + 1):
		for cx: int in range(terrain.width + 1):
			terrain.heights[cy * stride + cx] = height(origin.x + cx, origin.y + cy)


## Gives a brand new, still empty city the land of its plot.
func apply(world: SimWorld, origin: Vector2i) -> void:
	fill(world.terrain, origin)
	TerrainTools.commit_change(world, {Vector2i(0, 0): true, Vector2i(world.width - 1, world.height - 1): true})
	world.wide.terrain_changed.emit(Rect2i(0, 0, world.width, world.height))


## Share of the tiles of a rectangle that are dry and fairly flat, sampled every `step` tiles: how much of the plot can be built on.
func buildable_share(origin: Vector2i, size: Vector2i, step: int = 8) -> float:
	var good: int = 0
	var total: int = 0
	for y: int in range(0, size.y, step):
		for x: int in range(0, size.x, step):
			var h0: float = height(origin.x + x, origin.y + y)
			var h1: float = height(origin.x + x + step, origin.y + y)
			var h2: float = height(origin.x + x, origin.y + y + step)
			total += 1
			if h0 > 0.6 and absf(h1 - h0) < 3.5 and absf(h2 - h0) < 3.5:
				good += 1
	return float(good) / float(maxi(1, total))
