class_name TreeRows
extends RefCounted

# GDScript not run in Godot
# Syncity Unlimited - Worker H Job 12: TreeRows
# Deterministic street-tree species selection, spacing, door/lamp/crossing gaps, and seasonal colours.

const TILE_SIZE_M: float = 8.0
const MIN_FOOTPATH_FOR_TREES_M: float = 2.2
const MAX_SEGMENT_LENGTH_M: float = 500.0
const EDGE_MARGIN_M: float = 3.5
const DOOR_CLEARANCE_M: float = 2.6
const LAMP_CLEARANCE_M: float = 3.2
const CROSSING_CLEARANCE_M: float = 3.5
const NUDGE_OFFSET_M: float = 1.3
const MIN_TREE_TO_TREE_M: float = 5.5
const MAX_TREES_PER_SEGMENT: int = 80
const MASK32: int = 0xFFFFFFFF

const WEALTH_SPACING_MULT: Array[float] = [1.14, 1.0, 0.90]
const VALID_ROAD_TYPES: Dictionary = {
	"local": true,
	"avenue": true,
	"boulevard": true,
	"pedestrian": true,
	"waterfront": true,
	"industrial_road": true,
	"highway": true,
}
const VALID_SEASONS: Dictionary = {
	"spring": true,
	"summer": true,
	"autumn": true,
	"winter": true,
}

const TREE_SPECIES: Dictionary = {
	"london_plane": {
		"spacing_m": 11.0, "min_width_m": 3.2, "height_m": 13.5, "canopy_r_m": 4.2, "evergreen": false,
		"colours": {"spring": "#79A853", "summer": "#4B7F3B", "autumn": "#C2923A", "winter": "#6E6254"},
		"foliage": {"spring": 0.78, "summer": 1.00, "autumn": 0.72, "winter": 0.08},
		"blossom": {"spring": 0.0, "summer": 0.0, "autumn": 0.0, "winter": 0.0},
	},
	"linden": {
		"spacing_m": 9.5, "min_width_m": 2.6, "height_m": 10.5, "canopy_r_m": 3.4, "evergreen": false,
		"colours": {"spring": "#84B55C", "summer": "#538840", "autumn": "#D4A838", "winter": "#6A5F52"},
		"foliage": {"spring": 0.80, "summer": 1.00, "autumn": 0.75, "winter": 0.06},
		"blossom": {"spring": 0.15, "summer": 0.0, "autumn": 0.0, "winter": 0.0},
	},
	"ornamental_cherry": {
		"spacing_m": 8.0, "min_width_m": 2.2, "height_m": 6.8, "canopy_r_m": 2.6, "evergreen": false,
		"colours": {"spring": "#E8B4C4", "summer": "#5C8E47", "autumn": "#C96A3B", "winter": "#695A52"},
		"foliage": {"spring": 0.88, "summer": 0.96, "autumn": 0.70, "winter": 0.05},
		"blossom": {"spring": 0.85, "summer": 0.0, "autumn": 0.0, "winter": 0.0},
	},
	"hornbeam": {
		"spacing_m": 8.5, "min_width_m": 2.2, "height_m": 8.2, "canopy_r_m": 2.1, "evergreen": false,
		"colours": {"spring": "#7AA957", "summer": "#4E813E", "autumn": "#B88B36", "winter": "#73634E"},
		"foliage": {"spring": 0.76, "summer": 0.98, "autumn": 0.80, "winter": 0.18},
		"blossom": {"spring": 0.0, "summer": 0.0, "autumn": 0.0, "winter": 0.0},
	},
	"silver_birch": {
		"spacing_m": 8.5, "min_width_m": 2.4, "height_m": 9.8, "canopy_r_m": 2.5, "evergreen": false,
		"colours": {"spring": "#92BF68", "summer": "#64994B", "autumn": "#DEC046", "winter": "#8B877E"},
		"foliage": {"spring": 0.74, "summer": 0.92, "autumn": 0.68, "winter": 0.05},
		"blossom": {"spring": 0.0, "summer": 0.0, "autumn": 0.0, "winter": 0.0},
	},
	"coastal_pine": {
		"spacing_m": 10.5, "min_width_m": 2.6, "height_m": 11.2, "canopy_r_m": 3.3, "evergreen": true,
		"colours": {"spring": "#47784C", "summer": "#3B6A42", "autumn": "#3D6744", "winter": "#355B3D"},
		"foliage": {"spring": 0.95, "summer": 1.00, "autumn": 0.96, "winter": 0.90},
		"blossom": {"spring": 0.0, "summer": 0.0, "autumn": 0.0, "winter": 0.0},
	},
	"hardy_ash": {
		"spacing_m": 12.0, "min_width_m": 2.8, "height_m": 11.0, "canopy_r_m": 3.5, "evergreen": false,
		"colours": {"spring": "#779E54", "summer": "#4D753D", "autumn": "#A68C3B", "winter": "#676056"},
		"foliage": {"spring": 0.72, "summer": 0.94, "autumn": 0.65, "winter": 0.06},
		"blossom": {"spring": 0.0, "summer": 0.0, "autumn": 0.0, "winter": 0.0},
	},
}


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


static func pick_street_species(
	street_id: int,
	road_type: String,
	footpath_width_m: float,
	frontage_kind: String,
	wealth: int,
	seed_val: int = 0
) -> String:
	if road_type == "highway" or footpath_width_m < MIN_FOOTPATH_FOR_TREES_M:
		return "none"

	var wlth: int = clampi(wealth, 0, 2)
	var candidates: Array = []
	if road_type == "waterfront" or frontage_kind == "waterfront":
		candidates = ["coastal_pine", "silver_birch"]
	elif road_type == "industrial_road" or frontage_kind == "industry":
		candidates = ["hardy_ash", "hornbeam"]
	elif road_type == "boulevard":
		candidates = ["london_plane", "linden"] if footpath_width_m >= 3.2 else ["linden", "hornbeam"]
	elif road_type == "pedestrian" or frontage_kind == "shops":
		candidates = ["hornbeam", "ornamental_cherry"] if wlth >= 1 else ["hornbeam"]
	elif frontage_kind == "offices" or frontage_kind == "station":
		candidates = ["hornbeam", "linden", "london_plane"]
	elif frontage_kind == "park" or frontage_kind == "school":
		candidates = ["linden", "silver_birch", "london_plane", "ornamental_cherry"]
	else:
		if wlth == 2:
			candidates = ["ornamental_cherry", "linden", "silver_birch"]
		elif wlth == 1:
			candidates = ["linden", "silver_birch", "hornbeam"]
		else:
			candidates = ["hardy_ash", "hornbeam", "linden"]

	var fitting: Array[String] = []
	for sp: String in candidates:
		var spec_d: Dictionary = TREE_SPECIES[sp]
		if float(spec_d["min_width_m"]) <= footpath_width_m:
			fitting.append(sp)
	if fitting.is_empty() and footpath_width_m >= 2.2:
		fitting.append("hornbeam")
	if fitting.is_empty():
		return "none"
	return fitting[det_hash(street_id, 19, 53, seed_val) % fitting.size()]


static func _is_clear(
	pos_m: float,
	doors: PackedFloat32Array,
	lamps: PackedFloat32Array,
	crossings: PackedFloat32Array
) -> bool:
	for d: float in doors:
		if is_finite(d) and absf(pos_m - d) < DOOR_CLEARANCE_M:
			return false
	for lp: float in lamps:
		if is_finite(lp) and absf(pos_m - lp) < LAMP_CLEARANCE_M:
			return false
	for cr: float in crossings:
		if is_finite(cr) and absf(pos_m - cr) < CROSSING_CLEARANCE_M:
			return false
	return true


static func generate_tree_row(
	segment_id: int,
	street_id: int,
	road_type: String,
	footpath_width_m: float,
	length_m: float,
	frontage_kind: String,
	wealth: int,
	season: String,
	door_positions_m: PackedFloat32Array = PackedFloat32Array(),
	lamp_positions_m: PackedFloat32Array = PackedFloat32Array(),
	crossing_positions_m: PackedFloat32Array = PackedFloat32Array(),
	seed_val: int = 0
) -> Dictionary:
	if not VALID_ROAD_TYPES.has(road_type) or not VALID_SEASONS.has(season):
		return {"valid": false, "species": "none", "season": season, "colour_hex": "", "foliage_density_01": 0.0, "blossom_01": 0.0, "trees": []}
	if not (is_finite(footpath_width_m) and is_finite(length_m)):
		return {"valid": false, "species": "none", "season": season, "colour_hex": "", "foliage_density_01": 0.0, "blossom_01": 0.0, "trees": []}
	if length_m <= EDGE_MARGIN_M * 2.0 or footpath_width_m < MIN_FOOTPATH_FOR_TREES_M or road_type == "highway":
		return {"valid": true, "species": "none", "season": season, "colour_hex": "", "foliage_density_01": 0.0, "blossom_01": 0.0, "trees": []}

	var seg_len: float = minf(length_m, MAX_SEGMENT_LENGTH_M)
	var wlth: int = clampi(wealth, 0, 2)
	var species: String = pick_street_species(street_id, road_type, footpath_width_m, frontage_kind, wlth, seed_val)
	if species == "none":
		return {"valid": true, "species": "none", "season": season, "colour_hex": "", "foliage_density_01": 0.0, "blossom_01": 0.0, "trees": []}

	var spec: Dictionary = TREE_SPECIES[species]
	var spacing: float = maxf(MIN_TREE_TO_TREE_M, float(spec["spacing_m"]) * WEALTH_SPACING_MULT[wlth])
	var base_h: float = float(spec["height_m"])
	var base_r: float = float(spec["canopy_r_m"])
	var colours: Dictionary = spec["colours"]
	var foliage: Dictionary = spec["foliage"]
	var blossom: Dictionary = spec["blossom"]
	var colour_hex: String = String(colours[season])
	var foliage_01: float = float(foliage[season])
	var blossom_01: float = float(blossom[season])

	var trees: Array[Dictionary] = []
	var last_pos: float = -1000.0
	var start_m: float = EDGE_MARGIN_M + hash_unit(segment_id, 3, 7, seed_val) * minf(2.0, spacing * 0.25)
	var end_m: float = seg_len - EDGE_MARGIN_M
	var pos: float = start_m
	var slot_idx: int = 0
	var offsets: Array[float] = [0.0, NUDGE_OFFSET_M, -NUDGE_OFFSET_M]

	while pos <= end_m and trees.size() < MAX_TREES_PER_SEGMENT:
		var chosen_pos: float = -1.0
		for offset: float in offsets:
			var cand: float = pos + offset
			if cand < EDGE_MARGIN_M or cand > end_m:
				continue
			if cand - last_pos < MIN_TREE_TO_TREE_M:
				continue
			if _is_clear(cand, door_positions_m, lamp_positions_m, crossing_positions_m):
				chosen_pos = cand
				break

		if chosen_pos >= 0.0:
			var scale_var: float = 0.88 + hash_unit(segment_id, slot_idx, 31, seed_val) * 0.24
			var tint_var: float = snappedf((hash_unit(segment_id, slot_idx, 67, seed_val) * 2.0 - 1.0) * 0.04, 0.001)
			trees.append({
				"pos_m": snappedf(chosen_pos, 0.01),
				"height_m": snappedf(base_h * scale_var, 0.01),
				"canopy_r_m": snappedf(base_r * scale_var, 0.01),
				"colour_hex": colour_hex,
				"tint_shift": tint_var,
				"foliage_density_01": foliage_01,
				"blossom_01": blossom_01,
			})
			last_pos = chosen_pos

		pos += spacing
		slot_idx += 1

	return {
		"valid": true,
		"species": species,
		"season": season,
		"colour_hex": colour_hex,
		"foliage_density_01": foliage_01,
		"blossom_01": blossom_01,
		"trees": trees,
	}
