class_name BuildingPicker
extends RefCounted

# GDScript not run in Godot
# Syncity Unlimited - Worker H Job 6: BuildingPicker
# Pure deterministic building selector for street cohesion + neighbour contrast + 4-plot non-repeat.

const TILE_SIZE_M: float = 8.0
const NO_REPEAT_PLOT_RADIUS: int = 4
const MAX_PLOT_TILES: int = 32
const MAX_HEIGHT_CAP_M: float = 1000.0

const COHESION_FAMILY_BONUS: float = 2.2
const COHESION_HEIGHT_BONUS: float = 1.2
const JARRING_HEIGHT_PENALTY: float = -1.5
const FOOTPRINT_FIT_WEIGHT: float = 1.5
const ADJACENT_SAME_COLOUR_PENALTY: float = -2.0
const NEARBY_SAME_COLOUR_PENALTY: float = -0.8
const ADJACENT_SAME_HEIGHT_PENALTY: float = -1.2
const HEIGHT_SIMILARITY_M: float = 1.5
const DETERMINISTIC_JITTER: float = 0.35
const MASK32: int = 0xFFFFFFFF

const COLOUR_TO_FAMILY: Dictionary = {
	"red_brick": "warm_masonry",
	"brown_brick": "warm_masonry",
	"terracotta": "warm_masonry",
	"dark_brick": "warm_masonry",
	"warm_cream": "light_plaster",
	"sandstone": "light_plaster",
	"white_stucco": "light_plaster",
	"olive_plaster": "light_plaster",
	"slate_grey": "cool_modern",
	"cool_glass": "cool_modern",
	"steel_blue": "cool_modern",
	"charcoal": "cool_modern",
	"concrete_grey": "industrial",
	"rust_metal": "industrial",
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


static func _get_family(bldg: Dictionary) -> String:
	var fam: String = String(bldg.get("palette_family", ""))
	if not fam.is_empty():
		return fam
	var col: String = String(bldg.get("colour", ""))
	return String(COLOUR_TO_FAMILY.get(col, "warm_masonry"))


static func _empty_result() -> Dictionary:
	return {
		"found": false,
		"building_id": "",
		"used_fallback_repeat": false,
		"score": 0.0,
		"street_family": "",
		"building": {},
	}


static func pick_building_for_plot(
	plot_id: int,
	street_id: int,
	kind: String,
	density: int,
	wealth: int,
	plot_w_tiles: int,
	plot_d_tiles: int,
	max_height_m: float,
	catalog: Array[Dictionary],
	nearby_buildings: Array[Dictionary],
	seed_val: int = 0
) -> Dictionary:
	if catalog.is_empty():
		return _empty_result()
	if plot_w_tiles <= 0 or plot_d_tiles <= 0:
		return _empty_result()
	if not is_finite(max_height_m) or max_height_m <= 0.0:
		return _empty_result()

	var pw: int = mini(plot_w_tiles, MAX_PLOT_TILES)
	var pd: int = mini(plot_d_tiles, MAX_PLOT_TILES)
	var h_cap: float = minf(max_height_m, MAX_HEIGHT_CAP_M)
	var dens: int = clampi(density, 0, 2)
	var wlth: int = clampi(wealth, 0, 2)
	var plot_area_tiles: float = float(pw * pd)

	var eligible: Array[Dictionary] = []
	for b: Dictionary in catalog:
		if String(b.get("kind", "")) != kind:
			continue
		if int(b.get("density", -1)) != dens:
			continue
		if int(b.get("wealth", -1)) != wlth:
			continue
		var bw: int = int(b.get("width_tiles", 0))
		var bd: int = int(b.get("depth_tiles", 0))
		var bh: float = float(b.get("height_m", 0.0))
		if bw <= 0 or bd <= 0 or bw > pw or bd > pd:
			continue
		if not is_finite(bh) or bh <= 0.0 or bh > h_cap:
			continue
		eligible.append(b)

	if eligible.is_empty():
		return _empty_result()

	var blocked_ids: Dictionary = {}
	var adj_colours: Dictionary = {}
	var near_colours: Dictionary = {}
	var adj_heights: PackedFloat32Array = PackedFloat32Array()
	var nb_h_sum: float = 0.0
	var nb_h_count: int = 0

	for nb: Dictionary in nearby_buildings:
		var dist_p: int = int(nb.get("dist_plots", 99))
		if dist_p < 0:
			continue
		var nb_id: String = String(nb.get("id", ""))
		if dist_p <= NO_REPEAT_PLOT_RADIUS and not nb_id.is_empty():
			blocked_ids[nb_id] = true
		var nb_col: String = String(nb.get("colour", ""))
		var nb_h: float = float(nb.get("height_m", 0.0))
		if dist_p <= 1:
			if not nb_col.is_empty():
				adj_colours[nb_col] = true
			if is_finite(nb_h) and nb_h > 0.0:
				adj_heights.append(nb_h)
		elif dist_p == 2 and not nb_col.is_empty():
			near_colours[nb_col] = true
		if dist_p <= NO_REPEAT_PLOT_RADIUS and is_finite(nb_h) and nb_h > 0.0:
			nb_h_sum += nb_h
			nb_h_count += 1

	var fresh: Array[Dictionary] = []
	for b2: Dictionary in eligible:
		if not blocked_ids.has(String(b2.get("id", ""))):
			fresh.append(b2)

	var used_fallback: bool = fresh.is_empty()
	var pool: Array[Dictionary] = eligible if used_fallback else fresh

	var avail_fams: Array[String] = []
	for b3: Dictionary in pool:
		var f: String = _get_family(b3)
		if not avail_fams.has(f):
			avail_fams.append(f)
	avail_fams.sort()
	var street_family: String = avail_fams[det_hash(street_id, 13, 37, seed_val) % avail_fams.size()]
	var mean_nb_h: float = (nb_h_sum / float(nb_h_count)) if nb_h_count > 0 else 0.0

	var best_b: Dictionary = pool[0]
	var best_score: float = -1000000000.0
	for idx: int in range(pool.size()):
		var b4: Dictionary = pool[idx]
		var sc: float = 0.0
		var fam: String = _get_family(b4)
		var col: String = String(b4.get("colour", ""))
		var bh4: float = float(b4.get("height_m", 0.0))
		var bw4: int = int(b4.get("width_tiles", 1))
		var bd4: int = int(b4.get("depth_tiles", 1))

		if fam == street_family:
			sc += COHESION_FAMILY_BONUS
		sc += FOOTPRINT_FIT_WEIGHT * (float(bw4 * bd4) / plot_area_tiles)

		if mean_nb_h > 0.0:
			var ratio: float = bh4 / mean_nb_h
			if ratio >= 0.65 and ratio <= 1.35:
				sc += COHESION_HEIGHT_BONUS
			elif ratio > 2.5 or ratio < 0.4:
				sc += JARRING_HEIGHT_PENALTY

		if adj_colours.has(col):
			sc += ADJACENT_SAME_COLOUR_PENALTY
		elif near_colours.has(col):
			sc += NEARBY_SAME_COLOUR_PENALTY

		for ah: float in adj_heights:
			if absf(bh4 - ah) <= HEIGHT_SIMILARITY_M:
				sc += ADJACENT_SAME_HEIGHT_PENALTY
				break

		sc += hash_unit(plot_id, idx, det_hash(street_id, idx, 7, seed_val), seed_val) * DETERMINISTIC_JITTER
		if sc > best_score:
			best_score = sc
			best_b = b4

	return {
		"found": true,
		"building_id": String(best_b.get("id", "")),
		"used_fallback_repeat": used_fallback,
		"score": snappedf(best_score, 0.001),
		"street_family": street_family,
		"building": best_b,
	}
