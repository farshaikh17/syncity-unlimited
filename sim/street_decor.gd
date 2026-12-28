class_name StreetDecor
extends RefCounted

# GDScript not run in Godot
# Syncity Unlimited - Worker H Job 1 (improved): StreetDecor
# Adds tree-row clearance, finer 2.0m slot scanning with nudges, corner lamp setback,
# season-aware flower_bed bloom metadata, and structured summary counts.

const TILE_SIZE_M: float = 8.0
const MIN_WALKABLE_CLEARANCE_M: float = 1.2
const DOOR_CLEARANCE_M: float = 1.6
const CROSSING_CLEARANCE_M: float = 1.0
const TREE_CLEARANCE_M: float = 1.8
const EDGE_MARGIN_M: float = 1.0
const CORNER_LAMP_SETBACK_M: float = 2.4
const MIN_ITEM_GAP_M: float = 0.8
const CONTEXT_SLOT_STEP_M: float = 2.0
const CONTEXT_NUDGE_M: float = 0.9
const MAX_SEGMENT_LENGTH_M: float = 4096.0
const MAX_ITEMS_PER_SEGMENT: int = 256
const LAMP_SHIFT_STEP_M: float = 0.6
const LAMP_MAX_SHIFT_M: float = 3.6
const MASK32: int = 0xFFFFFFFF

const LAMP_SPACING_M: Dictionary = {
	"alley": 24.0,
	"street": 22.0,
	"avenue": 19.0,
	"boulevard": 17.0,
	"pedestrian": 15.0,
	"highway": 0.0,
}

const ITEM_SPECS: Dictionary = {
	"lamp": [0.4, 0.35, 11.0],
	"bench": [1.8, 0.75, 16.0],
	"bin": [0.5, 0.45, 20.0],
	"flower_bed": [2.2, 0.90, 18.0],
	"hedge": [3.0, 0.80, 14.0],
	"bicycle_stand": [2.4, 0.95, 24.0],
	"flag": [0.5, 0.40, 24.0],
	"statue": [2.0, 1.80, 64.0],
}

const SEASON_BLOOM_01: Dictionary = {
	"spring": 0.90,
	"summer": 1.00,
	"autumn": 0.55,
	"winter": 0.12,
}

const VALID_ADJACENT: Dictionary = {
	"homes": true, "shops": true, "offices": true, "industry": true,
	"park": true, "school": true, "station": true, "waterfront": true, "empty": true,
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


static func _merge_blocked_spans(
	length_m: float,
	door_positions_m: PackedFloat32Array,
	crossing_spans_m: Array,
	tree_positions_m: PackedFloat32Array
) -> Array:
	var spans: Array = []
	for d: float in door_positions_m:
		if is_finite(d):
			var s: float = maxf(0.0, d - DOOR_CLEARANCE_M)
			var e: float = minf(length_m, d + DOOR_CLEARANCE_M)
			if e > s:
				spans.append([s, e])
	for cs_var: Variant in crossing_spans_m:
		var cs_arr: Array = cs_var
		if cs_arr.size() >= 2:
			var a: float = float(cs_arr[0])
			var b: float = float(cs_arr[1])
			if is_finite(a) and is_finite(b):
				var s2: float = maxf(0.0, minf(a, b) - CROSSING_CLEARANCE_M)
				var e2: float = minf(length_m, maxf(a, b) + CROSSING_CLEARANCE_M)
				if e2 > s2:
					spans.append([s2, e2])
	for tp: float in tree_positions_m:
		if is_finite(tp):
			var s3: float = maxf(0.0, tp - TREE_CLEARANCE_M)
			var e3: float = minf(length_m, tp + TREE_CLEARANCE_M)
			if e3 > s3:
				spans.append([s3, e3])
	if spans.is_empty():
		return []
	spans.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var merged: Array = [spans[0]]
	for i: int in range(1, spans.size()):
		var cur: Array = spans[i]
		var last: Array = merged[merged.size() - 1]
		if float(cur[0]) <= float(last[1]):
			if float(cur[1]) > float(last[1]):
				last[1] = cur[1]
		else:
			merged.append(cur)
	return merged


static func _overlaps_any(start_m: float, end_m: float, spans: Array) -> bool:
	for sp_var: Variant in spans:
		var sp: Array = sp_var
		if end_m > float(sp[0]) and start_m < float(sp[1]):
			return true
	return false


static func _can_fit_width(width_m: float, item_kind: String) -> bool:
	var spec: Array = ITEM_SPECS[item_kind]
	return (width_m - float(spec[1])) >= MIN_WALKABLE_CLEARANCE_M


static func _eligible_props(road_type: String, width_m: float, adj: String, dens: int, wlth: int) -> Array:
	var props: Array = []
	var is_grand: bool = road_type == "avenue" or road_type == "boulevard" or road_type == "pedestrian"
	if (adj == "park" or adj == "waterfront" or adj == "offices") and _can_fit_width(width_m, "statue") and width_m >= 4.0:
		if wlth >= 1 or adj == "park":
			props.append(["statue", 0.25 if wlth == 2 else 0.14])
	if (adj == "park" or adj == "homes" or adj == "waterfront") and _can_fit_width(width_m, "bench"):
		var cb: float = (0.72 + 0.08 * wlth) if (adj == "park" or adj == "waterfront") else (0.28 + 0.12 * wlth)
		props.append(["bench", minf(0.92, cb)])
	if (adj == "station" or adj == "school" or adj == "shops" or adj == "offices" or adj == "park") and _can_fit_width(width_m, "bicycle_stand"):
		var ck: float = (0.65 + 0.10 * dens) if (adj == "station" or adj == "school") else (0.22 + 0.12 * dens)
		props.append(["bicycle_stand", minf(0.88, ck)])
	if (adj == "homes" or adj == "park" or adj == "waterfront" or adj == "shops" or adj == "offices") and _can_fit_width(width_m, "flower_bed"):
		if adj == "park" or wlth >= 1:
			props.append(["flower_bed", minf(0.85, 0.30 + 0.18 * wlth + (0.12 if is_grand else 0.0))])
	if (adj == "park" or adj == "homes" or adj == "school" or adj == "waterfront") and _can_fit_width(width_m, "hedge"):
		if adj == "park" or (adj == "homes" and wlth >= 1) or adj == "school" or adj == "waterfront":
			props.append(["hedge", minf(0.75, 0.25 + 0.15 * wlth)])
	if is_grand and (adj == "offices" or adj == "station" or adj == "shops" or adj == "waterfront") and _can_fit_width(width_m, "flag"):
		if wlth >= 1 or adj == "station":
			props.append(["flag", minf(0.70, 0.30 + 0.15 * wlth)])
	if (adj == "shops" or adj == "park" or adj == "station" or adj == "school" or adj == "offices" or adj == "waterfront" or adj == "homes") and _can_fit_width(width_m, "bin"):
		if adj != "homes" or dens >= 1:
			props.append(["bin", 0.55 if (adj == "shops" or adj == "station" or adj == "park") else 0.32])
	return props


static func place_footpath_decor(
	segment_id: int,
	road_type: String,
	length_m: float,
	width_m: float,
	adjacent: String,
	density: int,
	wealth: int,
	door_positions_m: PackedFloat32Array,
	crossing_spans_m: Array,
	seed_val: int = 0,
	tree_positions_m: PackedFloat32Array = PackedFloat32Array(),
	season: String = "summer"
) -> Dictionary:
	var empty_out: Dictionary = {
		"valid": false,
		"items": [],
		"counts": {},
		"lamp_spacing_used_m": 0.0,
		"walkable_remaining_min_m": 0.0,
		"season": season,
	}
	if not LAMP_SPACING_M.has(road_type) or road_type == "highway":
		empty_out["valid"] = road_type == "highway"
		return empty_out
	if not (is_finite(length_m) and is_finite(width_m)):
		return empty_out
	if length_m <= 0.0 or width_m <= 0.0:
		empty_out["valid"] = true
		return empty_out

	var eff_length: float = minf(length_m, MAX_SEGMENT_LENGTH_M)
	var adj: String = adjacent if VALID_ADJACENT.has(adjacent) else "empty"
	var dens: int = clampi(density, 0, 2)
	var wlth: int = clampi(wealth, 0, 2)
	var bloom_01: float = float(SEASON_BLOOM_01.get(season, 0.85))

	var blocked: Array = _merge_blocked_spans(eff_length, door_positions_m, crossing_spans_m, tree_positions_m)
	var occupied: Array = []
	var items: Array[Dictionary] = []
	var counts: Dictionary = {}
	var max_depth_used: float = 0.0

	var try_place := func(kind: String, center_m: float, extra_bloom: float) -> bool:
		if items.size() >= MAX_ITEMS_PER_SEGMENT:
			return false
		var spec: Array = ITEM_SPECS[kind]
		var item_len: float = float(spec[0])
		var item_depth: float = float(spec[1])
		var half_l: float = item_len * 0.5
		if center_m - half_l < EDGE_MARGIN_M - 0.0001 or center_m + half_l > eff_length - EDGE_MARGIN_M + 0.0001:
			return false
		if _overlaps_any(center_m - half_l, center_m + half_l, blocked):
			return false
		if _overlaps_any(center_m - half_l - MIN_ITEM_GAP_M, center_m + half_l + MIN_ITEM_GAP_M, occupied):
			return false
		occupied.append([center_m - half_l, center_m + half_l])
		var rec: Dictionary = {
			"kind": kind,
			"pos_m": snappedf(center_m, 0.001),
			"offset_from_curb_m": snappedf(item_depth * 0.5 + 0.15, 0.001),
			"length_m": item_len,
			"depth_m": item_depth,
		}
		if extra_bloom >= 0.0:
			rec["bloom_01"] = extra_bloom
		items.append(rec)
		counts[kind] = int(counts.get(kind, 0)) + 1
		if item_depth > max_depth_used:
			max_depth_used = item_depth
		return true

	var base_lamp_sp: float = float(LAMP_SPACING_M[road_type])
	var lamp_spacing: float = maxf(12.0, base_lamp_sp * (1.0 - 0.06 * float(wlth) - 0.04 * float(dens)))
	var lamp_spacing_used: float = 0.0
	if base_lamp_sp > 0.0 and _can_fit_width(width_m, "lamp"):
		var lamp_half: float = 0.2
		var margin_l: float = minf(eff_length * 0.25, maxf(EDGE_MARGIN_M, CORNER_LAMP_SETBACK_M))
		var start_c: float = margin_l + lamp_half
		var end_c: float = eff_length - margin_l - lamp_half
		var span_c: float = end_c - start_c
		if span_c >= 0.0:
			var count: int = maxi(1, int(floorf(span_c / lamp_spacing)) + 1)
			var lamp_positions: Array[float] = []
			if count == 1:
				lamp_positions.append(eff_length * 0.5)
			else:
				var step: float = span_c / float(count - 1)
				lamp_spacing_used = snappedf(step, 0.01)
				for li: int in range(count):
					lamp_positions.append(start_c + float(li) * step)
			for bp: float in lamp_positions:
				if try_place.call("lamp", bp, -1.0):
					continue
				var sh: float = LAMP_SHIFT_STEP_M
				while sh <= LAMP_MAX_SHIFT_M + 0.0001:
					if try_place.call("lamp", bp + sh, -1.0) or try_place.call("lamp", bp - sh, -1.0):
						break
					sh += LAMP_SHIFT_STEP_M

	var eligible: Array = []
	if adj != "empty" and adj != "industry":
		eligible = _eligible_props(road_type, width_m, adj, dens, wlth)
	elif adj == "industry":
		if _can_fit_width(width_m, "bin"):
			eligible.append(["bin", 0.28])
		if _can_fit_width(width_m, "bicycle_stand") and dens >= 1:
			eligible.append(["bicycle_stand", 0.20])

	if not eligible.is_empty():
		var last_pos: Dictionary = {}
		var slot_idx: int = 0
		var pos: float = EDGE_MARGIN_M + 1.5
		while pos < eff_length - EDGE_MARGIN_M and items.size() < MAX_ITEMS_PER_SEGMENT:
			var start_i: int = det_hash(segment_id, slot_idx, 17, seed_val) % eligible.size()
			for off_i: int in range(eligible.size()):
				var pair: Array = eligible[(start_i + off_i) % eligible.size()]
				var k_str: String = String(pair[0])
				var chance: float = float(pair[1])
				var spec_k: Array = ITEM_SPECS[k_str]
				var min_sp: float = float(spec_k[2])
				if pos - float(last_pos.get(k_str, -1000000.0)) < min_sp:
					continue
				if hash_unit(segment_id, slot_idx, off_i + 101, seed_val) < chance:
					var bv: float = bloom_01 if k_str == "flower_bed" else -1.0
					if try_place.call(k_str, pos, bv) or try_place.call(k_str, pos + CONTEXT_NUDGE_M, bv) or try_place.call(k_str, pos - CONTEXT_NUDGE_M, bv):
						last_pos[k_str] = pos
						break
			pos += CONTEXT_SLOT_STEP_M
			slot_idx += 1

	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["pos_m"]) < float(b["pos_m"]))
	return {
		"valid": true,
		"items": items,
		"counts": counts,
		"lamp_spacing_used_m": lamp_spacing_used,
		"walkable_remaining_min_m": snappedf(maxf(0.0, width_m - max_depth_used), 0.01),
		"season": season,
	}
