class_name NightWindows
extends RefCounted

# GDScript not run in Godot
# Syncity Unlimited - Worker H Job 9: NightWindows
# Smooth, flicker-free window lighting fractions by hour, building kind, and day of week.

const BUILDING_TIME_JITTER_HOURS: float = 0.45
const BUILDING_LEVEL_JITTER_PCT: float = 0.08
const WINDOW_FADE_BAND: float = 0.06
const MAX_LIT_FRACTION: float = 0.96
const MIN_OCCUPIED_FLOOR: float = 0.02
const MASK32: int = 0xFFFFFFFF

const WEEKDAY_CURVES: Dictionary = {
	"homes": [0.14, 0.07, 0.05, 0.05, 0.06, 0.14, 0.34, 0.42, 0.24, 0.10, 0.06, 0.05, 0.05, 0.05, 0.06, 0.08, 0.16, 0.36, 0.62, 0.78, 0.84, 0.80, 0.56, 0.28],
	"offices": [0.05, 0.04, 0.04, 0.04, 0.04, 0.06, 0.12, 0.28, 0.48, 0.52, 0.46, 0.42, 0.40, 0.42, 0.46, 0.52, 0.62, 0.68, 0.48, 0.26, 0.14, 0.08, 0.06, 0.05],
	"shops": [0.10, 0.09, 0.08, 0.08, 0.08, 0.10, 0.16, 0.30, 0.54, 0.68, 0.72, 0.74, 0.74, 0.74, 0.74, 0.76, 0.82, 0.88, 0.90, 0.86, 0.74, 0.48, 0.24, 0.14],
	"industry": [0.22, 0.22, 0.22, 0.22, 0.22, 0.26, 0.32, 0.36, 0.30, 0.24, 0.22, 0.22, 0.22, 0.22, 0.24, 0.28, 0.34, 0.40, 0.42, 0.38, 0.34, 0.28, 0.24, 0.22],
	"service": [0.26, 0.24, 0.24, 0.24, 0.24, 0.28, 0.38, 0.52, 0.62, 0.64, 0.64, 0.64, 0.64, 0.64, 0.64, 0.66, 0.72, 0.78, 0.76, 0.68, 0.56, 0.44, 0.34, 0.28],
}

const WEEKEND_CURVES: Dictionary = {
	"homes": [0.24, 0.12, 0.08, 0.06, 0.06, 0.08, 0.14, 0.24, 0.32, 0.26, 0.16, 0.12, 0.10, 0.10, 0.12, 0.14, 0.22, 0.40, 0.62, 0.76, 0.82, 0.80, 0.68, 0.46],
	"offices": [0.04, 0.04, 0.04, 0.04, 0.04, 0.04, 0.05, 0.07, 0.10, 0.12, 0.12, 0.12, 0.11, 0.11, 0.11, 0.10, 0.10, 0.09, 0.07, 0.06, 0.05, 0.04, 0.04, 0.04],
	"shops": [0.14, 0.10, 0.08, 0.08, 0.08, 0.08, 0.10, 0.18, 0.36, 0.56, 0.70, 0.76, 0.78, 0.78, 0.78, 0.80, 0.84, 0.90, 0.92, 0.90, 0.84, 0.68, 0.42, 0.22],
	"industry": [0.14, 0.14, 0.14, 0.14, 0.14, 0.15, 0.18, 0.22, 0.22, 0.20, 0.18, 0.18, 0.18, 0.18, 0.18, 0.20, 0.22, 0.24, 0.24, 0.22, 0.20, 0.18, 0.16, 0.14],
	"service": [0.26, 0.24, 0.24, 0.24, 0.24, 0.26, 0.32, 0.42, 0.52, 0.58, 0.60, 0.60, 0.60, 0.60, 0.60, 0.62, 0.68, 0.74, 0.74, 0.66, 0.56, 0.46, 0.36, 0.30],
}

const KIND_WARMTH: Dictionary = {
	"homes": 0.88,
	"shops": 0.65,
	"offices": 0.28,
	"industry": 0.22,
	"service": 0.45,
}

const WEALTH_LIT_MULT: Array[float] = [0.92, 1.0, 1.07]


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


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	if edge1 <= edge0:
		return 1.0 if x >= edge1 else 0.0
	var t: float = clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _sample_cyclic_curve(curve: Array, hour_24: float) -> float:
	var h_mod: float = fposmod(hour_24, 24.0)
	var h0: int = int(floorf(h_mod)) % 24
	var h1: int = (h0 + 1) % 24
	var frac: float = h_mod - floorf(h_mod)
	var s: float = frac * frac * (3.0 - 2.0 * frac)
	var v0: float = float(curve[h0])
	var v1: float = float(curve[h1])
	return v0 + (v1 - v0) * s


static func _curve_min(curve: Array) -> float:
	var m: float = float(curve[0])
	for v: Variant in curve:
		var fv: float = float(v)
		if fv < m:
			m = fv
	return m


static func compute_lit_fraction(
	building_id: int,
	hour_24: float,
	day_of_week: int,
	kind: String,
	wealth: int = 1,
	is_occupied: bool = true,
	seed_val: int = 0
) -> Dictionary:
	if not WEEKDAY_CURVES.has(kind) or not is_finite(hour_24):
		return {
			"valid": false,
			"lit_fraction": 0.0,
			"warmth_01": 0.5,
			"overnight_floor": 0.0,
			"is_weekend": false,
			"effective_hour": 0.0,
		}

	var dow: int = posmod(day_of_week, 7)
	var is_weekend: bool = dow >= 5
	var wlth: int = clampi(wealth, 0, 2)

	if not is_occupied:
		return {
			"valid": true,
			"lit_fraction": 0.0,
			"warmth_01": float(KIND_WARMTH[kind]),
			"overnight_floor": 0.0,
			"is_weekend": is_weekend,
			"effective_hour": snappedf(fposmod(hour_24, 24.0), 0.001),
		}

	var time_shift: float = (hash_unit(building_id, 3, 17, seed_val) * 2.0 - 1.0) * BUILDING_TIME_JITTER_HOURS
	var level_mult: float = 1.0 + (hash_unit(building_id, 9, 41, seed_val) * 2.0 - 1.0) * BUILDING_LEVEL_JITTER_PCT
	var eff_hour: float = fposmod(hour_24 + time_shift, 24.0)

	var curve: Array = WEEKEND_CURVES[kind] if is_weekend else WEEKDAY_CURVES[kind]
	var raw_frac: float = _sample_cyclic_curve(curve, eff_hour) * WEALTH_LIT_MULT[wlth] * level_mult
	var overnight_floor: float = _curve_min(curve) * WEALTH_LIT_MULT[wlth] * level_mult
	var lit_frac: float = clampf(raw_frac, MIN_OCCUPIED_FLOOR, MAX_LIT_FRACTION)

	return {
		"valid": true,
		"lit_fraction": snappedf(lit_frac, 0.0001),
		"warmth_01": float(KIND_WARMTH[kind]),
		"overnight_floor": snappedf(maxf(MIN_OCCUPIED_FLOOR, overnight_floor), 0.0001),
		"is_weekend": is_weekend,
		"effective_hour": snappedf(eff_hour, 0.001),
	}


static func compute_window_brightness(
	building_id: int,
	window_index: int,
	lit_fraction: float,
	seed_val: int = 0
) -> float:
	if not is_finite(lit_fraction) or lit_fraction <= 0.0:
		return 0.0
	if lit_fraction >= 1.0:
		return 1.0
	var threshold: float = hash_unit(building_id, window_index, 19, seed_val)
	var half_band: float = WINDOW_FADE_BAND * 0.5
	return snappedf(_smoothstep(threshold - half_band, threshold + half_band, lit_fraction), 0.0001)
