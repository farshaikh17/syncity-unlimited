class_name ParkedCars
extends RefCounted

# GDScript not run in Godot
# Syncity Unlimited - Worker H Job 10: ParkedCars
# Deterministic parked-car allocation by hour, day, frontage kind, density, wealth, and parking bays.

const TILE_SIZE_M: float = 8.0
const MAX_BAYS_PER_SEGMENT: int = 500
const MAX_CAR_RECORDS_PER_SEGMENT: int = 120
const TRANSIT_PARKING_RELIEF: float = 0.82
const SEGMENT_DEMAND_JITTER_PCT: float = 0.10
const OVERFLOW_THRESHOLD_RATIO: float = 0.95
const MASK32: int = 0xFFFFFFFF

const WEALTH_DEMAND_MULT: Array[float] = [0.72, 1.0, 1.22]
const DENSITY_DEMAND_MULT: Array[float] = [0.80, 1.0, 1.18]
const WEALTH_LOT_PREFERENCE: Array[float] = [0.65, 0.78, 0.92]

const CAR_CLASSES_BY_WEALTH: Array = [
	["compact", "compact", "old_sedan", "hatchback", "van"],
	["hatchback", "sedan", "suv", "wagon", "compact", "ev_sedan"],
	["luxury_sedan", "luxury_suv", "ev_sedan", "coupe", "suv"],
]

const CAR_COLOURS: Array[String] = [
	"silver", "white", "slate_grey", "charcoal", "navy",
	"deep_red", "forest_green", "sand_beige", "steel_blue",
]

const WEEKDAY_PARKING: Dictionary = {
	"homes": [0.88, 0.90, 0.90, 0.90, 0.89, 0.86, 0.76, 0.56, 0.38, 0.32, 0.30, 0.30, 0.32, 0.31, 0.30, 0.34, 0.46, 0.64, 0.78, 0.84, 0.86, 0.87, 0.88, 0.88],
	"shops": [0.08, 0.06, 0.05, 0.05, 0.05, 0.08, 0.16, 0.30, 0.50, 0.64, 0.72, 0.78, 0.82, 0.80, 0.82, 0.84, 0.86, 0.88, 0.84, 0.74, 0.54, 0.30, 0.16, 0.10],
	"offices": [0.06, 0.05, 0.05, 0.05, 0.05, 0.07, 0.18, 0.46, 0.78, 0.90, 0.92, 0.90, 0.84, 0.88, 0.90, 0.88, 0.76, 0.50, 0.26, 0.14, 0.09, 0.07, 0.06, 0.06],
	"industry": [0.26, 0.25, 0.25, 0.25, 0.26, 0.38, 0.58, 0.72, 0.76, 0.76, 0.74, 0.72, 0.70, 0.72, 0.72, 0.66, 0.54, 0.42, 0.36, 0.32, 0.30, 0.28, 0.27, 0.26],
	"park": [0.04, 0.03, 0.03, 0.03, 0.04, 0.08, 0.18, 0.28, 0.36, 0.42, 0.48, 0.54, 0.58, 0.56, 0.54, 0.56, 0.60, 0.54, 0.38, 0.22, 0.12, 0.07, 0.05, 0.04],
	"station": [0.22, 0.20, 0.20, 0.20, 0.22, 0.34, 0.62, 0.84, 0.90, 0.90, 0.88, 0.86, 0.86, 0.86, 0.86, 0.84, 0.74, 0.52, 0.36, 0.28, 0.24, 0.22, 0.22, 0.22],
	"mixed": [0.56, 0.55, 0.54, 0.54, 0.54, 0.56, 0.58, 0.60, 0.62, 0.64, 0.66, 0.70, 0.72, 0.72, 0.72, 0.74, 0.76, 0.78, 0.78, 0.76, 0.70, 0.64, 0.60, 0.58],
}

const WEEKEND_PARKING: Dictionary = {
	"homes": [0.90, 0.91, 0.92, 0.92, 0.91, 0.90, 0.86, 0.80, 0.72, 0.64, 0.58, 0.56, 0.56, 0.58, 0.58, 0.60, 0.66, 0.74, 0.80, 0.84, 0.86, 0.88, 0.89, 0.90],
	"shops": [0.10, 0.07, 0.06, 0.05, 0.05, 0.06, 0.10, 0.20, 0.40, 0.62, 0.78, 0.88, 0.92, 0.92, 0.92, 0.90, 0.88, 0.86, 0.82, 0.74, 0.58, 0.36, 0.20, 0.14],
	"offices": [0.05, 0.04, 0.04, 0.04, 0.04, 0.05, 0.07, 0.10, 0.14, 0.16, 0.16, 0.15, 0.14, 0.14, 0.14, 0.12, 0.10, 0.08, 0.07, 0.06, 0.05, 0.05, 0.05, 0.05],
	"industry": [0.16, 0.15, 0.15, 0.15, 0.15, 0.18, 0.24, 0.30, 0.34, 0.34, 0.32, 0.30, 0.28, 0.28, 0.28, 0.26, 0.24, 0.22, 0.20, 0.18, 0.18, 0.17, 0.16, 0.16],
	"park": [0.05, 0.04, 0.03, 0.03, 0.04, 0.08, 0.18, 0.34, 0.54, 0.72, 0.82, 0.86, 0.88, 0.86, 0.84, 0.82, 0.76, 0.64, 0.44, 0.26, 0.14, 0.09, 0.06, 0.05],
	"station": [0.18, 0.16, 0.16, 0.16, 0.16, 0.20, 0.30, 0.40, 0.48, 0.52, 0.52, 0.50, 0.48, 0.48, 0.46, 0.44, 0.40, 0.34, 0.28, 0.24, 0.22, 0.20, 0.18, 0.18],
	"mixed": [0.60, 0.58, 0.56, 0.56, 0.56, 0.58, 0.60, 0.64, 0.70, 0.76, 0.80, 0.82, 0.84, 0.84, 0.82, 0.82, 0.80, 0.80, 0.78, 0.76, 0.72, 0.68, 0.64, 0.62],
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


static func compute_parked_cars(
	segment_id: int,
	hour_24: float,
	day_of_week: int,
	frontage_kind: String,
	density: int,
	wealth: int,
	curb_bays: int,
	lot_bays: int,
	has_transit_nearby: bool = false,
	seed_val: int = 0,
	include_bay_records: bool = true
) -> Dictionary:
	if not WEEKDAY_PARKING.has(frontage_kind) or not is_finite(hour_24):
		return {
			"valid": false,
			"total_bays": 0,
			"lot_parked": 0,
			"curb_parked": 0,
			"total_parked": 0,
			"occupancy_ratio": 0.0,
			"overflow_cars": 0,
			"parked_cars": [],
		}

	var c_bays: int = clampi(curb_bays, 0, MAX_BAYS_PER_SEGMENT)
	var l_bays: int = clampi(lot_bays, 0, MAX_BAYS_PER_SEGMENT)
	var total_bays: int = c_bays + l_bays
	if total_bays == 0:
		return {
			"valid": true,
			"total_bays": 0,
			"lot_parked": 0,
			"curb_parked": 0,
			"total_parked": 0,
			"occupancy_ratio": 0.0,
			"overflow_cars": 0,
			"parked_cars": [],
		}

	var dow: int = posmod(day_of_week, 7)
	var is_weekend: bool = dow >= 5
	var dens: int = clampi(density, 0, 2)
	var wlth: int = clampi(wealth, 0, 2)

	var curve: Array = WEEKEND_PARKING[frontage_kind] if is_weekend else WEEKDAY_PARKING[frontage_kind]
	var base_occ: float = _sample_curve(curve, hour_24)
	var transit_mult: float = TRANSIT_PARKING_RELIEF if has_transit_nearby else 1.0
	var jitter: float = 1.0 + (hash_unit(segment_id, 5, 19, seed_val) * 2.0 - 1.0) * SEGMENT_DEMAND_JITTER_PCT
	var demand_ratio: float = base_occ * WEALTH_DEMAND_MULT[wlth] * DENSITY_DEMAND_MULT[dens] * transit_mult * jitter

	var desired_cars: int = maxi(0, int(roundf(float(total_bays) * demand_ratio)))
	var overflow: int = maxi(0, desired_cars - total_bays)
	var total_parked: int = mini(total_bays, desired_cars)

	var lot_pref: float = WEALTH_LOT_PREFERENCE[wlth]
	if frontage_kind == "offices" or frontage_kind == "shops" or frontage_kind == "station":
		lot_pref = minf(0.95, lot_pref + 0.08)
	var lot_target: int = int(roundf(float(total_parked) * lot_pref))
	var lot_parked: int = mini(l_bays, lot_target)
	var remaining: int = total_parked - lot_parked
	var curb_parked: int = mini(c_bays, remaining)
	if curb_parked < remaining:
		lot_parked = mini(l_bays, lot_parked + (remaining - curb_parked))

	var records: Array[Dictionary] = []
	if include_bay_records and total_parked > 0:
		var classes: Array = CAR_CLASSES_BY_WEALTH[wlth]
		var lot_fill_frac: float = float(lot_parked) / float(l_bays) if l_bays > 0 else 0.0
		var curb_fill_frac: float = float(curb_parked) / float(c_bays) if c_bays > 0 else 0.0
		var emitted: int = 0
		for b_idx: int in range(l_bays):
			if emitted >= MAX_CAR_RECORDS_PER_SEGMENT:
				break
			if hash_unit(segment_id, b_idx, 101, seed_val) < lot_fill_frac:
				var h: int = det_hash(segment_id, b_idx, 211, seed_val)
				records.append({
					"bay_kind": "lot",
					"bay_index": b_idx,
					"car_class": String(classes[h % classes.size()]),
					"colour": CAR_COLOURS[(h >> 8) % CAR_COLOURS.size()],
					"facing_sign": 1 if ((h >> 16) & 1) == 0 else -1,
				})
				emitted += 1
		for b_idx2: int in range(c_bays):
			if emitted >= MAX_CAR_RECORDS_PER_SEGMENT:
				break
			if hash_unit(segment_id, b_idx2, 307, seed_val) < curb_fill_frac:
				var h2: int = det_hash(segment_id, b_idx2, 409, seed_val)
				records.append({
					"bay_kind": "curb",
					"bay_index": b_idx2,
					"car_class": String(classes[h2 % classes.size()]),
					"colour": CAR_COLOURS[(h2 >> 8) % CAR_COLOURS.size()],
					"facing_sign": 1 if ((h2 >> 16) & 1) == 0 else -1,
				})
				emitted += 1

	return {
		"valid": true,
		"total_bays": total_bays,
		"lot_parked": lot_parked,
		"curb_parked": curb_parked,
		"total_parked": lot_parked + curb_parked,
		"occupancy_ratio": snappedf(float(lot_parked + curb_parked) / float(total_bays), 0.001),
		"overflow_cars": overflow,
		"parked_cars": records,
	}
