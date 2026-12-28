# I8. FireAndRescue — Syncity Unlimited (Worker I)
# GDScript not run in Godot.
# Plain deterministic logic: extends RefCounted, no scenes, nodes, or files.

class_name FireAndRescue
extends RefCounted

const TILE_METRES: float = 8.0
const SPREAD_RADIUS_TILES: int = 3
const SPREAD_RADIUS_METRES: float = 24.0
const MAX_SIM_MINUTES: int = 180
const MAX_BUILDINGS_CAP: int = 200000

const BASE_IGNITION_RISK: Dictionary = {
	"residential": 0.0020,
	"commercial": 0.0025,
	"office": 0.0012,
	"industrial": 0.0055,
	"civic": 0.0008,
}
const AGE_RISK_PER_YEAR: float = 0.00004
const MAX_AGE_RISK_BONUS: float = 0.0040
const ABANDONED_RISK_MULT: float = 1.80
const PREVENTION_MAX_REDUCTION: float = 0.65
const MAX_IGNITION_PROB: float = 0.25

const INITIAL_FIRE_INTENSITY: float = 18.0
const MAX_FIRE_INTENSITY: float = 100.0
const GROWTH_RATE_PER_MIN: float = 6.5
const DAMAGE_PER_INTENSITY_MIN: float = 0.085
const BURN_DOWN_THRESHOLD: float = 100.0
const SUPPRESSION_RATE_WATERED: float = 22.0
const SUPPRESSION_RATE_DRY: float = 6.0
const DEFAULT_TRUCK_SPEED_M_PER_MIN: float = 420.0

const SPREAD_MIN_INTENSITY: float = 35.0
const SPREAD_HEAT_BASE: float = 16.0
const IGNITION_HEAT_THRESHOLD: float = 100.0
const WIND_SPREAD_BONUS: float = 0.45
const WATER_SPRINKLER_HEAT_DAMP: float = 0.85


static func _clamp_f(val: float, lo: float, hi: float) -> float:
	if val < lo:
		return lo
	if val > hi:
		return hi
	return val


static func _clamp_i(val: int, lo: int, hi: int) -> int:
	if val < lo:
		return lo
	if val > hi:
		return hi
	return val


static func _det_hash_unit(seed_val: int, key_str: String, step: int) -> float:
	var h: int = (seed_val * 2654435761 + step * 374761393) & 0xFFFFFFFF
	for idx: int in range(key_str.length()):
		h = ((h ^ key_str.unicode_at(idx)) * 16777619) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	h = (h * 0x7FEB352D) & 0xFFFFFFFF
	h = h ^ (h >> 15)
	return float(h & 0xFFFFFF) / float(0x1000000)


static func compute_ignition_risk(
	building_type: String,
	age_years: float,
	flammability: float,
	station_coverage: float,
	abandoned: bool
) -> float:
	var btype: String = building_type.to_lower()
	var base: float = float(BASE_IGNITION_RISK.get(btype, BASE_IGNITION_RISK["residential"]))
	var age: float = _clamp_f(age_years, 0.0, 200.0)
	var flam: float = _clamp_f(flammability, 0.1, 2.0)
	var cov: float = _clamp_f(station_coverage, 0.0, 1.0)

	var age_bonus: float = minf(MAX_AGE_RISK_BONUS, age * AGE_RISK_PER_YEAR)
	var risk: float = (base + age_bonus) * flam
	if abandoned:
		risk *= ABANDONED_RISK_MULT
	risk *= (1.0 - cov * PREVENTION_MAX_REDUCTION)
	return snappedf(_clamp_f(risk, 0.0, MAX_IGNITION_PROB), 0.000001)


static func compute_arrival_minutes(
	distance_tiles: float,
	traffic_factor: float = 1.0,
	station_upgrade_level: int = 1
) -> float:
	var dist_t: float = maxf(0.0, distance_tiles)
	if dist_t == 0.0:
		return 0.0
	var dist_m: float = dist_t * TILE_METRES
	var traf: float = _clamp_f(traffic_factor, 0.15, 2.0)
	var lvl: int = _clamp_i(station_upgrade_level, 1, 5)
	var speed_mult: float = 1.0 + 0.12 * float(lvl - 1)
	var eff_speed: float = DEFAULT_TRUCK_SPEED_M_PER_MIN * traf * speed_mult
	return snappedf(dist_m / eff_speed, 0.001)


static func simulate_building_fire(
	arrival_minutes: float,
	flammability: float = 1.0,
	has_water: bool = true,
	fire_power: float = 1.0,
	max_minutes: int = MAX_SIM_MINUTES
) -> Dictionary:
	var arr: float = maxf(0.0, arrival_minutes)
	var flam: float = _clamp_f(flammability, 0.1, 2.0)
	var pwr: float = _clamp_f(fire_power, 0.1, 5.0)
	var limit: int = _clamp_i(max_minutes, 1, 360)

	var intensity: float = INITIAL_FIRE_INTENSITY
	var damage: float = 0.0
	var peak_intensity: float = intensity
	var minute: int = 0
	var burned_down: bool = false
	var extinguished: bool = false

	while minute < limit:
		minute += 1
		if float(minute) <= arr:
			intensity = minf(MAX_FIRE_INTENSITY, intensity + GROWTH_RATE_PER_MIN * flam)
		else:
			var supp_base: float = SUPPRESSION_RATE_WATERED if has_water else SUPPRESSION_RATE_DRY
			var net_change: float = (GROWTH_RATE_PER_MIN * flam * 0.35) - (supp_base * pwr)
			intensity = _clamp_f(intensity + net_change, 0.0, MAX_FIRE_INTENSITY)

		if intensity > peak_intensity:
			peak_intensity = intensity

		damage += intensity * DAMAGE_PER_INTENSITY_MIN * (0.75 + 0.25 * flam)
		if damage >= BURN_DOWN_THRESHOLD:
			damage = BURN_DOWN_THRESHOLD
			burned_down = true
			break
		if float(minute) > arr and intensity <= 0.0:
			extinguished = true
			break

	var status_str: String = "still_burning"
	if burned_down:
		status_str = "burned_down"
	elif extinguished:
		status_str = "extinguished"

	return {
		"arrival_minutes": snappedf(arr, 0.01),
		"has_water": has_water,
		"fire_power": snappedf(pwr, 0.01),
		"damage_pct": snappedf(damage, 0.01),
		"peak_intensity": snappedf(peak_intensity, 0.01),
		"minutes_elapsed": minute,
		"burned_down": burned_down,
		"status": status_str,
		"repair_cost_frac": 1.0 if burned_down else snappedf(damage / 100.0, 0.0001),
	}


static func simulate_incident(
	buildings: Array,
	initial_fire_ids: Array,
	wind_speed: float = 0.0,
	max_minutes: int = 60
) -> Dictionary:
	if buildings.is_empty():
		return {
			"buildings": [],
			"total_ignited": 0,
			"spread_count": 0,
			"burned_down_count": 0,
			"extinguished_count": 0,
			"minutes_simulated": 0,
		}

	var limit: int = _clamp_i(max_minutes, 1, MAX_SIM_MINUTES)
	var wind: float = _clamp_f(wind_speed, 0.0, 2.0)
	var fire_set: Dictionary = {}
	for fid: Variant in initial_fire_ids:
		fire_set[str(fid)] = true

	var state: Array = []
	var grid: Dictionary = {}
	var cell_size: int = maxi(1, SPREAD_RADIUS_TILES)
	var n: int = buildings.size()

	for idx: int in range(n):
		var raw: Dictionary = buildings[idx]
		var b_id: String = str(raw.get("id", "b_" + str(idx)))
		var tx: int = int(raw.get("tile_x", 0))
		var ty: int = int(raw.get("tile_y", 0))
		var flam: float = _clamp_f(float(raw.get("flammability", 1.0)), 0.1, 2.0)
		var has_water: bool = bool(raw.get("has_water", true))
		var arr: float = maxf(0.0, float(raw.get("arrival_minutes", 5.0)))
		var pwr: float = _clamp_f(float(raw.get("fire_power", 1.0)), 0.1, 5.0)
		var burning: bool = fire_set.has(b_id)

		state.append({
			"id": b_id,
			"tile_x": tx,
			"tile_y": ty,
			"flammability": flam,
			"has_water": has_water,
			"arrival_minutes": arr,
			"fire_power": pwr,
			"burning": burning,
			"ignited_at": 0 if burning else -1,
			"intensity": INITIAL_FIRE_INTENSITY if burning else 0.0,
			"heat": IGNITION_HEAT_THRESHOLD if burning else 0.0,
			"damage_pct": 0.0,
			"burned_down": false,
			"extinguished": false,
			"spread_source": "",
		})

		var cx: int = int(floor(float(tx) / float(cell_size)))
		var cy: int = int(floor(float(ty) / float(cell_size)))
		var key: Vector2i = Vector2i(cx, cy)
		if not grid.has(key):
			grid[key] = []
		var bucket: Array = grid[key]
		bucket.append(idx)

	var minutes_run: int = 0
	for minute: int in range(1, limit + 1):
		var active_indices: Array[int] = []
		for i: int in range(n):
			var b: Dictionary = state[i]
			if bool(b["burning"]) and not bool(b["burned_down"]) and not bool(b["extinguished"]):
				active_indices.append(i)
		if active_indices.is_empty():
			break
		minutes_run = minute

		for i: int in active_indices:
			var b: Dictionary = state[i]
			var local_elapsed: int = minute - int(b["ignited_at"])
			var flam_b: float = float(b["flammability"])
			if float(local_elapsed) <= float(b["arrival_minutes"]):
				b["intensity"] = minf(MAX_FIRE_INTENSITY, float(b["intensity"]) + GROWTH_RATE_PER_MIN * flam_b)
			else:
				var supp: float = SUPPRESSION_RATE_WATERED if bool(b["has_water"]) else SUPPRESSION_RATE_DRY
				var net: float = (GROWTH_RATE_PER_MIN * flam_b * 0.35) - (supp * float(b["fire_power"]))
				b["intensity"] = _clamp_f(float(b["intensity"]) + net, 0.0, MAX_FIRE_INTENSITY)

			b["damage_pct"] = float(b["damage_pct"]) + float(b["intensity"]) * DAMAGE_PER_INTENSITY_MIN * (0.75 + 0.25 * flam_b)
			if float(b["damage_pct"]) >= BURN_DOWN_THRESHOLD:
				b["damage_pct"] = BURN_DOWN_THRESHOLD
				b["burned_down"] = true
				b["burning"] = false
				b["intensity"] = 0.0
			elif float(local_elapsed) > float(b["arrival_minutes"]) and float(b["intensity"]) <= 0.0:
				b["extinguished"] = true
				b["burning"] = false
				b["intensity"] = 0.0

		var heat_deltas: Dictionary = {}
		var heat_sources: Dictionary = {}
		for i: int in active_indices:
			var src: Dictionary = state[i]
			if not bool(src["burning"]) or float(src["intensity"]) < SPREAD_MIN_INTENSITY:
				continue
			var cx: int = int(floor(float(int(src["tile_x"])) / float(cell_size)))
			var cy: int = int(floor(float(int(src["tile_y"])) / float(cell_size)))
			var intensity_frac: float = float(src["intensity"]) / MAX_FIRE_INTENSITY

			for dx: int in range(-1, 2):
				for dy: int in range(-1, 2):
					var bkey: Vector2i = Vector2i(cx + dx, cy + dy)
					if not grid.has(bkey):
						continue
					var bucket: Array = grid[bkey]
					for j_var: Variant in bucket:
						var j: int = int(j_var)
						if j == i:
							continue
						var dst: Dictionary = state[j]
						if bool(dst["burning"]) or bool(dst["burned_down"]) or bool(dst["extinguished"]):
							continue
						var dt_x: float = float(int(dst["tile_x"]) - int(src["tile_x"]))
						var dt_y: float = float(int(dst["tile_y"]) - int(src["tile_y"]))
						var dist_m: float = sqrt(dt_x * dt_x + dt_y * dt_y) * TILE_METRES
						if dist_m > SPREAD_RADIUS_METRES:
							continue
						var dist_tiles: float = dist_m / TILE_METRES
						var falloff: float = 1.0 / (1.0 + (dist_tiles * dist_tiles) * 0.65)
						var water_damp: float = WATER_SPRINKLER_HEAT_DAMP if bool(dst["has_water"]) else 1.0
						var heat_add: float = (
							SPREAD_HEAT_BASE
							* intensity_frac
							* falloff
							* (1.0 + wind * WIND_SPREAD_BONUS)
							* float(dst["flammability"])
							* water_damp
						)
						if not heat_deltas.has(j):
							heat_deltas[j] = heat_add
							heat_sources[j] = str(src["id"])
						else:
							heat_deltas[j] = float(heat_deltas[j]) + heat_add

		var keys_sorted: Array = heat_deltas.keys()
		keys_sorted.sort()
		for j_var: Variant in keys_sorted:
			var j: int = int(j_var)
			var dst: Dictionary = state[j]
			dst["heat"] = float(dst["heat"]) + float(heat_deltas[j])
			if float(dst["heat"]) >= IGNITION_HEAT_THRESHOLD:
				dst["burning"] = true
				dst["ignited_at"] = minute
				dst["intensity"] = INITIAL_FIRE_INTENSITY
				dst["spread_source"] = str(heat_sources[j])

	var total_ignited: int = 0
	var spread_count: int = 0
	var burned_down_count: int = 0
	var extinguished_count: int = 0
	var out_list: Array = []

	for i: int in range(n):
		var b: Dictionary = state[i]
		if int(b["ignited_at"]) >= 0:
			total_ignited += 1
			if str(b["spread_source"]) != "":
				spread_count += 1
		var status_str: String = "unharmed"
		if bool(b["burned_down"]):
			burned_down_count += 1
			status_str = "burned_down"
		elif bool(b["extinguished"]):
			extinguished_count += 1
			status_str = "extinguished"
		elif bool(b["burning"]):
			status_str = "still_burning"

		out_list.append({
			"id": b["id"],
			"tile_x": b["tile_x"],
			"tile_y": b["tile_y"],
			"status": status_str,
			"damage_pct": snappedf(float(b["damage_pct"]), 0.01),
			"ignited_at": b["ignited_at"],
			"spread_source": b["spread_source"],
		})

	return {
		"buildings": out_list,
		"total_ignited": total_ignited,
		"spread_count": spread_count,
		"burned_down_count": burned_down_count,
		"extinguished_count": extinguished_count,
		"minutes_simulated": minutes_run,
	}


static func check_monthly_ignitions(
	buildings: Array,
	month_index: int,
	seed_val: int = 42
) -> Array[String]:
	var ignited: Array[String] = []
	var step: int = maxi(0, month_index)
	for idx: int in range(buildings.size()):
		var raw: Dictionary = buildings[idx]
		var b_id: String = str(raw.get("id", "b_" + str(idx)))
		var risk: float = compute_ignition_risk(
			str(raw.get("building_type", "residential")),
			float(raw.get("age_years", 10.0)),
			float(raw.get("flammability", 1.0)),
			float(raw.get("station_coverage", 0.5)),
			bool(raw.get("abandoned", false))
		)
		var roll: float = _det_hash_unit(seed_val, b_id, step)
		if roll < risk:
			ignited.append(b_id)
	return ignited
