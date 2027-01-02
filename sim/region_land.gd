class_name RegionLand
extends RefCounted
## One landscape for the whole region (V3-30). The height of every corner is a function of its place in the region, so two
## plots that touch share the same corner heights along the border, rivers and hills carry on across it, and the region map is
## drawn from the very same numbers. Pure simulation.

const CELL_TILES: int = 128
const BASE: float = 2.0
const HILL_MAX: float = 14.0
const WATER_DEPTH: float = -8.0
## Reserved seed and landscape version for the real Mumbai DEM; old region seeds keep their land.
const MUMBAI_SEED: int = 15010001
const MUMBAI_VERSION: int = 3
## Generic made-up land for the nine-plot region (see RegionLayout).
const GENERIC_VERSION: int = 4
## The random region of the menu map: coast, rivers, curving routes and lands of many shapes (RegionNatural).
const NATURAL_VERSION: int = 5
const MUMBAI_SCALE: float = 1.25
const MUMBAI_REGION_CENTER_X: float = 512.0
const MUMBAI_DATA_CENTER_X: float = 256.0

var region_seed: int
## 1: old gentle land; 2: varied procedural land; 3: real Mumbai DEM.
var version: int
var _ridge: FastNoiseLite
var _coast: FastNoiseLite
var _hills: FastNoiseLite
var _plains: FastNoiseLite
var _river: FastNoiseLite
var _natural: RegionNatural
## Forests of the region: 1 where the ground is wooded, 0 elsewhere. Drawn from
## the same seed as the hills and rivers, so every plot sees the same forest the
## region map draws. Kept out of the plots and the highway/railway corridors.
var forests: GridLayer


func _init(p_region_seed: int, p_version: int = 1) -> void:
	region_seed = p_region_seed
	version = p_version
	_ridge = LandGen._noise(p_region_seed + 41, 0.0085, 3)
	_coast = LandGen._noise(p_region_seed + 7, 0.011, 3)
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
	## Forest cover of the whole region, in tiles. Plots and the highway/railway
	## corridors stay clear; forests grow on the drier, hillier ground between.
	if p_version == NATURAL_VERSION:
		_natural = RegionNatural.of(p_region_seed)
		return
	var size: int = 1792
	forests = GridLayer.new(size, size, GridLayer.DataType.BYTE, 0)
	for gy in range(size):
		for gx in range(size):
			var n: float = _hills.get_noise_2d(float(gx), float(gy))
			var p: float = _plains.get_noise_2d(float(gx), float(gy))
			var r: float = absf(_river.get_noise_2d(float(gx), float(gy)))
			var m: float = 0.0
			if n > 0.2 and p < 0.05 and r > 0.08:
				m = 1.0
			forests.set_value(gx, gy, m)


## Height of the corner at region tile coordinates (gx, gy), in meters above the base.
func height(gx: int, gy: int) -> float:
	if version == MUMBAI_VERSION:
		var source: MumbaiLand = MumbaiLand.shared()
		return source.height(roundi((gx - MUMBAI_REGION_CENTER_X) * MUMBAI_SCALE + MUMBAI_DATA_CENTER_X), roundi(gy * MUMBAI_SCALE))
	if version == NATURAL_VERSION:
		return _natural.height(gx, gy)
	if version == GENERIC_VERSION:
		return _height_4(gx, gy)
	if version >= 2:
		return _height_2(gx, gy)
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


## 1 inside a plot and the land it may buy, falling to 0 over 60 tiles: cities get gentle land, the land between gets drama.
func _plot_mask(x: float, y: float) -> float:
	var c: float = float(RegionLand.CELL_TILES)
	var c_tiles: float = c
	var best: float = 0.0
	for i: int in range(9):
		var r: Rect2i = RegionLayout.plot_rect(i)
		var rect: Rect2 = Rect2(Vector2(r.position) * c, Vector2(r.size) * c).grow(c)
		var dx: float = maxf(maxf(rect.position.x - x, x - rect.end.x), 0.0)
		var dy: float = maxf(maxf(rect.position.y - y, y - rect.end.y), 0.0)
		best = maxf(best, 1.0 - smoothstep(0.0, 70.0, sqrt(dx * dx + dy * dy)))
	# The highway and the railway run over calm ground.
	for cc: int in RegionLayout.CORRIDOR_CELLS:
		var mid: float = (float(cc) + 0.5) * c_tiles
		best = maxf(best, 1.0 - smoothstep(30.0, 110.0, minf(absf(x - mid), absf(y - mid))))
	return best


func _height_4(gx: int, gy: int) -> float:
	var x: float = float(gx)
	var y: float = float(gy)
	var size: float = float(RegionLayout.TILES)
	var n: float = _hills.get_noise_2d(x, y)
	var plain: float = smoothstep(-0.45, 0.15, _plains.get_noise_2d(x, y))
	var mask: float = _plot_mask(x, y)
	var h: float = BASE + 0.5 + n * 2.4 + maxf(0.0, n + 0.1) * 80.0 * (1.0 - 0.5 * plain) * (1.0 - 0.8 * mask)
	# Hill country in the land between the cities.
	var rolling: float = 1.0 - absf(_ridge.get_noise_2d(x * 1.4 + 90.0, y * 1.4))
	h += rolling * rolling * 34.0 * (1.0 - mask) * (1.0 - 0.5 * plain)
	# Mountains in the north and along the east side, never inside a plot.
	var ridge: float = 1.0 - absf(_ridge.get_noise_2d(x, y))
	var north: float = 1.0 - smoothstep(0.0, 300.0, y + _coast.get_noise_2d(x * 0.5, y * 0.5) * 90.0)
	var east: float = smoothstep(size - 330.0, size - 40.0, x + _coast.get_noise_2d(y * 0.5, x * 0.5) * 80.0)
	h += ridge * ridge * ridge * 78.0 * maxf(north, east * 0.8) * (1.0 - mask)
	# The sea off the west and south edges, with bays.
	var west_edge: float = 105.0 + _coast.get_noise_2d(y, 300.0) * 55.0
	var south_edge: float = size - 105.0 + _coast.get_noise_2d(x, 900.0) * 55.0
	var past: float = maxf(west_edge - x, y - south_edge)
	if past > 0.0:
		return -minf(8.0, 1.0 + past * 0.22)
	h = lerpf(h, 0.9, smoothstep(-26.0, -2.0, past))
	# Two rivers run from the mountains to the sea, wider as they go.
	var down: float = clampf(y / size, 0.0, 1.0)
	for i: int in range(2):
		var at: float = (590.0 if i == 0 else 1330.0) + 85.0 * sin(y * 0.0042 + float(posmod(region_seed + i * 3, 7))) + _river.get_noise_2d(y * 0.7, 400.0 * float(i)) * 120.0
		var d: float = absf(x - at)
		var half: float = 3.0 + 4.5 * down
		if d <= half:
			return minf(h, -2.0 - 2.0 * (1.0 - d / half))
		var bank: float = 12.0 + maxf(0.0, h) * 1.1
		if d < half + bank:
			h = minf(h, lerpf(0.9, h, smoothstep(0.0, 1.0, (d - half) / bank)))
	return h


func _height_2(gx: int, gy: int) -> float:
	var x: float = float(gx)
	var y: float = float(gy)
	var n: float = _hills.get_noise_2d(x, y)
	var plain: float = smoothstep(-0.45, 0.15, _plains.get_noise_2d(x, y))
	var h: float = BASE + 0.4 + n * 2.0 + maxf(0.0, n + 0.2) * 34.0 * (1.0 - 0.85 * plain)
	# Mountain country in the north of the region.
	var ridge: float = 1.0 - absf(_ridge.get_noise_2d(x, y))
	var north: float = 1.0 - smoothstep(60.0, 330.0, y + _coast.get_noise_2d(x * 0.5, y * 0.5) * 120.0)
	h += ridge * ridge * ridge * 72.0 * north * (1.0 - 0.7 * plain)
	# The sea along the south, with bays.
	var past: float = y - 690.0 - _coast.get_noise_2d(x, y) * 75.0
	if past > 0.0:
		return -minf(8.0, 1.0 + past * 0.2)
	h = lerpf(h, 0.8, smoothstep(-24.0, -4.0, past))
	if n < -0.55:
		h = lerpf(h, -4.0, clampf((-0.55 - n) / 0.2, 0.0, 1.0))
	# Three rivers run from the mountains to the sea, wider as they go.
	var down: float = clampf(y / 700.0, 0.0, 1.0)
	for i: int in range(3):
		var at: float = 190.0 + 330.0 * i + 70.0 * sin(y * 0.011 + float(posmod(region_seed + i * 2, 7))) + _river.get_noise_2d(y * 0.7, 400.0 * i) * 110.0
		var d: float = absf(x - at)
		var half: float = 2.5 + 4.0 * down
		if d <= half:
			return minf(h, -2.0 - 2.0 * (1.0 - d / half))
		var bank: float = 10.0 + maxf(0.0, h) * 1.3
		if d < half + bank:
			h = minf(h, lerpf(0.8, h, smoothstep(0.0, 1.0, (d - half) / bank)))
	return h


## Convert geographical coordinates to the same region tile system as the DEM.
## Bounds from tools/maps/make_mumbai.py (Copernicus DEM).
static func mumbai_tile(latitude: float, longitude: float) -> Vector2i:
	var sx: float = (longitude - 72.765) / (72.995 - 72.765) * 512.0
	var sy: float = (19.300 - latitude) / (19.300 - 18.885) * 960.0
	return Vector2i(roundi((sx - MUMBAI_DATA_CENTER_X) / MUMBAI_SCALE + MUMBAI_REGION_CENTER_X), roundi(sy / MUMBAI_SCALE))


## Fills a terrain with the part of the region that starts at `origin` (region tile coordinates).
func fill(terrain: TerrainMap, origin: Vector2i) -> void:
	var stride: int = terrain.width + 1
	for cy: int in range(terrain.height + 1):
		for cx: int in range(terrain.width + 1):
			terrain.heights[cy * stride + cx] = height(origin.x + cx, origin.y + cy)


## The climate of a plot, drawn deterministically from the region seed.
static func climate_for_seed(region_seed: int) -> String:
	if region_seed == MUMBAI_SEED:
		return "wet"
	var fixed: String = RegionCatalog.climate_for_seed(region_seed)
	if fixed != "":
		return fixed
	var climates: Array[String] = ["temperate", "cold", "hot", "wet", "dry"]
	return climates[posmod(region_seed, climates.size())]


## Gives a brand new, still empty city the land of its plot.
func apply(world: SimWorld, origin: Vector2i) -> void:
	fill(world.terrain, origin)
	world.wide.region_land_version = version
	world.wide.climate = climate_for_seed(region_seed)
	world.wide.weather.set_climate(world.wide.climate)
	world.apply_land_rules()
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
			if version >= 2:
				# The same rule building uses: dry, and no more than LandGen.MAX_BUILD_RISE across a tile.
				var a: float = height(origin.x + x + 1, origin.y + y)
				var b: float = height(origin.x + x, origin.y + y + 1)
				var c: float = height(origin.x + x + 1, origin.y + y + 1)
				if h0 > 0.0 and maxf(maxf(h0, a), maxf(b, c)) - minf(minf(h0, a), minf(b, c)) <= LandGen.MAX_BUILD_RISE:
					good += 1
			elif h0 > 0.6 and absf(h1 - h0) < 3.5 and absf(h2 - h0) < 3.5:
				good += 1
	return float(good) / float(maxi(1, total))
