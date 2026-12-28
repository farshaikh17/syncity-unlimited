class_name WaterEdge
extends RefCounted

# GDScript not run in Godot
# Syncity Unlimited - Worker H Job 13: WaterEdge
# Deterministic shoreline classification (beach, promenade, quay, harbour_wall, reeds) and small items.

const TILE_SIZE_M: float = 8.0
const MAX_LENGTH_M: float = 500.0
const MAX_SLOPE: float = 90.0
const MAX_DEPTH_M: float = 100.0
const MAX_PROPS_PER_SEGMENT: int = 80
const EDGE_MARGIN_M: float = 2.5

const BEACH_MAX_SLOPE_DEG: float = 11.0
const BEACH_MAX_DEPTH_M: float = 3.5
const HARBOUR_MIN_DEPTH_M: float = 4.0
const QUAY_MIN_DEPTH_M: float = 2.2
const REEDS_MAX_SLOPE_DEG: float = 14.0
const REEDS_MAX_DEPTH_M: float = 2.5

const EDGE_BASE_WIDTH_M: Dictionary = {
	"beach": 10.0,
	"promenade": 5.5,
	"quay": 6.0,
	"harbour_wall": 4.5,
	"reeds": 4.0,
}

const WEALTH_PROP_MULT: Array[float] = [0.85, 1.0, 1.18]
const VALID_WATER_TYPES: Dictionary = {"river": true, "lake": true, "sea": true, "canal": true}
const VALID_ADJ_KINDS: Dictionary = {"none": true, "park": true, "homes": true, "shops": true, "offices": true, "industry": true, "port": true, "station": true, "plaza": true}
const MASK32: int = 0xFFFFFFFF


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


static func _classify_edge(
	water_type: String,
	adjacent_kind: String,
	slope_deg: float,
	water_depth_m: float,
	density: int,
	wealth: int,
	has_road_adjacent: bool,
	is_sheltered: bool
) -> String:
	if adjacent_kind == "port":
		return "harbour_wall"
	if adjacent_kind == "industry":
		return "harbour_wall" if water_depth_m >= HARBOUR_MIN_DEPTH_M else "quay"

	if water_type == "canal":
		if adjacent_kind == "shops" or adjacent_kind == "offices" or adjacent_kind == "plaza" or adjacent_kind == "station" or (has_road_adjacent and wealth >= 1):
			return "promenade"
		return "quay"

	if adjacent_kind == "shops" or adjacent_kind == "offices" or adjacent_kind == "plaza" or adjacent_kind == "station":
		if density >= 2 and water_depth_m >= QUAY_MIN_DEPTH_M and adjacent_kind == "offices":
			return "quay"
		return "promenade"

	if (water_type == "sea" or water_type == "lake") and slope_deg <= BEACH_MAX_SLOPE_DEG and water_depth_m <= BEACH_MAX_DEPTH_M:
		if adjacent_kind == "none" or adjacent_kind == "park" or (adjacent_kind == "homes" and density == 0):
			if water_type == "lake" and is_sheltered and adjacent_kind == "none" and slope_deg <= 6.0:
				return "reeds"
			return "beach"

	if (adjacent_kind == "none" or adjacent_kind == "park") and not has_road_adjacent and slope_deg <= REEDS_MAX_SLOPE_DEG and water_depth_m <= REEDS_MAX_DEPTH_M:
		if water_type == "river" or water_type == "lake" or is_sheltered:
			return "reeds"

	if has_road_adjacent and (adjacent_kind == "homes" or adjacent_kind == "park"):
		return "promenade"

	if water_depth_m >= HARBOUR_MIN_DEPTH_M and (density >= 2 or water_type == "sea"):
		return "harbour_wall"
	if density >= 1 or has_road_adjacent:
		return "quay"
	return "reeds" if water_depth_m <= REEDS_MAX_DEPTH_M else "quay"


static func _add_even_props(
	props: Array[Dictionary],
	kind: String,
	start_m: float,
	end_m: float,
	spacing_m: float,
	lateral_m: float,
	segment_id: int,
	seed_val: int,
	prob: float = 1.0
) -> void:
	if end_m < start_m or spacing_m <= 0.0:
		return
	var pos: float = start_m
	var idx: int = 0
	while pos <= end_m and props.size() < MAX_PROPS_PER_SEGMENT:
		if prob >= 1.0 or hash_unit(segment_id, idx, kind.length(), seed_val) < prob:
			props.append({
				"kind": kind,
				"pos_m": snappedf(pos, 0.01),
				"lateral_m": snappedf(lateral_m, 0.01),
			})
		pos += spacing_m
		idx += 1


static func generate_water_edge(
	segment_id: int,
	length_m: float,
	water_type: String,
	adjacent_kind: String,
	slope_deg: float,
	water_depth_m: float,
	density: int,
	wealth: int,
	has_road_adjacent: bool = true,
	is_sheltered: bool = false,
	seed_val: int = 0
) -> Dictionary:
	if not VALID_WATER_TYPES.has(water_type) or not VALID_ADJ_KINDS.has(adjacent_kind):
		return {"valid": false, "edge_type": "invalid", "edge_width_m": 0.0, "has_railing": false, "props": []}
	if not (is_finite(length_m) and is_finite(slope_deg) and is_finite(water_depth_m)):
		return {"valid": false, "edge_type": "invalid", "edge_width_m": 0.0, "has_railing": false, "props": []}
	if length_m <= 0.0:
		return {"valid": true, "edge_type": "none", "edge_width_m": 0.0, "has_railing": false, "props": []}

	var seg_len: float = minf(length_m, MAX_LENGTH_M)
	var sl: float = clampf(slope_deg, 0.0, MAX_SLOPE)
	var dep: float = clampf(water_depth_m, 0.0, MAX_DEPTH_M)
	var dens: int = clampi(density, 0, 2)
	var wlth: int = clampi(wealth, 0, 2)

	var edge_type: String = _classify_edge(water_type, adjacent_kind, sl, dep, dens, wlth, has_road_adjacent, is_sheltered)
	var edge_width: float = float(EDGE_BASE_WIDTH_M[edge_type])
	var has_railing: bool = edge_type == "promenade" or (edge_type == "quay" and (adjacent_kind == "homes" or adjacent_kind == "shops" or adjacent_kind == "park" or adjacent_kind == "plaza" or adjacent_kind == "station"))

	var props: Array[Dictionary] = []
	var start_m: float = minf(EDGE_MARGIN_M, seg_len * 0.5)
	var end_m: float = maxf(start_m, seg_len - start_m)
	var w_mult: float = WEALTH_PROP_MULT[wlth]

	if edge_type == "beach":
		_add_even_props(props, "beach_umbrella", start_m + 1.0, end_m, 11.0 / w_mult, 4.5, segment_id, seed_val, 0.72)
		_add_even_props(props, "lifeguard_tower", start_m + 6.0, end_m, 48.0, 6.8, segment_id, seed_val, 0.90)
		_add_even_props(props, "driftwood", start_m + 2.5, end_m, 17.0, 1.8, segment_id, seed_val, 0.45)
		_add_even_props(props, "shower_post", start_m + 4.0, end_m, 34.0, 8.8, segment_id, seed_val, 0.80)
		_add_even_props(props, "bin", start_m + 3.0, end_m, 24.0, 8.6, segment_id, seed_val, 0.85)
	elif edge_type == "promenade":
		_add_even_props(props, "lamp", start_m, end_m, 14.0, 0.8, segment_id, seed_val, 1.0)
		_add_even_props(props, "railing_post", start_m, end_m, 4.0, 0.25, segment_id, seed_val, 1.0)
		_add_even_props(props, "bench", start_m + 3.5, end_m, 12.0 / w_mult, 1.6, segment_id, seed_val, 0.85)
		_add_even_props(props, "flower_planter", start_m + 7.0, end_m, 16.0 / w_mult, 2.8, segment_id, seed_val, 0.55 if wlth >= 1 else 0.25)
		_add_even_props(props, "bin", start_m + 5.0, end_m, 22.0, 1.8, segment_id, seed_val, 0.90)
		if wlth == 2:
			_add_even_props(props, "telescope", start_m + 10.0, end_m, 40.0, 0.7, segment_id, seed_val, 0.60)
	elif edge_type == "quay":
		_add_even_props(props, "bollard", start_m, end_m, 6.0, 0.45, segment_id, seed_val, 1.0)
		_add_even_props(props, "lamp", start_m + 2.0, end_m, 18.0, 1.4, segment_id, seed_val, 1.0)
		_add_even_props(props, "lifebuoy_ring", start_m + 8.0, end_m, 28.0, 0.7, segment_id, seed_val, 0.85)
		_add_even_props(props, "mooring_cleat", start_m + 3.0, end_m, 12.0, 0.3, segment_id, seed_val, 0.80)
		if adjacent_kind == "shops" or adjacent_kind == "plaza" or adjacent_kind == "park" or adjacent_kind == "homes":
			_add_even_props(props, "bench", start_m + 6.0, end_m, 20.0, 2.6, segment_id, seed_val, 0.65)
	elif edge_type == "harbour_wall":
		_add_even_props(props, "heavy_bollard", start_m, end_m, 8.0, 0.6, segment_id, seed_val, 1.0)
		_add_even_props(props, "rubber_fender", start_m + 2.0, end_m, 6.0, 0.0, segment_id, seed_val, 0.90)
		_add_even_props(props, "high_mast_lamp", start_m + 4.0, end_m, 26.0, 2.4, segment_id, seed_val, 1.0)
		_add_even_props(props, "lifebuoy_ring", start_m + 10.0, end_m, 30.0, 0.9, segment_id, seed_val, 0.85)
		_add_even_props(props, "cargo_crate", start_m + 5.0, end_m, 16.0, 3.2, segment_id, seed_val, 0.55)
	else:
		_add_even_props(props, "reed_clump", start_m, end_m, 3.5, 0.6, segment_id, seed_val, 0.92)
		_add_even_props(props, "water_stone", start_m + 1.5, end_m, 7.0, 1.3, segment_id, seed_val, 0.58)
		_add_even_props(props, "wild_shrub", start_m + 2.0, end_m, 9.5, 2.8, segment_id, seed_val, 0.50)
		_add_even_props(props, "duck_post", start_m + 8.0, end_m, 36.0, 0.9, segment_id, seed_val, 0.35)

	return {
		"valid": true,
		"edge_type": edge_type,
		"edge_width_m": edge_width,
		"has_railing": has_railing,
		"props": props,
	}
