class_name StreetPeople
extends RefCounted

# GDScript not run in Godot
# Syncity Unlimited - Worker H Job 11: StreetPeople
# Deterministic footpath pedestrian counts, activities (walk, wait, sit, shop), and slow-PC caps.

const TILE_SIZE_M: float = 8.0
const MAX_SEGMENT_LENGTH_M: float = 400.0
const MAX_SEGMENT_WIDTH_M: float = 20.0
const MAX_PEOPLE_PER_SQM: float = 0.45
const BASE_PEOPLE_PER_10M: float = 3.2
const SEGMENT_JITTER_PCT: float = 0.15
const MASK32: int = 0xFFFFFFFF

const QUALITY_DENSITY_MULT: Array[float] = [0.35, 0.70, 1.0]
const QUALITY_MAX_PER_SEGMENT: Array[int] = [12, 28, 48]
const QUALITY_MAX_VISIBLE_PEOPLE: Array[int] = [350, 1200, 3000]
const DENSITY_FOOT_MULT: Array[float] = [0.60, 1.0, 1.55]

const WEATHER_MULT: Dictionary = {
	"clear": 1.0,
	"cloudy": 0.92,
	"light_rain": 0.55,
	"heavy_rain": 0.25,
	"snow": 0.40,
	"heatwave": 0.65,
}

const WET_WEATHERS: Dictionary = {
	"light_rain": true,
	"heavy_rain": true,
	"snow": true,
}

const FRONTAGE_CURVES_WD: Dictionary = {
	"homes": [0.05, 0.03, 0.02, 0.02, 0.03, 0.08, 0.24, 0.48, 0.52, 0.30, 0.22, 0.24, 0.28, 0.26, 0.24, 0.32, 0.48, 0.62, 0.56, 0.42, 0.28, 0.18, 0.12, 0.08],
	"shops": [0.06, 0.04, 0.03, 0.03, 0.03, 0.06, 0.14, 0.32, 0.56, 0.76, 0.88, 0.94, 0.98, 0.94, 0.92, 0.94, 0.98, 1.00, 0.94, 0.80, 0.56, 0.32, 0.18, 0.10],
	"offices": [0.04, 0.03, 0.02, 0.02, 0.03, 0.08, 0.24, 0.64, 0.95, 0.72, 0.48, 0.62, 0.90, 0.82, 0.48, 0.46, 0.68, 0.96, 0.62, 0.28, 0.14, 0.08, 0.06, 0.04],
	"industry": [0.06, 0.05, 0.05, 0.05, 0.06, 0.18, 0.32, 0.30, 0.16, 0.12, 0.12, 0.14, 0.22, 0.18, 0.14, 0.24, 0.32, 0.24, 0.14, 0.10, 0.08, 0.07, 0.07, 0.06],
	"park": [0.03, 0.02, 0.02, 0.02, 0.03, 0.12, 0.30, 0.44, 0.48, 0.50, 0.56, 0.64, 0.72, 0.70, 0.68, 0.74, 0.82, 0.78, 0.58, 0.34, 0.18, 0.10, 0.06, 0.04],
	"station": [0.10, 0.06, 0.05, 0.05, 0.08, 0.28, 0.64, 1.00, 1.00, 0.74, 0.54, 0.56, 0.64, 0.60, 0.58, 0.72, 0.94, 1.00, 0.88, 0.58, 0.38, 0.26, 0.18, 0.14],
	"waterfront": [0.05, 0.03, 0.02, 0.02, 0.03, 0.10, 0.24, 0.36, 0.42, 0.48, 0.56, 0.66, 0.74, 0.72, 0.70, 0.76, 0.84, 0.86, 0.76, 0.56, 0.36, 0.20, 0.12, 0.08],
	"school": [0.02, 0.02, 0.02, 0.02, 0.02, 0.04, 0.14, 0.78, 0.92, 0.26, 0.18, 0.22, 0.34, 0.24, 0.42, 0.90, 0.52, 0.22, 0.12, 0.08, 0.05, 0.03, 0.02, 0.02],
}

const FRONTAGE_CURVES_WE: Dictionary = {
	"homes": [0.08, 0.05, 0.03, 0.02, 0.02, 0.05, 0.12, 0.22, 0.36, 0.46, 0.50, 0.52, 0.52, 0.50, 0.48, 0.48, 0.50, 0.48, 0.44, 0.38, 0.30, 0.22, 0.16, 0.12],
	"shops": [0.08, 0.05, 0.03, 0.03, 0.03, 0.05, 0.10, 0.22, 0.44, 0.72, 0.90, 0.98, 1.00, 1.00, 1.00, 0.98, 0.96, 0.94, 0.90, 0.80, 0.62, 0.40, 0.24, 0.14],
	"offices": [0.03, 0.02, 0.02, 0.02, 0.02, 0.03, 0.05, 0.08, 0.12, 0.14, 0.14, 0.14, 0.14, 0.14, 0.14, 0.12, 0.10, 0.08, 0.06, 0.05, 0.04, 0.03, 0.03, 0.03],
	"industry": [0.04, 0.04, 0.04, 0.04, 0.04, 0.08, 0.14, 0.14, 0.10, 0.08, 0.08, 0.08, 0.10, 0.08, 0.08, 0.10, 0.12, 0.10, 0.08, 0.06, 0.05, 0.05, 0.04, 0.04],
	"park": [0.04, 0.03, 0.02, 0.02, 0.03, 0.08, 0.22, 0.42, 0.64, 0.82, 0.94, 0.98, 1.00, 0.98, 0.96, 0.94, 0.88, 0.76, 0.56, 0.36, 0.22, 0.12, 0.08, 0.05],
	"station": [0.10, 0.06, 0.05, 0.05, 0.06, 0.14, 0.28, 0.42, 0.54, 0.62, 0.64, 0.64, 0.64, 0.62, 0.62, 0.62, 0.64, 0.62, 0.56, 0.44, 0.34, 0.26, 0.20, 0.14],
	"waterfront": [0.06, 0.04, 0.03, 0.02, 0.03, 0.08, 0.20, 0.36, 0.56, 0.74, 0.88, 0.96, 1.00, 0.98, 0.96, 0.94, 0.92, 0.88, 0.78, 0.60, 0.42, 0.26, 0.16, 0.10],
	"school": [0.02, 0.02, 0.02, 0.02, 0.02, 0.03, 0.06, 0.10, 0.14, 0.16, 0.18, 0.18, 0.16, 0.16, 0.14, 0.12, 0.10, 0.08, 0.06, 0.04, 0.03, 0.02, 0.02, 0.02],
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


static func _sample_curve(curve: Array, hour_24: float) -> float:
	var h_mod: float = fposmod(hour_24, 24.0)
	var h0: int = int(floorf(h_mod)) % 24
	var h1: int = (h0 + 1) % 24
	var frac: float = h_mod - floorf(h_mod)
	var s: float = frac * frac * (3.0 - 2.0 * frac)
	return float(curve[h0]) + (float(curve[h1]) - float(curve[h0])) * s


static func compute_footpath_people(
	segment_id: int,
	length_m: float,
	width_m: float,
	hour_24: float,
	day_of_week: int,
	weather: String,
	frontage_kind: String,
	density: int,
	has_benches: bool = false,
	has_transit_stop: bool = false,
	quality_tier: int = 2,
	seed_val: int = 0
) -> Dictionary:
	if not FRONTAGE_CURVES_WD.has(frontage_kind) or not WEATHER_MULT.has(weather):
		return {"valid": false, "total_people": 0, "walk": 0, "wait": 0, "sit": 0, "shop": 0}
	if not (is_finite(length_m) and is_finite(width_m) and is_finite(hour_24)):
		return {"valid": false, "total_people": 0, "walk": 0, "wait": 0, "sit": 0, "shop": 0}
	if length_m <= 0.0 or width_m <= 0.0:
		return {"valid": true, "total_people": 0, "walk": 0, "wait": 0, "sit": 0, "shop": 0}

	var seg_len: float = minf(length_m, MAX_SEGMENT_LENGTH_M)
	var seg_w: float = minf(width_m, MAX_SEGMENT_WIDTH_M)
	var q_tier: int = clampi(quality_tier, 0, 2)
	var dens: int = clampi(density, 0, 2)
	var dow: int = posmod(day_of_week, 7)
	var is_weekend: bool = dow >= 5
	var h_mod: float = fposmod(hour_24, 24.0)

	var curve: Array = FRONTAGE_CURVES_WE[frontage_kind] if is_weekend else FRONTAGE_CURVES_WD[frontage_kind]
	var activity: float = _sample_curve(curve, h_mod)
	var w_mult: float = float(WEATHER_MULT[weather])
	if weather == "heatwave" and (frontage_kind == "park" or frontage_kind == "waterfront") and h_mod >= 12.0 and h_mod <= 16.0:
		w_mult *= 0.70

	var jitter: float = 1.0 + (hash_unit(segment_id, 11, 29, seed_val) * 2.0 - 1.0) * SEGMENT_JITTER_PCT
	var width_factor: float = clampf(seg_w / 2.5, 0.55, 1.6)
	var raw_count: float = (seg_len / 10.0) * BASE_PEOPLE_PER_10M * activity * w_mult * DENSITY_FOOT_MULT[dens] * width_factor * QUALITY_DENSITY_MULT[q_tier] * jitter

	var phys_cap: int = maxi(0, int(floorf(seg_len * seg_w * MAX_PEOPLE_PER_SQM)))
	var tier_cap: int = QUALITY_MAX_PER_SEGMENT[q_tier]
	var total: int = maxi(0, mini(tier_cap, mini(phys_cap, int(roundf(raw_count)))))

	if total == 0:
		return {"valid": true, "total_people": 0, "walk": 0, "wait": 0, "sit": 0, "shop": 0}

	var is_wet: bool = WET_WEATHERS.has(weather)
	var shop_share: float = 0.0
	if frontage_kind == "shops" and h_mod >= 8.0 and h_mod <= 21.5:
		shop_share = 0.42 if is_wet else 0.34

	var wait_share: float = 0.05
	if frontage_kind == "station":
		wait_share = 0.36
	elif has_transit_stop:
		wait_share = 0.24
	elif frontage_kind == "school" and not is_weekend and ((h_mod >= 7.5 and h_mod <= 8.5) or (h_mod >= 14.5 and h_mod <= 16.0)):
		wait_share = 0.22

	var sit_share: float = 0.0
	if has_benches and not is_wet:
		if frontage_kind == "park" or frontage_kind == "waterfront":
			sit_share = 0.32
		elif frontage_kind == "homes" or frontage_kind == "shops":
			sit_share = 0.14
		else:
			sit_share = 0.08

	var non_walk: float = shop_share + wait_share + sit_share
	if non_walk > 0.80:
		var scale_down: float = 0.80 / non_walk
		shop_share *= scale_down
		wait_share *= scale_down
		sit_share *= scale_down

	var n_shop: int = int(roundf(float(total) * shop_share))
	var n_wait: int = int(roundf(float(total) * wait_share))
	var n_sit: int = int(roundf(float(total) * sit_share))
	if n_shop + n_wait + n_sit > total:
		var excess: int = (n_shop + n_wait + n_sit) - total
		var cut_sit: int = mini(n_sit, excess)
		n_sit -= cut_sit
		excess -= cut_sit
		var cut_wait: int = mini(n_wait, excess)
		n_wait -= cut_wait
		excess -= cut_wait
		n_shop = maxi(0, n_shop - excess)
	var n_walk: int = total - n_shop - n_wait - n_sit

	return {
		"valid": true,
		"total_people": total,
		"walk": n_walk,
		"wait": n_wait,
		"sit": n_sit,
		"shop": n_shop,
	}


static func apply_city_pedestrian_budget(
	segment_counts: PackedInt32Array,
	quality_tier: int,
	custom_max_visible: int = -1
) -> PackedInt32Array:
	var q_tier: int = clampi(quality_tier, 0, 2)
	var cap: int = QUALITY_MAX_VISIBLE_PEOPLE[q_tier] if custom_max_visible < 0 else clampi(custom_max_visible, 0, QUALITY_MAX_VISIBLE_PEOPLE[2] * 2)
	var n: int = segment_counts.size()
	var clean: PackedInt32Array = PackedInt32Array()
	clean.resize(n)
	var total: int = 0
	for i: int in range(n):
		var v: int = maxi(0, segment_counts[i])
		clean[i] = v
		total += v

	if total <= cap:
		return clean
	var scaled: PackedInt32Array = PackedInt32Array()
	scaled.resize(n)
	if cap == 0:
		for i0: int in range(n):
			scaled[i0] = 0
		return scaled

	var scale: float = float(cap) / float(total)
	var sum_s: int = 0
	for i2: int in range(n):
		var sv: int = int(floorf(float(clean[i2]) * scale))
		scaled[i2] = sv
		sum_s += sv

	var rem: int = cap - sum_s
	for i3: int in range(n):
		if rem <= 0:
			break
		if scaled[i3] < clean[i3]:
			scaled[i3] += 1
			rem -= 1
	return scaled
