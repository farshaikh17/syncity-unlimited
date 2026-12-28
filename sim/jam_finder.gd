class_name JamFinder
extends RefCounted

# GDScript not run in Godot.
# Syncity Unlimited - Worker I Job 2 (Improved): JamFinder
# Plain deterministic logic: no scenes, nodes, or file I/O.

const TILE_SIZE_M: float = 8.0
const CARS_PER_LANE_TILE: float = 4.0
const JAM_THRESHOLD: float = 0.85
const TOP_N_WORST: int = 5
const SEVERITY_VOLUME_SCALE: float = 200.0
const BAD_LIGHT_THRESHOLD: float = 0.35
const TRANSIT_COMMUTER_MIN: float = 0.45
const TRANSIT_MIN_CARS: float = 60.0
const RAIL_MIN_CARS: float = 250.0
const MIN_USEFUL_DROP_PCT: float = 10.0

const COST_RETIME_LIGHTS: int = 150
const COST_ADD_BUS_STOP: int = 400
const COST_ADD_TRAIN_STATION: int = 2400
const COST_ADD_LANE_PER_TILE: int = 120
const COST_PARALLEL_BRIDGE_PER_TILE: int = 450

const LIGHT_RETIME_MAX_GAIN: float = 0.35
const BUS_MODE_SHIFT_RATE: float = 0.30
const RAIL_MODE_SHIFT_RATE: float = 0.50
const PARALLEL_BRIDGE_LOAD_SPLIT: float = 0.48
const MAX_LOAD_RATIO_CAP: float = 1000.0


static func _safe_float(val: Variant, default_val: float = 0.0) -> float:
	if val is bool:
		return default_val
	if val is int or val is float:
		var f: float = float(val)
		if is_finite(f):
			return f
	return default_val


static func _safe_int(val: Variant, default_val: int = 0) -> int:
	if val is bool:
		return default_val
	if val is int:
		return int(val)
	if val is float:
		var f: float = float(val)
		if is_finite(f):
			return int(f)
	return default_val


static func _clampf_val(val: float, lo: float, hi: float) -> float:
	if val < lo:
		return lo
	if val > hi:
		return hi
	return val


static func _diagnose_causes(
	load_ratio: float,
	cars: float,
	lanes: int,
	max_lanes: int,
	is_bridge: bool,
	parallel_bridges: int,
	has_traffic_lights: bool,
	signal_delay_ratio: float,
	transit_stops_nearby: int,
	commuter_share: float
) -> Dictionary:
	var scores: Dictionary = {
		"one_bridge": 0.0,
		"bad_lights": 0.0,
		"no_public_transport": 0.0,
		"too_few_lanes": 0.0,
	}
	var capped_excess: float = _clampf_val(load_ratio - JAM_THRESHOLD, 0.0, 2.5)
	if is_bridge and parallel_bridges <= 1:
		scores["one_bridge"] = 1.55 + capped_excess * 0.35
	if has_traffic_lights and signal_delay_ratio >= BAD_LIGHT_THRESHOLD:
		scores["bad_lights"] = 1.05 + signal_delay_ratio * 1.25
	if transit_stops_nearby <= 0 and commuter_share >= TRANSIT_COMMUTER_MIN and cars >= TRANSIT_MIN_CARS:
		scores["no_public_transport"] = 1.00 + commuter_share * 0.95
	if lanes < max_lanes:
		var narrow_bonus: float = 0.45 if lanes <= 2 else 0.18
		scores["too_few_lanes"] = 0.75 + narrow_bonus + capped_excess * 0.25

	var order: Array[String] = ["one_bridge", "bad_lights", "no_public_transport", "too_few_lanes"]
	var ranked: Array[Dictionary] = []
	for idx in range(order.size()):
		var code: String = order[idx]
		var sc: float = float(scores[code])
		if sc > 0.0:
			ranked.append({"score": sc, "idx": idx, "code": code})

	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: float = float(a["score"])
		var sb: float = float(b["score"])
		if sa == sb:
			return int(a["idx"]) < int(b["idx"])
		return sa > sb
	)

	var best_code: String = str(ranked[0]["code"]) if not ranked.is_empty() else "too_few_lanes"
	var secondary_code: String = str(ranked[1]["code"]) if ranked.size() >= 2 else ""

	var labels: Dictionary = {
		"one_bridge": "one bridge",
		"bad_lights": "bad lights",
		"no_public_transport": "no public transport",
		"too_few_lanes": "too few lanes",
	}
	return {
		"cause_code": best_code,
		"cause_label": str(labels[best_code]),
		"secondary_cause": secondary_code,
	}


static func _make_candidate(
	action: String,
	cost: int,
	new_ratio: float,
	drop_pct: float,
	summary: String
) -> Dictionary:
	var safe_cost: int = maxi(1, cost)
	var clears_jam: bool = new_ratio <= JAM_THRESHOLD
	var value_score: float = (drop_pct / float(safe_cost)) * 1000.0
	return {
		"action": action,
		"cost": cost,
		"expected_new_load_ratio": new_ratio,
		"expected_drop_pct": drop_pct,
		"clears_jam": clears_jam,
		"value_score_per_1k": snappedf(value_score, 0.01),
		"summary": summary,
	}


static func _build_repair_candidates(
	load_ratio: float,
	cars: float,
	lanes: int,
	max_lanes: int,
	length_tiles: float,
	is_bridge: bool,
	parallel_bridges: int,
	has_traffic_lights: bool,
	signal_delay_ratio: float,
	transit_stops_nearby: int,
	commuter_share: float
) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []

	if has_traffic_lights and signal_delay_ratio >= BAD_LIGHT_THRESHOLD:
		var gain: float = _clampf_val(signal_delay_ratio * 0.55, 0.12, LIGHT_RETIME_MAX_GAIN)
		var new_ratio: float = load_ratio / (1.0 + gain)
		var drop_pct: float = (1.0 - new_ratio / load_ratio) * 100.0 if load_ratio > 0.0 else 0.0
		candidates.append(_make_candidate(
			"retime_lights",
			COST_RETIME_LIGHTS,
			new_ratio,
			drop_pct,
			"Retime traffic lights for %d to cut congestion by %d%%." % [COST_RETIME_LIGHTS, int(round(drop_pct))]
		))

	if transit_stops_nearby <= 0 and commuter_share >= 0.35 and cars >= TRANSIT_MIN_CARS * 0.5:
		var car_shift: float = _clampf_val(commuter_share * BUS_MODE_SHIFT_RATE, 0.10, 0.28)
		var new_ratio: float = load_ratio * (1.0 - car_shift)
		var drop_pct: float = car_shift * 100.0
		candidates.append(_make_candidate(
			"add_bus_stop",
			COST_ADD_BUS_STOP,
			new_ratio,
			drop_pct,
			"Place a bus stop nearby for %d to take about %d cars off the road (%d%% less load)." % [COST_ADD_BUS_STOP, int(round(cars * car_shift)), int(round(drop_pct))]
		))

	if transit_stops_nearby <= 1 and commuter_share >= 0.45 and cars >= RAIL_MIN_CARS:
		var rail_shift: float = _clampf_val(commuter_share * RAIL_MODE_SHIFT_RATE, 0.18, 0.42)
		var new_ratio: float = load_ratio * (1.0 - rail_shift)
		var drop_pct: float = rail_shift * 100.0
		candidates.append(_make_candidate(
			"add_train_station",
			COST_ADD_TRAIN_STATION,
			new_ratio,
			drop_pct,
			"Place a train station nearby for %d to take about %d cars off the road (%d%% less load)." % [COST_ADD_TRAIN_STATION, int(round(cars * rail_shift)), int(round(drop_pct))]
		))

	if lanes < max_lanes and not (is_bridge and parallel_bridges <= 1):
		var add_lanes: int = 2 if (lanes + 2 <= max_lanes) else 1
		var new_lanes: int = lanes + add_lanes
		var lane_mult: float = 1.0 if add_lanes == 1 else 1.6
		var cost_lane: int = int(round(maxf(1.0, length_tiles) * float(COST_ADD_LANE_PER_TILE) * lane_mult))
		var new_ratio: float = load_ratio * (float(lanes) / float(new_lanes))
		var drop_pct: float = (1.0 - new_ratio / load_ratio) * 100.0 if load_ratio > 0.0 else 0.0
		candidates.append(_make_candidate(
			"widen_road",
			cost_lane,
			new_ratio,
			drop_pct,
			"Widen from %d to %d lanes for %d to cut congestion by %d%%." % [lanes, new_lanes, cost_lane, int(round(drop_pct))]
		))

	if is_bridge and parallel_bridges <= 1:
		var cost_bridge: int = int(round(maxf(1.0, length_tiles) * float(COST_PARALLEL_BRIDGE_PER_TILE)))
		var new_ratio: float = load_ratio * (1.0 - PARALLEL_BRIDGE_LOAD_SPLIT)
		var drop_pct: float = PARALLEL_BRIDGE_LOAD_SPLIT * 100.0
		candidates.append(_make_candidate(
			"add_parallel_bridge",
			cost_bridge,
			new_ratio,
			drop_pct,
			"Build a second parallel bridge for %d to cut crossing load by %d%%." % [cost_bridge, int(round(drop_pct))]
		))

	if candidates.is_empty():
		var fallback_drop: float = 12.0
		var new_ratio: float = load_ratio * (1.0 - fallback_drop / 100.0)
		candidates.append(_make_candidate(
			"add_bus_stop",
			COST_ADD_BUS_STOP,
			new_ratio,
			fallback_drop,
			"Add an extra bus stop for %d to trim peak load by %d%%." % [COST_ADD_BUS_STOP, int(round(fallback_drop))]
		))

	return candidates


static func _select_repairs(candidates: Array[Dictionary]) -> Dictionary:
	var useful: Array[Dictionary] = []
	for c in candidates:
		if float(c["expected_drop_pct"]) >= MIN_USEFUL_DROP_PCT:
			useful.append(c)
	var pool: Array[Dictionary] = useful if not useful.is_empty() else candidates.duplicate()
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca: int = int(a["cost"])
		var cb: int = int(b["cost"])
		if ca != cb:
			return ca < cb
		var da: float = float(a["expected_drop_pct"])
		var db: float = float(b["expected_drop_pct"])
		if da != db:
			return da > db
		return str(a["action"]) < str(b["action"])
	)
	var cheapest: Dictionary = pool[0]

	var clearing: Array[Dictionary] = []
	for c in candidates:
		if bool(c["clears_jam"]):
			clearing.append(c)
	var strongest: Dictionary = cheapest
	if not clearing.is_empty():
		clearing.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ca: int = int(a["cost"])
			var cb: int = int(b["cost"])
			if ca != cb:
				return ca < cb
			return float(a["expected_drop_pct"]) > float(b["expected_drop_pct"])
		)
		strongest = clearing[0]
	else:
		var by_drop: Array[Dictionary] = candidates.duplicate()
		by_drop.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var da: float = float(a["expected_drop_pct"])
			var db: float = float(b["expected_drop_pct"])
			if da != db:
				return da > db
			return int(a["cost"]) < int(b["cost"])
		)
		strongest = by_drop[0]

	return {"cheapest": cheapest, "strongest": strongest}


static func find_worst_jams_improved(roads: Array) -> Dictionary:
	var jammed: Array[Dictionary] = []
	var total_roads_checked: int = 0
	var total_excess_cars: float = 0.0

	for r_var in roads:
		var r: Dictionary = r_var
		var rid: String = str(r.get("id", ""))
		if rid == "":
			continue
		total_roads_checked += 1
		var name: String = str(r.get("name", rid))
		var cars: float = maxf(0.0, _safe_float(r.get("cars", 0.0), 0.0))
		var lanes: int = maxi(1, _safe_int(r.get("lanes", 2), 2))
		var max_lanes: int = maxi(lanes, _safe_int(r.get("max_lanes", 6), 6))
		var length_tiles: float = maxf(1.0, _safe_float(r.get("length_tiles", 4.0), 4.0))
		var explicit_cap: float = _safe_float(r.get("capacity_cars", 0.0), 0.0)
		var space: float = explicit_cap if explicit_cap > 0.0 else float(lanes) * length_tiles * CARS_PER_LANE_TILE
		if space <= 0.0:
			space = CARS_PER_LANE_TILE

		var load_ratio: float = minf(MAX_LOAD_RATIO_CAP, cars / space)
		if load_ratio <= JAM_THRESHOLD:
			continue

		var excess_cars: float = maxf(0.0, cars - space * JAM_THRESHOLD)
		total_excess_cars += excess_cars

		var is_bridge: bool = bool(r.get("is_bridge", false))
		var parallel_bridges: int = maxi(0, _safe_int(r.get("parallel_bridges", 0), 0))
		var has_traffic_lights: bool = bool(r.get("has_traffic_lights", false))
		var signal_delay_ratio: float = _clampf_val(_safe_float(r.get("signal_delay_ratio", 0.0), 0.0), 0.0, 1.0)
		var transit_stops_nearby: int = maxi(0, _safe_int(r.get("transit_stops_nearby", 0), 0))
		var commuter_share: float = _clampf_val(_safe_float(r.get("commuter_share", 0.65), 0.65), 0.0, 1.0)

		var excess: float = load_ratio - JAM_THRESHOLD
		var severity: float = excess * (1.0 + minf(cars, 100000.0) / SEVERITY_VOLUME_SCALE)

		var diag: Dictionary = _diagnose_causes(
			load_ratio, cars, lanes, max_lanes, is_bridge, parallel_bridges,
			has_traffic_lights, signal_delay_ratio, transit_stops_nearby, commuter_share
		)
		var cands: Array[Dictionary] = _build_repair_candidates(
			load_ratio, cars, lanes, max_lanes, length_tiles, is_bridge, parallel_bridges,
			has_traffic_lights, signal_delay_ratio, transit_stops_nearby, commuter_share
		)
		var picked: Dictionary = _select_repairs(cands)
		var cheapest: Dictionary = picked["cheapest"]
		var strongest: Dictionary = picked["strongest"]

		jammed.append({
			"road_id": rid,
			"road_name": name,
			"cars": int(round(cars)),
			"capacity_cars": space,
			"excess_cars": int(round(excess_cars)),
			"load_ratio": load_ratio,
			"severity_score": severity,
			"cause_code": str(diag["cause_code"]),
			"cause_label": str(diag["cause_label"]),
			"secondary_cause": str(diag["secondary_cause"]),
			"cheapest_repair_action": str(cheapest["action"]),
			"cheapest_repair_cost": int(cheapest["cost"]),
			"expected_new_load_ratio": float(cheapest["expected_new_load_ratio"]),
			"expected_drop_pct": float(cheapest["expected_drop_pct"]),
			"clears_jam": bool(cheapest["clears_jam"]),
			"value_score_per_1k": float(cheapest["value_score_per_1k"]),
			"repair_summary": str(cheapest["summary"]),
			"full_relief_action": str(strongest["action"]),
			"full_relief_cost": int(strongest["cost"]),
			"full_relief_new_load_ratio": float(strongest["expected_new_load_ratio"]),
			"full_relief_clears_jam": bool(strongest["clears_jam"]),
		})

	jammed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: float = float(a["severity_score"])
		var sb: float = float(b["severity_score"])
		if sa != sb:
			return sa > sb
		var la: float = float(a["load_ratio"])
		var lb: float = float(b["load_ratio"])
		if la != lb:
			return la > lb
		return str(a["road_id"]) < str(b["road_id"])
	)

	var top_5: Array[Dictionary] = []
	var limit: int = mini(TOP_N_WORST, jammed.size())
	for i in range(limit):
		top_5.append(jammed[i])

	return {
		"total_roads_checked": total_roads_checked,
		"total_jammed_roads": jammed.size(),
		"total_excess_cars": int(round(total_excess_cars)),
		"top_jams": top_5,
	}
