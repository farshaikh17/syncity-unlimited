class_name MarketDays
extends RefCounted

# H2. MarketDays (improved) — Deterministic Weekly & Seasonal Market Schedule,
# Spatial Stall Layout, and Monthly Shop-Bonus Engine for Syncity Unlimited.
# GDScript not run in Godot (translated 1-to-1 from verified Python module).

const TILE_SIZE_M: float = 8.0
const DAYS_PER_WEEK: int = 7
const DAYS_PER_MONTH: int = 30
const HOURS_PER_DAY: float = 24.0

const MARKET_FARMERS: String = "farmers"
const MARKET_CRAFTS: String = "crafts"
const MARKET_FLEA: String = "flea"
const MARKET_NIGHT: String = "night"

const PHASE_CLOSED: String = "closed"
const PHASE_SETUP: String = "setup"
const PHASE_OPEN: String = "open"
const PHASE_TEARDOWN: String = "teardown"
const PHASE_CANCELLED_WEATHER: String = "cancelled_weather"

const WEATHER_CLEAR: String = "clear"
const WEATHER_CLOUDY: String = "cloudy"
const WEATHER_LIGHT_RAIN: String = "light_rain"
const WEATHER_HEAVY_RAIN: String = "heavy_rain"
const WEATHER_SNOW: String = "snow"
const WEATHER_STORM: String = "storm"

const SEASON_SPRING: String = "spring"
const SEASON_SUMMER: String = "summer"
const SEASON_AUTUMN: String = "autumn"
const SEASON_WINTER: String = "winter"

const SETUP_DURATION_H: float = 1.0
const TEARDOWN_DURATION_H: float = 1.0

const DAY_MARKET_OPEN_H: float = 8.0
const DAY_MARKET_CLOSE_H: float = 14.0
const NIGHT_MARKET_OPEN_H: float = 17.5
const NIGHT_MARKET_CLOSE_H: float = 22.5

const WEATHER_MULTIPLIERS: Dictionary = {
	"clear": 1.00,
	"cloudy": 0.95,
	"light_rain": 0.65,
	"heavy_rain": 0.25,
	"snow": 0.35,
	"storm": 0.00,
}

const SEASON_MULTIPLIERS: Dictionary = {
	"spring": 1.00,
	"summer": 1.10,
	"autumn": 1.00,
	"winter": 0.70,
}

const STALL_WIDTH_M: float = 3.0
const STALL_DEPTH_M: float = 2.5
const STALL_GAP_M: float = 0.6
const AISLE_WIDTH_M: float = 4.0
const PLAZA_MARGIN_M: float = 2.0
const MAX_STALLS_PER_SITE: int = 48
const MIN_STALLS_WHEN_OPEN: int = 2
const MIN_PLAZA_WIDTH_M: float = 8.0
const MIN_PLAZA_DEPTH_M: float = 8.0

const BONUS_RADIUS_M: float = 80.0
const BASE_SINGLE_MARKET_BONUS: float = 0.12
const WEALTH_BONUS_SCALE: Array[float] = [0.85, 1.00, 1.20]
const STACK_DECAY_FACTOR: float = 0.50
const MAX_STACKED_SHOP_BONUS: float = 0.22

const STALL_TYPES_BY_MARKET: Dictionary = {
	"farmers": ["produce", "bakery", "dairy", "flowers", "spices"],
	"crafts": ["pottery", "textiles", "woodwork", "jewelry", "prints"],
	"flea": ["books", "vinyl", "antiques", "tools", "clothing"],
	"night": ["street_food", "noodles", "drinks", "lanterns", "desserts"],
}


static func _hash_u32(seed_val: int, a: int, b: int, c: int = 0) -> int:
	var x: int = (seed_val & 0xFFFFFFFF) ^ ((a * 0x9E3779B1) & 0xFFFFFFFF)
	x = ((x ^ (x >> 16)) * 0x85EBCA6B) & 0xFFFFFFFF
	x = (x ^ ((b * 0xC2B2AE35) & 0xFFFFFFFF)) & 0xFFFFFFFF
	x = ((x ^ (x >> 13)) * 0x27D4EB2F) & 0xFFFFFFFF
	x = (x ^ ((c * 0x165667B1) & 0xFFFFFFFF)) & 0xFFFFFFFF
	x = (x ^ (x >> 16)) & 0xFFFFFFFF
	return x


static func _hash_float(seed_val: int, a: int, b: int, c: int = 0) -> float:
	return float(_hash_u32(seed_val, a, b, c)) / 4294967296.0


static func pick_market_type(site_id: int, wealth_tier: int, district_density: int, city_seed: int) -> String:
	var w: int = clampi(wealth_tier, 0, 2)
	var d: int = clampi(district_density, 0, 2)
	var roll: float = _hash_float(city_seed, site_id, w * 7 + d, 11)
	if d == 2 and roll < 0.35:
		return MARKET_NIGHT
	if w == 2:
		if roll < 0.55:
			return MARKET_FARMERS
		if roll < 0.85:
			return MARKET_CRAFTS
		return MARKET_NIGHT
	if w == 0:
		if roll < 0.45:
			return MARKET_FLEA
		if roll < 0.80:
			return MARKET_FARMERS
		return MARKET_NIGHT
	if roll < 0.40:
		return MARKET_FARMERS
	if roll < 0.68:
		return MARKET_CRAFTS
	if roll < 0.88:
		return MARKET_FLEA
	return MARKET_NIGHT


static func pick_market_days(site_id: int, district_density: int, city_seed: int) -> Array[int]:
	var d: int = clampi(district_density, 0, 2)
	var days: Array[int] = []
	if d == 0:
		var day_val: int = 5 if (_hash_u32(city_seed, site_id, 1, 23) % 100) < 60 else 6
		days.append(day_val)
		return days
	if d == 1:
		var first_day: int = 5 if (_hash_u32(city_seed, site_id, 2, 23) % 2) == 0 else 6
		var mid_day: int = 2 if (_hash_u32(city_seed, site_id, 3, 23) % 2) == 0 else 3
		days.append(mid_day)
		days.append(first_day)
		days.sort()
		return days
	var extra: bool = (_hash_u32(city_seed, site_id, 4, 23) % 100) < 55
	if extra:
		days = [2, 5, 6]
	else:
		days = [3, 6]
	days.sort()
	return days


static func evaluate_phase(
	market_type: String,
	is_market_day: bool,
	hour_24: float,
	weather: String,
	season: String
) -> Dictionary:
	if not is_market_day:
		return {
			"phase": PHASE_CLOSED,
			"activity_factor": 0.0,
			"weather_factor": 0.0,
			"is_active": false,
		}
	var h: float = fposmod(hour_24, HOURS_PER_DAY) if is_finite(hour_24) else 0.0
	var w_mult: float = float(WEATHER_MULTIPLIERS.get(weather, 1.0))
	var s_mult: float = float(SEASON_MULTIPLIERS.get(season, 1.0))
	if w_mult <= 0.0:
		return {
			"phase": PHASE_CANCELLED_WEATHER,
			"activity_factor": 0.0,
			"weather_factor": 0.0,
			"is_active": false,
		}
	var open_h: float = NIGHT_MARKET_OPEN_H if market_type == MARKET_NIGHT else DAY_MARKET_OPEN_H
	var close_h: float = NIGHT_MARKET_CLOSE_H if market_type == MARKET_NIGHT else DAY_MARKET_CLOSE_H
	var setup_start: float = open_h - SETUP_DURATION_H
	var teardown_end: float = close_h + TEARDOWN_DURATION_H
	var env_factor: float = clampf(w_mult * s_mult, 0.0, 1.15)
	if h < setup_start or h >= teardown_end:
		return {
			"phase": PHASE_CLOSED,
			"activity_factor": 0.0,
			"weather_factor": env_factor,
			"is_active": false,
		}
	if h < open_h:
		var t: float = clampf((h - setup_start) / SETUP_DURATION_H, 0.0, 1.0)
		var smooth: float = t * t * (3.0 - 2.0 * t)
		return {
			"phase": PHASE_SETUP,
			"activity_factor": snappedf(smooth * 0.35 * env_factor, 0.0001),
			"weather_factor": env_factor,
			"is_active": true,
		}
	if h < close_h:
		var mid: float = 0.5 * (open_h + close_h)
		var half_span: float = maxf(0.5 * (close_h - open_h), 0.1)
		var norm_dist: float = absf(h - mid) / half_span
		var curve: float = 0.80 + 0.20 * (1.0 - norm_dist * norm_dist)
		return {
			"phase": PHASE_OPEN,
			"activity_factor": snappedf(clampf(curve * env_factor, 0.0, 1.15), 0.0001),
			"weather_factor": env_factor,
			"is_active": true,
		}
	var t_down: float = clampf(1.0 - (h - close_h) / TEARDOWN_DURATION_H, 0.0, 1.0)
	var smooth_down: float = t_down * t_down * (3.0 - 2.0 * t_down)
	return {
		"phase": PHASE_TEARDOWN,
		"activity_factor": snappedf(smooth_down * 0.25 * env_factor, 0.0001),
		"weather_factor": env_factor,
		"is_active": true,
	}


static func generate_stall_slots(
	site_id: int,
	market_type: String,
	plaza_width_m: float,
	plaza_depth_m: float,
	target_stall_count: int,
	city_seed: int
) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	if target_stall_count <= 0 or not is_finite(plaza_width_m) or not is_finite(plaza_depth_m):
		return slots
	if plaza_width_m < MIN_PLAZA_WIDTH_M or plaza_depth_m < MIN_PLAZA_DEPTH_M:
		return slots
	var usable_w: float = plaza_width_m - 2.0 * PLAZA_MARGIN_M
	var usable_d: float = plaza_depth_m - 2.0 * PLAZA_MARGIN_M
	if usable_w < STALL_WIDTH_M or usable_d < STALL_DEPTH_M:
		return slots
	var cols: int = int(floor((usable_w + STALL_GAP_M) / (STALL_WIDTH_M + STALL_GAP_M)))
	if cols <= 0:
		return slots
	var row_y: Array[float] = []
	var row_facing: Array[float] = []
	var y_cursor: float = PLAZA_MARGIN_M + 0.5 * STALL_DEPTH_M
	var row_idx: int = 0
	while y_cursor + 0.5 * STALL_DEPTH_M <= plaza_depth_m - PLAZA_MARGIN_M + 0.000001:
		row_y.append(y_cursor)
		row_facing.append(90.0 if (row_idx % 2 == 0) else 270.0)
		if row_idx % 2 == 0:
			y_cursor += STALL_DEPTH_M + AISLE_WIDTH_M
		else:
			y_cursor += STALL_DEPTH_M + STALL_GAP_M
		row_idx += 1
	if row_y.is_empty():
		return slots
	var total_slots: int = cols * row_y.size()
	var count: int = clampi(target_stall_count, 0, mini(total_slots, MAX_STALLS_PER_SITE))
	if count <= 0:
		return slots
	var used_w: float = float(cols) * STALL_WIDTH_M + float(maxi(0, cols - 1)) * STALL_GAP_M
	var x_start: float = 0.5 * (plaza_width_m - used_w) + 0.5 * STALL_WIDTH_M
	var stall_types: Array = STALL_TYPES_BY_MARKET.get(market_type, STALL_TYPES_BY_MARKET[MARKET_FARMERS])
	var placed: int = 0
	for r_i: int in range(row_y.size()):
		for c_i: int in range(cols):
			if placed >= count:
				break
			var x_m: float = x_start + float(c_i) * (STALL_WIDTH_M + STALL_GAP_M)
			var h_val: int = _hash_u32(city_seed, site_id, r_i * 100 + c_i, 71)
			var s_type: String = str(stall_types[h_val % stall_types.size()])
			var color_idx: int = (h_val >> 8) % 6
			slots.append({
				"slot_index": placed,
				"x_m": snappedf(x_m, 0.001),
				"y_m": snappedf(row_y[r_i], 0.001),
				"facing_deg": row_facing[r_i],
				"stall_type": s_type,
				"canopy_color_idx": color_idx,
			})
			placed += 1
		if placed >= count:
			break
	return slots


static func plan_site(
	site_id: int,
	x_m: float,
	y_m: float,
	plaza_width_m: float,
	plaza_depth_m: float,
	wealth_tier: int,
	district_density: int,
	day_of_week: int,
	hour_24: float,
	weather: String,
	season: String,
	city_seed: int,
	include_slots: bool = true
) -> Dictionary:
	var w: int = clampi(wealth_tier, 0, 2)
	var d: int = clampi(district_density, 0, 2)
	var dow: int = posmod(day_of_week, DAYS_PER_WEEK)
	var m_type: String = pick_market_type(site_id, w, d, city_seed)
	var days: Array[int] = pick_market_days(site_id, d, city_seed)
	var is_m_day: bool = days.has(dow)
	var phase_info: Dictionary = evaluate_phase(m_type, is_m_day, hour_24, weather, season)
	var activity: float = float(phase_info["activity_factor"])
	var phase: String = str(phase_info["phase"])
	var pw: float = maxf(0.0, plaza_width_m) if is_finite(plaza_width_m) else 0.0
	var pd: float = maxf(0.0, plaza_depth_m) if is_finite(plaza_depth_m) else 0.0
	var base_stalls: int = clampi(int(floor((pw * pd) / 28.0)), 0, MAX_STALLS_PER_SITE)
	var stall_count: int = 0
	if bool(phase_info["is_active"]) and base_stalls > 0:
		var scaled: int = int(round(float(base_stalls) * clampf(float(phase_info["weather_factor"]), 0.0, 1.0)))
		stall_count = clampi(maxi(MIN_STALLS_WHEN_OPEN, scaled), 0, base_stalls)
	var slots: Array[Dictionary] = []
	if include_slots and stall_count > 0:
		slots = generate_stall_slots(site_id, m_type, pw, pd, stall_count, city_seed)
		stall_count = slots.size()
	var peak_bonus: float = snappedf(BASE_SINGLE_MARKET_BONUS * WEALTH_BONUS_SCALE[w] * activity, 0.00001)
	return {
		"site_id": site_id,
		"x_m": x_m,
		"y_m": y_m,
		"market_type": m_type,
		"market_days": days,
		"phase": phase,
		"is_active": bool(phase_info["is_active"]) and stall_count > 0,
		"activity_factor": activity,
		"stall_count": stall_count,
		"stalls": slots,
		"shop_bonus_peak": peak_bonus,
		"bonus_radius_m": BONUS_RADIUS_M,
	}


static func evaluate_shop_bonus_from_markets(
	shop_x_m: float,
	shop_y_m: float,
	planned_markets: Array[Dictionary]
) -> float:
	if planned_markets.is_empty() or not is_finite(shop_x_m) or not is_finite(shop_y_m):
		return 0.0
	var contributions: Array[float] = []
	var r_sq: float = BONUS_RADIUS_M * BONUS_RADIUS_M
	for m: Dictionary in planned_markets:
		if not bool(m.get("is_active", false)):
			continue
		var peak: float = float(m.get("shop_bonus_peak", 0.0))
		if peak <= 0.0:
			continue
		var dx: float = shop_x_m - float(m.get("x_m", 0.0))
		var dy: float = shop_y_m - float(m.get("y_m", 0.0))
		var d_sq: float = dx * dx + dy * dy
		if d_sq >= r_sq:
			continue
		var falloff: float = 1.0 - (sqrt(d_sq) / BONUS_RADIUS_M)
		contributions.append(peak * falloff)
	if contributions.is_empty():
		return 0.0
	contributions.sort()
	contributions.reverse()
	var total: float = 0.0
	var weight: float = 1.0
	for c: float in contributions:
		total += c * weight
		weight *= STACK_DECAY_FACTOR
	return snappedf(clampf(total, 0.0, MAX_STACKED_SHOP_BONUS), 0.00001)


static func compute_monthly_market_summary(
	site_id: int,
	plaza_width_m: float,
	plaza_depth_m: float,
	wealth_tier: int,
	district_density: int,
	month_start_dow: int,
	daily_weather: Array[String],
	season: String,
	city_seed: int
) -> Dictionary:
	var w: int = clampi(wealth_tier, 0, 2)
	var d: int = clampi(district_density, 0, 2)
	var start_dow: int = posmod(month_start_dow, DAYS_PER_WEEK)
	var m_type: String = pick_market_type(site_id, w, d, city_seed)
	var days: Array[int] = pick_market_days(site_id, d, city_seed)
	var scheduled_days: int = 0
	var held_days: int = 0
	var cancelled_days: int = 0
	var total_bonus_day_equiv: float = 0.0
	var sample_hour: float = 19.5 if m_type == MARKET_NIGHT else 11.0
	for day_i: int in range(DAYS_PER_MONTH):
		var dow: int = (start_dow + day_i) % DAYS_PER_WEEK
		if not days.has(dow):
			continue
		scheduled_days += 1
		var weather_today: String = daily_weather[day_i] if day_i < daily_weather.size() else WEATHER_CLEAR
		var plan: Dictionary = plan_site(
			site_id, 0.0, 0.0, plaza_width_m, plaza_depth_m,
			w, d, dow, sample_hour, weather_today, season, city_seed, false
		)
		if str(plan["phase"]) == PHASE_CANCELLED_WEATHER:
			cancelled_days += 1
		elif bool(plan["is_active"]):
			held_days += 1
			total_bonus_day_equiv += float(plan["shop_bonus_peak"])
	var monthly_avg_shop_bonus: float = snappedf(total_bonus_day_equiv / float(DAYS_PER_MONTH), 0.00001)
	return {
		"site_id": site_id,
		"market_type": m_type,
		"scheduled_days": scheduled_days,
		"held_days": held_days,
		"cancelled_days": cancelled_days,
		"monthly_avg_shop_bonus": monthly_avg_shop_bonus,
	}
