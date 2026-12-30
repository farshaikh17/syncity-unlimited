class_name LandGen
extends RefCounted
## Random land with real variety (V3-500): mountains, hills, river valleys, coasts, islands and lakes. The height is a function
## of the place alone, also far outside the map, so the land goes on naturally beyond the edge and a map that grows keeps the
## same landscape. There is one water level, so rivers lie at sea level and their valleys fall towards them. Pure simulation.

const TYPES: Array[String] = ["valley", "coast", "islands", "mountains", "lakes", "plains", "flat"]
const NAMES: Dictionary = {"valley": "River valley", "coast": "Sea coast", "islands": "Islands", "mountains": "Mountain valley",
	"lakes": "Lake country", "plains": "Gentle plains", "flat": "Flat land", "mumbai": "Mumbai (real map)"}
## A tile that rises more than this from its lowest to its highest corner is too steep to build on.
const MAX_BUILD_RISE: float = 3.0

var type: String
var size: Vector2i
var _span: float
var _sea_dir: Vector2
var _low: FastNoiseLite
var _hill: FastNoiseLite
var _ridge: FastNoiseLite
var _edge: FastNoiseLite
var _river_at: float
var _river_phase: float
var _trib_at: float
var _trib_side: float
var _bend: float
var _turns: float


func _init(p_seed: int, p_type: String, p_size: Vector2i) -> void:
	type = p_type if TYPES.has(p_type) else type_for_seed(p_seed)
	size = p_size
	_span = float(mini(size.x, size.y))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = p_seed * 7919 + 31 + TYPES.find(type) * 101
	_sea_dir = Vector2.from_angle(float(rng.randi() % 4) * PI * 0.5 + rng.randf_range(-0.25, 0.25))
	_river_at = rng.randf_range(0.10, 0.22) * (1.0 if rng.randf() < 0.5 else -1.0)
	_river_phase = rng.randf() * TAU
	_trib_at = rng.randf_range(-0.2, 0.15)
	_trib_side = -signf(_river_at)
	_bend = rng.randf_range(0.05, 0.11)
	_turns = rng.randf_range(4.5, 9.0)
	_low = _noise(p_seed, 0.011, 2)
	_hill = _noise(p_seed + 17, 0.012, 3)
	_ridge = _noise(p_seed + 41, 0.0085, 3)
	_edge = _noise(p_seed + 99, 0.014, 3)


static func type_for_seed(p_seed: int) -> String:
	return TYPES[posmod(hash(p_seed), 5)]


static func _noise(p_seed: int, freq: float, octaves: int) -> FastNoiseLite:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = p_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	n.fractal_octaves = octaves
	return n


## Height in metres of the corner at (gx, gy), in tiles of the map as it was made.
func height(gx: int, gy: int) -> float:
	# Explicitly flat everywhere, including neighbouring land and later purchases.
	# Do not change the existing seeded random-map distribution.
	if type == "flat":
		return 2.4
	var x: float = float(gx)
	var y: float = float(gy)
	var p: Vector2 = Vector2(x - size.x * 0.5, y - size.y * 0.5)
	var u: float = p.dot(_sea_dir) / _span # towards the sea, -0.5 to 0.5 inside the map
	var v: float = p.dot(_sea_dir.orthogonal()) / _span
	var away: float = smoothstep(0.10, 0.34, p.length() / _span) # keeps the middle gentle, for the first town
	var h: float = 2.4 + _low.get_noise_2d(x, y) * 1.6
	var rolling: float = maxf(0.0, _hill.get_noise_2d(x, y) + 0.15)
	var ridge: float = 1.0 - absf(_ridge.get_noise_2d(x, y))
	ridge = ridge * ridge * ridge
	var wobble: float = _edge.get_noise_2d(x, y)
	match type:
		"plains":
			h += rolling * 12.0 * away
		"valley":
			h += rolling * 34.0 * away
			h += ridge * 62.0 * smoothstep(0.12, 0.55, -u + wobble * 0.15)
		"mountains":
			h += rolling * 22.0 * away
			h += (ridge * 80.0 + 10.0) * smoothstep(0.16, 0.44, absf(v - _river_at) + wobble * 0.10) * (0.35 + 0.65 * away)
		"coast":
			h += rolling * 30.0 * away
			h += ridge * 55.0 * smoothstep(0.18, 0.55, -u + wobble * 0.2)
		"lakes":
			h += rolling * 32.0 * away
			h += ridge * 40.0 * smoothstep(0.30, 0.60, absf(v) + wobble * 0.15)
		"islands":
			h += rolling * 30.0 * away + ridge * 30.0 * away
	if type == "islands":
		h = _islands(h, p / _span, x, y)
	elif type == "lakes":
		var lake: float = _edge.get_noise_2d(x * 0.55 + 300.0, y * 0.55) - 0.22 - 0.3 * (1.0 - away)
		h = lerpf(h, 0.7, smoothstep(-0.16, 0.0, lake))
		if lake > 0.0:
			h = -minf(6.0, 1.0 + lake * 30.0)
	if type != "islands" and type != "lakes" and type != "plains":
		var shore: float = 0.34 if type == "coast" else 0.47
		h = _sea(h, (u - shore - wobble * 0.11) * _span)
	if type != "islands":
		h = _river(h, u, v, wobble)
	return h


## Cuts the sea in where `past` (tiles beyond the shore line) is positive, with a low beach behind it.
func _sea(h: float, past: float) -> float:
	if past > 0.0:
		return -minf(8.0, 1.0 + past * 0.2)
	return lerpf(h, 0.8, smoothstep(-22.0, -3.0, past))


func _islands(h: float, q: Vector2, x: float, y: float) -> float:
	var main: float = 0.40 - q.length() + _edge.get_noise_2d(x, y) * 0.22
	var others: float = _edge.get_noise_2d(x * 0.8 + 700.0, y * 0.8) - 0.32
	var land: float = maxf(main, others * 0.6) * _span # tiles inland, roughly
	# A sound cuts the main island in two, so ships and ferries have somewhere to go.
	var sound: float = (absf(q.y - _river_at + 0.05 * sin(q.x * 9.0 + _river_phase))) * _span - 5.0
	land = minf(land, sound)
	if land <= 0.0:
		return -minf(8.0, 1.0 - land * 0.25)
	return lerpf(0.8, h, smoothstep(2.0, 26.0, land))


## A river from one end of the map to the other, wider towards the sea, in a valley whose sides rise gently.
func _river(h: float, u: float, v: float, wobble: float) -> float:
	var centre: float = _river_at + _bend * sin(u * _turns + _river_phase) + 0.03 * sin(u * _turns * 2.6 + _river_phase * 2.0) + _low.get_noise_2d(u * _span * 0.7, 900.0) * 0.06 + wobble * 0.012
	var half: float = 2.4 + 3.0 * clampf(u + 0.6, 0.0, 1.2)
	var d: float = absf(v - centre) * _span
	h = _channel(h, d, half)
	# A smaller stream that joins it from the middle of the map's far side.
	var run: float = (v - centre) * _trib_side
	if run > 0.0 and (type == "valley" or type == "mountains" or type == "coast"):
		var line: float = _trib_at - run * 0.45 + 0.03 * sin(run * 16.0 + _river_phase)
		h = _channel(h, absf(u - line) * _span * 0.91, 2.2)
	return h


func _channel(h: float, d: float, half: float) -> float:
	if d <= half:
		return minf(h, -2.0 - 2.0 * (1.0 - d / half))
	var bank: float = 9.0 + maxf(0.0, h) * 1.3
	if d >= half + bank:
		return h
	return minf(h, lerpf(0.8, h, smoothstep(0.0, 1.0, (d - half) / bank)))


## Fills a terrain; `origin` is where its first corner lies on the landscape.
func fill(terrain: TerrainMap, origin: Vector2i) -> void:
	var stride: int = terrain.width + 1
	for cy: int in range(terrain.height + 1):
		for cx: int in range(terrain.width + 1):
			terrain.heights[cy * stride + cx] = height(origin.x + cx, origin.y + cy)


## Gives a brand new, still empty city this land. `p_type` is one of TYPES, "" to let the seed choose, or "mumbai".
## The climate of a generated map: Mumbai is wet, everything else follows the seed.
static func climate_for_type(type: String, p_seed: int) -> String:
	if type == "mumbai":
		return "wet"
	return RegionLand.climate_for_seed(p_seed)


static func apply(world: SimWorld, p_type: String) -> void:
	var t: String = p_type
	if t != "mumbai" and not TYPES.has(t):
		t = type_for_seed(world.seed_value)
	world.wide.land_gen = {"type": t, "seed": world.seed_value, "size": Vector2i(world.width, world.height), "origin": Vector2i.ZERO}
	var land: RefCounted = source(world.wide.land_gen)
	land.call("fill", world.terrain, Vector2i.ZERO)
	world.wide.climate = climate_for_type(t, world.seed_value)
	world.wide.weather.set_climate(world.wide.climate)
	world.apply_land_rules()
	TerrainTools.commit_change(world, {Vector2i(0, 0): true, Vector2i(world.width - 1, world.height - 1): true})


## The landscape a saved "land_gen" entry describes: anything with height(x, y) and fill(terrain, origin).
static func source(spec: Dictionary) -> RefCounted:
	if str(spec.get("type", "")) == "mumbai":
		return MumbaiLand.shared()
	return LandGen.new(int(spec.get("seed", 1)), str(spec.get("type", "")), spec.get("size", Vector2i(256, 256)) as Vector2i)


## Share of the tiles that are dry and not too steep, sampled every `step` tiles.
static func buildable_share(terrain: TerrainMap, step: int = 4) -> float:
	var good: int = 0
	var total: int = 0
	for y: int in range(0, terrain.height, step):
		for x: int in range(0, terrain.width, step):
			total += 1
			if not terrain.is_water_tile(x, y) and terrain.tile_rise(x, y) <= MAX_BUILD_RISE:
				good += 1
	return float(good) / float(maxi(1, total))
