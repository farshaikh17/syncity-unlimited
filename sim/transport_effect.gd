class_name TransportEffect
extends RefCounted

# GDScript not run in Godot.
# Syncity Unlimited - Worker I Job 3 (Improved): TransportEffect
# Plain deterministic logic: no scenes, nodes, or file I/O.

const TILE_SIZE_M: float = 8.0
const GRID_WALK_DETOUR_FACTOR: float = 1.25
const DEFAULT_CAR_OCCUPANCY: float = 1.3
const DAYS_PER_MONTH: float = 30.0
const TRIPS_PER_COMMUTER_DAY: float = 2.0
const IDEAL_WAIT_MIN: float = 8.0
const WAIT_DECAY_POWER: float = 1.6
const FREE_RIDE_BONUS: float = 1.10
const PRICE_DECAY_POWER: float = 1.5
const CROWDING_COMFORT_THRESHOLD: float = 0.85
const CROWDING_PENALTY_SLOPE: float = 1.40
const MAX_CRUSH_LOAD_RATIO: float = 1.35
const MAX_SHIFT_SHARE_CAP: float = 0.85
const CONGESTION_PUSH_MAX_MULT: float = 1.35

const MODE_MAX_WALK_M: Dictionary = {
	"bus": 400.0,
	"tram": 520.0,
	"train": 720.0,
	"metro": 800.0,
}

const MODE_BASE_SHIFT: Dictionary = {
	"bus": 0.42,
	"tram": 0.50,
	"train": 0.58,
	"metro": 0.65,
}

const WEALTH_REF_FARE: Dictionary = {
	"poor": 2.0,
	"middle": 4.0,
	"rich": 8.0,
}

const WEALTH_CROWD_SENSITIVITY: Dictionary = {
	"poor": 0.80,
	"middle": 1.00,
	"rich": 1.35,
}


static func _safe_float(val: Variant, default_val: float = 0.0) -> float:
	if val is bool:
		return default_val
	if val is int or val is float:
		var f: float = float(val)
		if is_finite(f):
			return f
	return default_val


static func _clampf_val(val: float, lo: float, hi: float) -> float:
	if val < lo:
		return lo
	if val > hi:
		return hi
	return val


static func _walk_factor(dist_m: float, max_walk_m: float) -> float:
	if max_walk_m <= 0.0 or dist_m >= max_walk_m:
		return 0.0
	if dist_m <= 0.0:
		return 1.0
	var u: float = dist_m / max_walk_m
	return _clampf_val(0.5 * (1.0 + cos(PI * u)), 0.0, 1.0)


static func _wait_factor(wait_min: float) -> float:
	var w: float = maxf(0.0, wait_min)
	if w <= 0.0:
		return 1.0
	return 1.0 / (1.0 + pow(w / IDEAL_WAIT_MIN, WAIT_DECAY_POWER))


static func _price_factor(ticket_price: float, wealth: String) -> float:
	var p: float = maxf(0.0, ticket_price)
	if p == 0.0:
		return FREE_RIDE_BONUS
	var ref: float = float(WEALTH_REF_FARE.get(wealth, 4.0))
	return 1.0 / (1.0 + pow(p / ref, PRICE_DECAY_POWER))


static func _congestion_push_factor(road_congestion: float) -> float:
	var c: float = maxf(0.0, road_congestion)
	if c <= 0.85:
		return 1.0
	return _clampf_val(1.0 + (c - 0.85) * 0.30, 1.0, CONGESTION_PUSH_MAX_MULT)


static func evaluate_transport_effect_improved(
	stop: Dictionary,
	commuter_groups: Array,
	road_baseline_cars: Dictionary = {},
	use_grid_detour: bool = true
) -> Dictionary:
	var stop_id: String = str(stop.get("id", "stop_0"))
	var stop_name: String = str(stop.get("name", stop_id))
	var mode: String = str(stop.get("mode", "bus")).strip_edges().to_lower()
	if not MODE_MAX_WALK_M.has(mode):
		mode = "bus"

	var sx: float = _safe_float(stop.get("x", 0.0), 0.0)
	var sy: float = _safe_float(stop.get("y", 0.0), 0.0)
	var wait_min: float = maxf(0.0, _safe_float(stop.get("wait_time_min", 6.0), 6.0))
	var ticket_price: float = maxf(0.0, _safe_float(stop.get("ticket_price", 2.0), 2.0))
	var capacity_riders: float = maxf(0.0, _safe_float(stop.get("capacity_riders", 500.0), 500.0))
	var existing_riders: float = maxf(0.0, _safe_float(stop.get("existing_riders", 0.0), 0.0))

	var max_walk_m: float = float(MODE_MAX_WALK_M[mode])
	var base_shift: float = float(MODE_BASE_SHIFT[mode])
	var wf: float = _wait_factor(wait_min)
	var detour: float = GRID_WALK_DETOUR_FACTOR if use_grid_detour else 1.0

	var groups_sorted: Array = commuter_groups.duplicate()
	groups_sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", ""))
	)

	var prelim: Array[Dictionary] = []
	var raw_new_riders: float = 0.0

	for g_var in groups_sorted:
		var grp: Dictionary = g_var
		var gid: String = str(grp.get("id", ""))
		if gid == "":
			continue
		var car_commuters: float = maxf(0.0, _safe_float(grp.get("car_commuters", 0.0), 0.0))
		if car_commuters <= 0.0:
			continue
		var gx: float = _safe_float(grp.get("x", 0.0), 0.0)
		var gy: float = _safe_float(grp.get("y", 0.0), 0.0)
		var straight_m: float = Vector2(gx - sx, gy - sy).length() * TILE_SIZE_M
		var origin_walk_m: float = straight_m * detour
		var dest_walk_m: float = maxf(0.0, _safe_float(grp.get("dest_walk_m", 0.0), 0.0))

		var walk_origin_f: float = _walk_factor(origin_walk_m, max_walk_m)
		if walk_origin_f <= 0.0:
			continue
		var walk_dest_f: float = _walk_factor(dest_walk_m, max_walk_m) if dest_walk_m > 0.0 else 1.0
		if walk_dest_f <= 0.0:
			continue
		var walk_f: float = walk_origin_f * (0.55 + 0.45 * walk_dest_f)

		var wealth: String = str(grp.get("wealth", "middle")).strip_edges().to_lower()
		if not WEALTH_REF_FARE.has(wealth):
			wealth = "middle"
		var price_f: float = _price_factor(ticket_price, wealth)
		var cong_ratio: float = _safe_float(grp.get("road_congestion_ratio", 0.80), 0.80)
		var cong_push: float = _congestion_push_factor(cong_ratio)

		var raw_share: float = _clampf_val(base_shift * walk_f * wf * price_f * cong_push, 0.0, MAX_SHIFT_SHARE_CAP)
		var raw_people: float = car_commuters * raw_share
		raw_new_riders += raw_people

		var occ: float = maxf(1.0, _safe_float(grp.get("car_occupancy", DEFAULT_CAR_OCCUPANCY), DEFAULT_CAR_OCCUPANCY))
		var road_ids: Array[String] = []
		for r_var in (grp.get("route_road_ids", []) as Array):
			var rs: String = str(r_var)
			if rs != "":
				road_ids.append(rs)

		prelim.append({
			"group_id": gid,
			"wealth": wealth,
			"origin_walk_m": origin_walk_m,
			"dest_walk_m": dest_walk_m,
			"car_commuters": car_commuters,
			"car_occupancy": occ,
			"raw_people": raw_people,
			"route_road_ids": road_ids,
		})

	if capacity_riders <= 0.0:
		return {
			"stop_id": stop_id,
			"stop_name": stop_name,
			"mode": mode,
			"total_people_switched": 0,
			"turned_away_commuters": int(round(raw_new_riders)),
			"needs_capacity_upgrade": raw_new_riders > 0.0,
			"total_cars_removed": 0,
			"estimated_monthly_fare_income": 0,
			"final_riders_total": int(round(existing_riders)),
			"final_crowding_ratio": 0.0,
			"cars_removed_by_road": [],
			"group_results": [],
		}

	var raw_load_ratio: float = (existing_riders + raw_new_riders) / capacity_riders
	var max_additional: float = maxf(0.0, capacity_riders * MAX_CRUSH_LOAD_RATIO - existing_riders)

	var deterred_list: Array[float] = []
	var deterred_sum: float = 0.0
	for item in prelim:
		var cf: float = 1.0
		if raw_load_ratio > CROWDING_COMFORT_THRESHOLD:
			var excess_crowd: float = raw_load_ratio - CROWDING_COMFORT_THRESHOLD
			var wsens: float = float(WEALTH_CROWD_SENSITIVITY.get(str(item["wealth"]), 1.0))
			cf = 1.0 / (1.0 + CROWDING_PENALTY_SLOPE * wsens * excess_crowd)
		var val: float = float(item["raw_people"]) * cf
		deterred_list.append(val)
		deterred_sum += val

	var cap_scale: float = 1.0
	if deterred_sum > max_additional and deterred_sum > 0.0:
		cap_scale = max_additional / deterred_sum

	var total_people_switched: int = 0
	var total_cars_removed_f: float = 0.0
	var road_cars_removed: Dictionary = {}
	var group_results: Array[Dictionary] = []

	for idx in range(prelim.size()):
		var item: Dictionary = prelim[idx]
		var cc: float = float(item["car_commuters"])
		var switched_f: float = minf(cc, deterred_list[idx] * cap_scale)
		var switched_int: int = int(round(maxf(0.0, switched_f)))
		var max_int: int = int(floor(cc))
		if switched_int > max_int:
			switched_int = max_int
		var cars_off: float = float(switched_int) / float(item["car_occupancy"])
		total_people_switched += switched_int
		total_cars_removed_f += cars_off

		for rid in (item["route_road_ids"] as Array):
			var rid_s: String = str(rid)
			road_cars_removed[rid_s] = float(road_cars_removed.get(rid_s, 0.0)) + cars_off

		group_results.append({
			"group_id": str(item["group_id"]),
			"origin_walk_m": snappedf(float(item["origin_walk_m"]), 0.1),
			"dest_walk_m": snappedf(float(item["dest_walk_m"]), 0.1),
			"people_switched": switched_int,
			"cars_removed": snappedf(cars_off, 0.1),
		})

	var turned_away: int = maxi(0, int(round(raw_new_riders - float(total_people_switched))))
	var final_riders_total: float = existing_riders + float(total_people_switched)
	var final_crowding_ratio: float = final_riders_total / capacity_riders
	var needs_upgrade: bool = (final_crowding_ratio >= 1.0) or (turned_away > 0)
	var monthly_fare_income: int = int(round(float(total_people_switched) * TRIPS_PER_COMMUTER_DAY * DAYS_PER_MONTH * ticket_price))

	var road_list: Array[Dictionary] = []
	for rid_key in road_cars_removed.keys():
		var rid_s: String = str(rid_key)
		var c_off: float = float(road_cars_removed[rid_s])
		var base_c: float = maxf(0.0, _safe_float(road_baseline_cars.get(rid_s, 0.0), 0.0))
		var relief_pct: float = snappedf(_clampf_val((c_off / base_c) * 100.0, 0.0, 100.0), 0.1) if base_c > 0.0 else 0.0
		road_list.append({
			"road_id": rid_s,
			"cars_removed": int(round(c_off)),
			"relief_pct": relief_pct,
		})
	road_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca: int = int(a["cars_removed"])
		var cb: int = int(b["cars_removed"])
		if ca != cb:
			return ca > cb
		return str(a["road_id"]) < str(b["road_id"])
	)

	return {
		"stop_id": stop_id,
		"stop_name": stop_name,
		"mode": mode,
		"total_people_switched": total_people_switched,
		"turned_away_commuters": turned_away,
		"needs_capacity_upgrade": needs_upgrade,
		"total_cars_removed": int(round(total_cars_removed_f)),
		"estimated_monthly_fare_income": monthly_fare_income,
		"final_riders_total": int(round(final_riders_total)),
		"final_crowding_ratio": snappedf(final_crowding_ratio, 0.001),
		"cars_removed_by_road": road_list,
		"group_results": group_results,
	}
