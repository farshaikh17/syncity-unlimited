# NOT RUN — statically verified against branch claude/final; not executed in Godot.
# Project path: res://sim/crop_seasons.gd
class_name CropSeasons
extends RefCounted
## What each crop looks like and yields, month by month and by climate,
## plus deterministic good/bad harvest years, spoilage rates, and crop values.
## Powers living farms, seasonal harvests, crop water needs, and agricultural visuals.

const CROP_WHEAT: String = "wheat"
const CROP_VEGETABLES: String = "vegetables"
const CROP_ORCHARDS: String = "orchards"
const CROP_RICE: String = "rice"
const VALID_CROPS: Array[String] = [CROP_WHEAT, CROP_VEGETABLES, CROP_ORCHARDS, CROP_RICE]
const CROP_DISPLAY_NAMES: Dictionary = {
	CROP_WHEAT: "Wheat",
	CROP_VEGETABLES: "Vegetables",
	CROP_ORCHARDS: "Orchards",
	CROP_RICE: "Rice",
}

const CLIMATE_COLD: String = "cold"
const CLIMATE_MILD: String = "mild"
const CLIMATE_HOT: String = "hot"
const VALID_CLIMATES: Array[String] = [CLIMATE_COLD, CLIMATE_MILD, CLIMATE_HOT]

const STAGE_BARE: String = "bare"
const STAGE_SOWN: String = "sown"
const STAGE_GROWING: String = "growing"
const STAGE_RIPE: String = "ripe"
const STAGE_HARVESTED: String = "harvested"
const VALID_STAGES: Array[String] = [STAGE_BARE, STAGE_SOWN, STAGE_GROWING, STAGE_RIPE, STAGE_HARVESTED]

const MONTHS_PER_YEAR: int = 12
const DEFAULT_CROP: String = CROP_WHEAT
const DEFAULT_CLIMATE: String = CLIMATE_MILD
const TRACTOR_STAGES: Array[String] = [STAGE_SOWN, STAGE_HARVESTED]
const MAX_TILES_CLAMP: int = 1000000

const YEAR_GRADE_BUMPER: String = "bumper"
const YEAR_GRADE_GOOD: String = "good"
const YEAR_GRADE_NORMAL: String = "normal"
const YEAR_GRADE_POOR: String = "poor"
const YEAR_GRADE_BAD: String = "bad"

const YEAR_GRADE_MULTIPLIERS: Dictionary = {
	YEAR_GRADE_BUMPER: 1.30,
	YEAR_GRADE_GOOD: 1.15,
	YEAR_GRADE_NORMAL: 1.00,
	YEAR_GRADE_POOR: 0.78,
	YEAR_GRADE_BAD: 0.60,
}

const YEAR_GRADE_LABELS: Dictionary = {
	YEAR_GRADE_BUMPER: "Bumper year",
	YEAR_GRADE_GOOD: "Good year",
	YEAR_GRADE_NORMAL: "Normal year",
	YEAR_GRADE_POOR: "Poor year",
	YEAR_GRADE_BAD: "Bad year",
}

const CROP_SPOILAGE_MONTHLY: Dictionary = {
	CROP_WHEAT: 0.02,
	CROP_VEGETABLES: 0.18,
	CROP_ORCHARDS: 0.12,
	CROP_RICE: 0.02,
}

const CROP_BASE_VALUE: Dictionary = {
	CROP_WHEAT: 4.0,
	CROP_VEGETABLES: 5.5,
	CROP_ORCHARDS: 6.5,
	CROP_RICE: 4.8,
}

const STAGE_WATER_FACTOR: Dictionary = {
	STAGE_BARE: 0.10,
	STAGE_SOWN: 0.85,
	STAGE_GROWING: 1.00,
	STAGE_RIPE: 0.65,
	STAGE_HARVESTED: 0.25,
}

const CROP_WATER_BASE: Dictionary = {
	CROP_WHEAT: 0.80,
	CROP_VEGETABLES: 1.05,
	CROP_ORCHARDS: 0.95,
	CROP_RICE: 1.50,
}

const CLIMATE_WATER_MULT: Dictionary = {
	CLIMATE_COLD: 0.85,
	CLIMATE_MILD: 1.00,
	CLIMATE_HOT: 1.25,
}

# Each month entry is [stage: String, height: float (0..1), harvest_amount: float]
const SCHEDULES: Dictionary = {
	CROP_WHEAT: {
		CLIMATE_COLD: [
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_SOWN, 0.10, 0.0],
			[STAGE_GROWING, 0.35, 0.0],
			[STAGE_GROWING, 0.65, 0.0],
			[STAGE_GROWING, 0.85, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.15, 85.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
		],
		CLIMATE_MILD: [
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_SOWN, 0.10, 0.0],
			[STAGE_GROWING, 0.35, 0.0],
			[STAGE_GROWING, 0.65, 0.0],
			[STAGE_GROWING, 0.85, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.15, 100.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
		],
		CLIMATE_HOT: [
			[STAGE_GROWING, 0.60, 0.0],
			[STAGE_GROWING, 0.85, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.15, 80.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_SOWN, 0.10, 0.0],
			[STAGE_GROWING, 0.35, 0.0],
		],
	},
	CROP_VEGETABLES: {
		CLIMATE_COLD: [
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_SOWN, 0.12, 0.0],
			[STAGE_GROWING, 0.45, 0.0],
			[STAGE_GROWING, 0.78, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.10, 90.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
		],
		CLIMATE_MILD: [
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_SOWN, 0.12, 0.0],
			[STAGE_GROWING, 0.55, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.10, 65.0],
			[STAGE_SOWN, 0.12, 0.0],
			[STAGE_GROWING, 0.55, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.10, 65.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
		],
		CLIMATE_HOT: [
			[STAGE_SOWN, 0.12, 0.0],
			[STAGE_GROWING, 0.55, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.10, 60.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_SOWN, 0.12, 0.0],
			[STAGE_GROWING, 0.55, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.10, 60.0],
			[STAGE_BARE, 0.00, 0.0],
		],
	},
	CROP_ORCHARDS: {
		CLIMATE_COLD: [
			[STAGE_BARE, 0.70, 0.0],
			[STAGE_BARE, 0.70, 0.0],
			[STAGE_BARE, 0.70, 0.0],
			[STAGE_SOWN, 0.78, 0.0],
			[STAGE_GROWING, 0.86, 0.0],
			[STAGE_GROWING, 0.92, 0.0],
			[STAGE_GROWING, 0.96, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.90, 55.0],
			[STAGE_HARVESTED, 0.80, 45.0],
			[STAGE_BARE, 0.70, 0.0],
			[STAGE_BARE, 0.70, 0.0],
		],
		CLIMATE_MILD: [
			[STAGE_BARE, 0.70, 0.0],
			[STAGE_BARE, 0.70, 0.0],
			[STAGE_SOWN, 0.78, 0.0],
			[STAGE_GROWING, 0.85, 0.0],
			[STAGE_GROWING, 0.90, 0.0],
			[STAGE_GROWING, 0.94, 0.0],
			[STAGE_GROWING, 0.97, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.90, 65.0],
			[STAGE_HARVESTED, 0.80, 55.0],
			[STAGE_BARE, 0.72, 0.0],
			[STAGE_BARE, 0.70, 0.0],
		],
		CLIMATE_HOT: [
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.90, 50.0],
			[STAGE_HARVESTED, 0.82, 50.0],
			[STAGE_BARE, 0.75, 0.0],
			[STAGE_BARE, 0.75, 0.0],
			[STAGE_BARE, 0.75, 0.0],
			[STAGE_BARE, 0.75, 0.0],
			[STAGE_SOWN, 0.80, 0.0],
			[STAGE_GROWING, 0.86, 0.0],
			[STAGE_GROWING, 0.92, 0.0],
			[STAGE_GROWING, 0.96, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
		],
	},
	CROP_RICE: {
		CLIMATE_COLD: [
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_SOWN, 0.10, 0.0],
			[STAGE_GROWING, 0.45, 0.0],
			[STAGE_GROWING, 0.80, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.12, 65.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
		],
		CLIMATE_MILD: [
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_SOWN, 0.10, 0.0],
			[STAGE_GROWING, 0.38, 0.0],
			[STAGE_GROWING, 0.68, 0.0],
			[STAGE_GROWING, 0.88, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.12, 110.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_BARE, 0.00, 0.0],
		],
		CLIMATE_HOT: [
			[STAGE_SOWN, 0.10, 0.0],
			[STAGE_GROWING, 0.48, 0.0],
			[STAGE_GROWING, 0.82, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.12, 85.0],
			[STAGE_BARE, 0.00, 0.0],
			[STAGE_SOWN, 0.10, 0.0],
			[STAGE_GROWING, 0.48, 0.0],
			[STAGE_GROWING, 0.82, 0.0],
			[STAGE_RIPE, 1.00, 0.0],
			[STAGE_HARVESTED, 0.12, 85.0],
			[STAGE_BARE, 0.00, 0.0],
		],
	},
}

const STAGE_COLORS: Dictionary = {
	CROP_WHEAT: {
		STAGE_BARE: "#7B634E",
		STAGE_SOWN: "#6E5A44",
		STAGE_GROWING: "#669944",
		STAGE_RIPE: "#D9B44A",
		STAGE_HARVESTED: "#B89B5E",
	},
	CROP_VEGETABLES: {
		STAGE_BARE: "#6E5643",
		STAGE_SOWN: "#5E4F3D",
		STAGE_GROWING: "#3E8E41",
		STAGE_RIPE: "#2E7D32",
		STAGE_HARVESTED: "#8C7458",
	},
	CROP_ORCHARDS: {
		STAGE_BARE: "#7D6B5D",
		STAGE_SOWN: "#E8B7C8",
		STAGE_GROWING: "#4C8C4A",
		STAGE_RIPE: "#C95B3C",
		STAGE_HARVESTED: "#B57B3A",
	},
	CROP_RICE: {
		STAGE_BARE: "#695E52",
		STAGE_SOWN: "#5D7A6E",
		STAGE_GROWING: "#5AA342",
		STAGE_RIPE: "#CBB24C",
		STAGE_HARVESTED: "#9E8D62",
	},
}

static func normalize_month(month: int) -> int:
	return posmod(month, MONTHS_PER_YEAR)

static func is_valid_crop(crop: String) -> bool:
	return VALID_CROPS.has(crop.strip_edges().to_lower())

static func is_valid_climate(climate: String) -> bool:
	return VALID_CLIMATES.has(climate.strip_edges().to_lower())

static func _resolve_crop(crop: String) -> String:
	var key: String = crop.strip_edges().to_lower()
	return key if VALID_CROPS.has(key) else DEFAULT_CROP

static func _resolve_climate(climate: String) -> String:
	var key: String = climate.strip_edges().to_lower()
	return key if VALID_CLIMATES.has(key) else DEFAULT_CLIMATE

static func get_water_need(crop: String, month: int, climate: String) -> float:
	var c: String = _resolve_crop(crop)
	var cl: String = _resolve_climate(climate)
	var m: int = normalize_month(month)
	var climate_map: Dictionary = SCHEDULES[c]
	var year_list: Array = climate_map[cl]
	var entry: Array = year_list[m]
	var stage: String = str(entry[0])
	var raw: float = float(CROP_WATER_BASE[c]) * float(STAGE_WATER_FACTOR[stage]) * float(CLIMATE_WATER_MULT[cl])
	return snappedf(raw, 0.0001)

static func get_state(crop: String, month: int, climate: String) -> Dictionary:
	var fb: bool = (not is_valid_crop(crop)) or (not is_valid_climate(climate))
	var c: String = _resolve_crop(crop)
	var cl: String = _resolve_climate(climate)
	var m: int = normalize_month(month)
	var climate_map: Dictionary = SCHEDULES[c]
	var year_list: Array = climate_map[cl]
	var entry: Array = year_list[m]
	var stage: String = str(entry[0])
	var height: float = clampf(float(entry[1]), 0.0, 1.0)
	var harvest_amount: float = maxf(0.0, float(entry[2]))
	var color_map: Dictionary = STAGE_COLORS[c]
	var color_hex: String = str(color_map[stage])
	var color_val: Color = Color.html(color_hex)
	return {
		"crop": c,
		"climate": cl,
		"month": m,
		"stage": stage,
		"height": height,
		"color": color_val,
		"color_hex": color_hex,
		"harvest_amount": harvest_amount,
		"tractors_out": TRACTOR_STAGES.has(stage),
		"water_need": get_water_need(c, m, cl),
		"used_fallback": fb,
	}

static func get_state_interpolated(crop: String, month_float: float, climate: String) -> Dictionary:
	var wrapped: float = fposmod(month_float, float(MONTHS_PER_YEAR))
	var m0: int = posmod(int(floor(wrapped)), MONTHS_PER_YEAR)
	var m1: int = posmod(m0 + 1, MONTHS_PER_YEAR)
	var frac: float = clampf(wrapped - floor(wrapped), 0.0, 1.0)
	var st0: Dictionary = get_state(crop, m0, climate)
	var st1: Dictionary = get_state(crop, m1, climate)
	var out: Dictionary = st0.duplicate()
	var c0: Color = st0["color"]
	var c1: Color = st1["color"]
	out["height"] = snappedf(lerpf(float(st0["height"]), float(st1["height"]), frac), 0.0001)
	out["color"] = c0.lerp(c1, frac)
	out["water_need"] = snappedf(lerpf(float(st0["water_need"]), float(st1["water_need"]), frac), 0.0001)
	out["month_progress"] = snappedf(frac, 0.0001)
	return out

static func harvest_for_tiles(crop: String, month: int, climate: String, tile_count: int) -> int:
	var tiles: int = clampi(tile_count, 0, MAX_TILES_CLAMP)
	var st: Dictionary = get_state(crop, month, climate)
	return int(round(float(st["harvest_amount"]) * float(tiles)))

## Harvest adjusted by the year's harvest quality multiplier (bumper, good, normal, poor, bad).
static func adjusted_harvest_for_tiles(crop: String, month: int, climate: String, tile_count: int, year_mult: float = 1.0) -> int:
	var base: int = harvest_for_tiles(crop, month, climate, tile_count)
	var mult: float = clampf(year_mult, 0.25, 2.0)
	return int(round(float(base) * mult))

## Deterministic annual harvest quality for a year, map seed, climate, and water supply ratio (0..1).
static func year_quality(year: int, seed_value: int, climate: String, water_ratio: float = 1.0) -> Dictionary:
	var cl: String = _resolve_climate(climate)
	var wr: float = clampf(water_ratio, 0.0, 1.0)
	var roll: int = absi(hash([seed_value, year, cl, 4099])) % 100
	var grade: String = YEAR_GRADE_NORMAL
	if roll < 14:
		grade = YEAR_GRADE_BAD
	elif roll < 32:
		grade = YEAR_GRADE_POOR
	elif roll < 70:
		grade = YEAR_GRADE_NORMAL
	elif roll < 88:
		grade = YEAR_GRADE_GOOD
	else:
		grade = YEAR_GRADE_BUMPER

	# Severe water shortage downgrades even a good weather year.
	var reason: String = "Typical seasonal weather yielded an average harvest."
	if wr < 0.45:
		grade = YEAR_GRADE_BAD
		reason = "Water shortage sharply cut the harvest."
	elif wr < 0.75 and (grade == YEAR_GRADE_BUMPER or grade == YEAR_GRADE_GOOD or grade == YEAR_GRADE_NORMAL):
		grade = YEAR_GRADE_POOR
		reason = "Low irrigation water reduced crop yields."
	elif grade == YEAR_GRADE_BUMPER:
		reason = "Steady rain and mild growing weather produced an abundant harvest."
	elif grade == YEAR_GRADE_GOOD:
		reason = "Favourable growing conditions lifted crop yields."
	elif grade == YEAR_GRADE_POOR:
		reason = "Irregular weather or dry spells reduced crop yields."
	elif grade == YEAR_GRADE_BAD:
		reason = "Severe drought or late frost sharply cut the harvest."

	var base_mult: float = float(YEAR_GRADE_MULTIPLIERS[grade])
	var water_mod: float = lerpf(0.75, 1.0, wr)
	var final_mult: float = snappedf(clampf(base_mult * water_mod, 0.45, 1.35), 0.01)
	return {
		"year": year,
		"climate": cl,
		"grade": grade,
		"label": str(YEAR_GRADE_LABELS[grade]),
		"multiplier": final_mult,
		"water_ratio": snappedf(wr, 0.01),
		"reason": reason,
	}

static func spoilage_rate(crop: String) -> float:
	var c: String = _resolve_crop(crop)
	return float(CROP_SPOILAGE_MONTHLY.get(c, 0.05))

static func crop_value(crop: String) -> float:
	var c: String = _resolve_crop(crop)
	return float(CROP_BASE_VALUE.get(c, 4.0))

static func harvest_months(crop: String, climate: String) -> Array[int]:
	var months: Array[int] = []
	for m: int in range(MONTHS_PER_YEAR):
		if float(get_state(crop, m, climate)["harvest_amount"]) > 0.0:
			months.append(m)
	return months

static func year_schedule(crop: String, climate: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for m: int in range(MONTHS_PER_YEAR):
		list.append(get_state(crop, m, climate))
	return list

static func annual_harvest(crop: String, climate: String) -> float:
	var total: float = 0.0
	for st: Dictionary in year_schedule(crop, climate):
		total += float(st["harvest_amount"])
	return total

static func crop_name(crop: String) -> String:
	var c: String = _resolve_crop(crop)
	return str(CROP_DISPLAY_NAMES.get(c, c.capitalize()))

static func stage_name_plain(stage: String) -> String:
	match stage.strip_edges().to_lower():
		STAGE_BARE:
			return "Fallow / Bare"
		STAGE_SOWN:
			return "Sown"
		STAGE_GROWING:
			return "Growing"
		STAGE_RIPE:
			return "Ripe"
		STAGE_HARVESTED:
			return "Harvested"
		_:
			return stage.capitalize()
