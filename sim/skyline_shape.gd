class_name SkylineShape
extends RefCounted

# GDScript not run in Godot
# Syncity Unlimited - Worker H Job 7: SkylineShape
# Deterministic skyline height envelope by distance to centre, stations, sub-centres, and water.

const TILE_SIZE_M: float = 8.0
const MAX_DIST_TILES: float = 10000.0
const MAX_CITY_POP: int = 2000000
const POP_MIN_TALL: int = 5000
const POP_FULL_SKYLINE: int = 200000
const POP_MIN_SCALE: float = 0.25
const POP_MAX_SCALE: float = 1.15

const MIN_HEIGHT_M: float = 6.0
const ABSOLUTE_MAX_HEIGHT_M: float = 280.0

const CENTRE_RADIUS_TILES: float = 45.0
const BASE_OUTSKIRTS_RATIO: float = 0.28

const STATION_RADIUS_TILES: float = 18.0
const STATION_PEAK_BOOST: float = 0.42

const WATER_STEPBACK_TILES: float = 4.0
const WATER_RIDGE_END_TILES: float = 14.0
const WATER_EDGE_MIN_MULT: float = 0.55
const WATER_EDGE_MAX_MULT: float = 0.85
const WATER_RIDGE_BONUS: float = 0.12

const LANDMARK_CHANCE: float = 0.03
const LANDMARK_BONUS_MULT: float = 1.18
const MICRO_VARIATION_PCT: float = 0.10
const TARGET_TO_MAX_RATIO: float = 0.82
const MASK32: int = 0xFFFFFFFF

const BASE_HEIGHT_M: Dictionary = {
	"homes": [12.0, 36.0, 110.0],
	"shops": [10.0, 28.0, 75.0],
	"offices": [14.0, 44.0, 160.0],
	"industry": [14.0, 24.0, 36.0],
}

const FLOOR_HEIGHT_M: Dictionary = {
	"homes": 3.2,
	"shops": 4.0,
	"offices": 4.0,
	"industry": 5.0,
}

const WEALTH_CROWN_MULT: Array[float] = [1.0, 1.03, 1.08]


static func det_hash(a: int, b: int, c: int, seed_val: int) -> int:
	var x: int = (seed_val & MASK32) ^ 0x9E3779B9
	x = ((x ^ (a & MASK32)) * 0x85EBCA6B) & MASK32
	x = ((x ^ (x >> 13)) ^ (b & MASK32)) & MASK32
	x = (x * 0xC2B2AE35) & MASK32
	x = ((x ^ (x >> 16)) ^ (c & MASK32)) & MASK32
	x = ((x ^ (x >> 15)) * 0x2C1B3C6D) & MASK32
	x = (x ^ (x >> 12)) & MASK32
	return x


static func hash_unit(a: int, b: int, c: int, seed_val: int) -> float:
	return float(det_hash(a, b, c, seed_val) & 0xFFFFFF) / 16777216.0


static func _sanitize_dist(d: float, neg_means_absent: bool) -> float:
	if not is_finite(d):
		return MAX_DIST_TILES
	if d < 0.0:
		return MAX_DIST_TILES if neg_means_absent else 0.0
	if d > MAX_DIST_TILES:
		return MAX_DIST_TILES
	return d


static func _pop_skyline_scale(city_population: int) -> float:
	var pop: int = clampi(city_population, 0, MAX_CITY_POP)
	if pop <= 0:
		return POP_MIN_SCALE
	if pop <= POP_MIN_TALL:
		var t_small: float = float(pop) / float(POP_MIN_TALL)
		return POP_MIN_SCALE + 0.10 * t_small
	if pop <= POP_FULL_SKYLINE:
		var t_mid: float = log(float(pop) / float(POP_MIN_TALL)) / log(float(POP_FULL_SKYLINE) / float(POP_MIN_TALL))
		return 0.35 + 0.65 * t_mid
	var extra: float = log(float(pop) / float(POP_FULL_SKYLINE)) / log(float(MAX_CITY_POP) / float(POP_FULL_SKYLINE))
	return minf(POP_MAX_SCALE, 1.0 + (POP_MAX_SCALE - 1.0) * extra)


static func compute_skyline_limit(
	tile_x: int,
	tile_y: int,
	kind: String,
	density: int,
	wealth: int,
	dist_centre_tiles: float,
	dist_station_tiles: float,
	dist_water_tiles: float,
	city_population: int,
	secondary_nodes: Array[Dictionary] = [],
	seed_val: int = 0
) -> Dictionary:
	if not BASE_HEIGHT_M.has(kind):
		return {
			"max_height_m": 0.0,
			"target_height_m": 0.0,
			"max_floors": 0,
			"skyline_zone": "invalid",
			"is_high_point": false,
			"pop_scale": 0.0,
		}

	var dens: int = clampi(density, 0, 2)
	var wlth: int = clampi(wealth, 0, 2)
	var d_centre: float = _sanitize_dist(dist_centre_tiles, false)
	var d_station: float = _sanitize_dist(dist_station_tiles, true)
	var d_water: float = _sanitize_dist(dist_water_tiles, true)

	var kind_heights: Array = BASE_HEIGHT_M[kind]
	var base_h: float = float(kind_heights[dens])
	var floor_h: float = float(FLOOR_HEIGHT_M[kind])
	var pop_scale: float = _pop_skyline_scale(city_population)

	if dens == 0:
		var jitter: float = 1.0 + (hash_unit(tile_x, tile_y, 11, seed_val) * 2.0 - 1.0) * (MICRO_VARIATION_PCT * 0.5)
		var low_max: float = clampf(base_h * jitter, MIN_HEIGHT_M, ABSOLUTE_MAX_HEIGHT_M)
		var low_target: float = maxf(MIN_HEIGHT_M, low_max * TARGET_TO_MAX_RATIO)
		return {
			"max_height_m": snappedf(low_max, 0.01),
			"target_height_m": snappedf(low_target, 0.01),
			"max_floors": maxi(1, int(low_max / floor_h)),
			"skyline_zone": "waterfront_step" if d_water < WATER_STEPBACK_TILES else "low_rise",
			"is_high_point": false,
			"pop_scale": snappedf(pop_scale, 0.001),
		}

	var c_norm: float = d_centre / CENTRE_RADIUS_TILES
	var centre_core: float = exp(-(c_norm * c_norm))
	var centre_factor: float = BASE_OUTSKIRTS_RATIO + (1.0 - BASE_OUTSKIRTS_RATIO) * centre_core

	var station_boost: float = 0.0
	if d_station < STATION_RADIUS_TILES:
		var s_norm: float = d_station / STATION_RADIUS_TILES
		station_boost = STATION_PEAK_BOOST * exp(-(s_norm * s_norm) * 2.2)

	var node_boost: float = 0.0
	for node: Dictionary in secondary_nodes:
		var nx: float = float(node.get("x", 0.0))
		var ny: float = float(node.get("y", 0.0))
		var rad: float = float(node.get("radius_tiles", 20.0))
		var strength: float = float(node.get("strength", 0.5))
		if not (is_finite(nx) and is_finite(ny) and is_finite(rad) and is_finite(strength)):
			continue
		if rad <= 0.0 or strength <= 0.0:
			continue
		var dx: float = float(tile_x) - nx
		var dy: float = float(tile_y) - ny
		var dist_sq: float = dx * dx + dy * dy
		var contrib: float = minf(1.0, strength) * exp(-dist_sq / (rad * rad))
		if contrib > node_boost:
			node_boost = contrib

	var peak_factor: float = maxf(centre_factor, BASE_OUTSKIRTS_RATIO + (1.0 - BASE_OUTSKIRTS_RATIO) * node_boost)
	var st_weight: float = 0.75 if kind != "industry" else 0.20
	peak_factor = minf(1.38, peak_factor + station_boost * st_weight)

	var water_mult: float = 1.0
	var water_zone: String = ""
	if d_water < WATER_STEPBACK_TILES:
		var w_t: float = d_water / WATER_STEPBACK_TILES
		water_mult = WATER_EDGE_MIN_MULT + (WATER_EDGE_MAX_MULT - WATER_EDGE_MIN_MULT) * w_t
		water_zone = "waterfront_step"
	elif d_water <= WATER_RIDGE_END_TILES and (kind == "offices" or kind == "homes"):
		var mid: float = (WATER_STEPBACK_TILES + WATER_RIDGE_END_TILES) * 0.5
		var span: float = (WATER_RIDGE_END_TILES - WATER_STEPBACK_TILES) * 0.5
		var ridge_t: float = 1.0 - absf(d_water - mid) / maxf(0.001, span)
		water_mult = 1.0 + WATER_RIDGE_BONUS * maxf(0.0, ridge_t)
		water_zone = "water_ridge"

	var var_u: float = hash_unit(tile_x, tile_y, 23, seed_val)
	var micro_mult: float = 1.0 + (var_u * 2.0 - 1.0) * MICRO_VARIATION_PCT
	var crown_mult: float = WEALTH_CROWN_MULT[wlth] if dens == 2 else 1.0

	var is_high_point: bool = false
	var landmark_mult: float = 1.0
	if dens == 2 and (kind == "offices" or kind == "homes") and (centre_core > 0.55 or station_boost > 0.25 or node_boost > 0.55):
		is_high_point = true
		if hash_unit(tile_x, tile_y, 97, seed_val) < LANDMARK_CHANCE:
			landmark_mult = LANDMARK_BONUS_MULT

	var eff_pop_scale: float = pop_scale if dens == 2 else (0.55 + 0.45 * minf(1.0, pop_scale))
	var raw_h: float = base_h * eff_pop_scale * peak_factor * water_mult * crown_mult * micro_mult * landmark_mult
	var max_h: float = clampf(raw_h, MIN_HEIGHT_M, ABSOLUTE_MAX_HEIGHT_M)
	var target_h: float = maxf(MIN_HEIGHT_M, max_h * TARGET_TO_MAX_RATIO)

	var zone_label: String = "outer"
	if not water_zone.is_empty():
		zone_label = water_zone
	elif centre_core > 0.60:
		zone_label = "cbd_peak"
	elif station_boost > 0.20 or node_boost > 0.50:
		zone_label = "station_peak"
	elif centre_core > 0.20:
		zone_label = "midtown"

	return {
		"max_height_m": snappedf(max_h, 0.01),
		"target_height_m": snappedf(target_h, 0.01),
		"max_floors": maxi(1, int(max_h / floor_h)),
		"skyline_zone": zone_label,
		"is_high_point": is_high_point,
		"pop_scale": snappedf(pop_scale, 0.001),
	}
