class_name TradeTraffic
extends RefCounted

# GDScript not run in Godot.
# Syncity Unlimited - Worker I Job 1 (Improved): TradeTraffic
# Plain deterministic logic: no scenes, nodes, or file I/O.

const DAYS_PER_MONTH: float = 30.0
const TILE_SIZE_M: float = 8.0
const TRUCK_CAPACITY_UNITS: float = 25.0
const TRAIN_CAPACITY_UNITS: float = 250.0
const RAIL_AUTO_MIN_DAILY_UNITS: float = 150.0
const JAM_FREE_THRESHOLD: float = 0.70
const JAM_SEVERITY_SLOPE: float = 0.85
const JAM_MAX_LOSS_RATIO: float = 0.85
const MIN_DELIVERY_RATIO: float = 0.0
const MAX_DELIVERY_RATIO: float = 1.0
const MAX_TRIPS_PER_LINK_CAP: int = 1000000
const FALLBACK_TRUCK_PENALTY_RATIO: float = 0.25

const CARGO_LOSS_MULTIPLIERS: Dictionary = {
	"bulk": 0.65,
	"standard": 1.00,
	"perishable": 1.45,
}

const HOURLY_TRUCK_WEIGHTS: Array[float] = [
	0.012, 0.010, 0.010, 0.012, 0.020, 0.038,
	0.062, 0.078, 0.082, 0.076, 0.070, 0.066,
	0.062, 0.064, 0.068, 0.066, 0.056, 0.044,
	0.032, 0.024, 0.018, 0.014, 0.008, 0.008,
]

const HOURLY_TRAIN_WEIGHTS: Array[float] = [
	0.058, 0.060, 0.062, 0.060, 0.056, 0.046,
	0.032, 0.024, 0.024, 0.030, 0.036, 0.038,
	0.038, 0.036, 0.034, 0.032, 0.026, 0.024,
	0.032, 0.042, 0.050, 0.054, 0.054, 0.052,
]

const HOURLY_CONGESTION_MULTIPLIERS: Array[float] = [
	0.55, 0.50, 0.50, 0.55, 0.65, 0.85,
	1.10, 1.30, 1.35, 1.20, 1.00, 0.95,
	1.00, 1.00, 1.05, 1.15, 1.30, 1.35,
	1.20, 1.00, 0.85, 0.72, 0.62, 0.58,
]


static func _clampf_val(val: float, lo: float, hi: float) -> float:
	if val < lo:
		return lo
	if val > hi:
		return hi
	return val


static func _format_whole_money(amount: float) -> String:
	var rounded: int = int(round(maxf(0.0, amount)))
	var s: String = str(rounded)
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return out


static func _plural_trip(count: int) -> String:
	if count == 1:
		return "trip"
	return "trips"


static func _cargo_multiplier(cargo_type: String) -> float:
	var key: String = cargo_type.strip_edges().to_lower()
	if CARGO_LOSS_MULTIPLIERS.has(key):
		return float(CARGO_LOSS_MULTIPLIERS[key])
	return float(CARGO_LOSS_MULTIPLIERS["standard"])


static func _distribute_trips_over_day(trips: int, weights: Array[float]) -> Array[int]:
	var result: Array[int] = []
	result.resize(24)
	for i in range(24):
		result[i] = 0
	if trips <= 0:
		return result

	var w_sum: float = 0.0
	for w in weights:
		if w > 0.0:
			w_sum += w

	var norm_w: Array[float] = []
	norm_w.resize(24)
	for h in range(24):
		if w_sum <= 0.0:
			norm_w[h] = 1.0 / 24.0
		else:
			norm_w[h] = maxf(0.0, weights[h]) / w_sum

	var assigned: int = 0
	var remainders: Array[Dictionary] = []
	for h in range(24):
		var exact: float = float(trips) * norm_w[h]
		var whole: int = int(floor(exact))
		result[h] = whole
		assigned += whole
		remainders.append({"rem": exact - float(whole), "neg_h": -h})

	remainders.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: float = float(a["rem"])
		var rb: float = float(b["rem"])
		if ra == rb:
			return int(a["neg_h"]) > int(b["neg_h"])
		return ra > rb
	)

	var leftover: int = trips - assigned
	for i in range(leftover):
		var h_idx: int = -int(remainders[i]["neg_h"])
		result[h_idx] += 1
	return result


static func _choose_mode(requested_mode: String, daily_units: float, has_rail_border: bool) -> String:
	var m: String = requested_mode.strip_edges().to_lower()
	if m == "train":
		return "train"
	if m == "truck":
		return "truck"
	if daily_units >= RAIL_AUTO_MIN_DAILY_UNITS and has_rail_border:
		return "train"
	return "truck"


static func _action_for_reason(reason: String) -> String:
	if reason == "traffic_jam":
		return "Add lanes, tune signals, or divert heavy freight to rail."
	if reason == "missing_track":
		return "Rebuild the missing rail track or add a rail border connection."
	if reason == "missing_track_fallback_truck":
		return "Emergency truck diversion active; repair the missing rail track to cut the surcharge."
	if reason == "broken_road":
		return "Repair the broken road segment immediately."
	if reason == "disconnected_border":
		return "Reconnect the road or rail link to the city border."
	if reason == "no_building_or_border":
		return "Place an exporting building or connect a matching trade border."
	return "Inspect the freight corridor and border link."


static func format_blocker_sentence(
	road_id: String,
	reason: String,
	trips: int,
	lost_money: float
) -> String:
	var trip_word: String = _plural_trip(trips)
	var money_str: String = _format_whole_money(lost_money)
	var action: String = _action_for_reason(reason)
	if reason == "missing_track_fallback_truck":
		return "Missing rail track on %s diverts %d daily trade %s to trucks, losing %s/mo. Fix: %s" % [road_id, trips, trip_word, money_str, action]
	if reason == "missing_track":
		return "Missing rail track on %s blocks %d daily trade %s, losing %s/mo. Fix: %s" % [road_id, trips, trip_word, money_str, action]
	if reason == "broken_road":
		return "Broken road on %s blocks %d daily trade %s, losing %s/mo. Fix: %s" % [road_id, trips, trip_word, money_str, action]
	if reason == "disconnected_border":
		return "Disconnected border link on %s blocks %d daily trade %s, losing %s/mo. Fix: %s" % [road_id, trips, trip_word, money_str, action]
	if reason == "traffic_jam":
		return "Traffic jam on %s slows %d daily trade %s, losing %s/mo. Fix: %s" % [road_id, trips, trip_word, money_str, action]
	return "Freight issue (%s) on %s affects %d daily trade %s, losing %s/mo. Fix: %s" % [reason, road_id, trips, trip_word, money_str, action]


static func _evaluate_route_hourly(
	route_road_ids: Array[String],
	roads_by_id: Dictionary,
	mode: String,
	cargo_type: String,
	border_connected: bool,
	border_has_track: bool,
	border_road_id: String,
	hourly_trips: Array[int],
	allow_hourly_curve: bool
) -> Dictionary:
	if not border_connected:
		var ds: Dictionary = {}
		if border_road_id != "":
			ds[border_road_id] = 1.0
		return {"delivery_ratio": 0.0, "reason": "disconnected_border", "road_shares": ds}
	if mode == "train" and not border_has_track:
		var ms: Dictionary = {}
		if border_road_id != "":
			ms[border_road_id] = 1.0
		return {"delivery_ratio": 0.0, "reason": "missing_track", "road_shares": ms}

	var active_route: Array[String] = route_road_ids.duplicate()
	if active_route.is_empty():
		if border_road_id != "":
			active_route.append(border_road_id)
		else:
			return {"delivery_ratio": 0.0, "reason": "no_route", "road_shares": {}}

	for rid in active_route:
		var r: Dictionary = roads_by_id.get(rid, {})
		if bool(r.get("is_broken", false)):
			var bs: Dictionary = {rid: 1.0}
			return {"delivery_ratio": 0.0, "reason": "broken_road", "road_shares": bs}
		if mode == "train" and not bool(r.get("has_rail_track", true)):
			var ts: Dictionary = {rid: 1.0}
			return {"delivery_ratio": 0.0, "reason": "missing_track", "road_shares": ts}

	var cargo_mult: float = _cargo_multiplier(cargo_type)
	var total_trips: int = 0
	for h in range(24):
		total_trips += hourly_trips[h]

	var excess_by_road: Dictionary = {}
	var weighted_loss_sum: float = 0.0
	var weight_total: float = 0.0

	for h in range(24):
		var t_h: int = hourly_trips[h]
		if total_trips > 0 and t_h == 0:
			continue
		var w_h: float = float(t_h) if total_trips > 0 else (1.0 / 24.0)
		var mult_h: float = HOURLY_CONGESTION_MULTIPLIERS[h] if (allow_hourly_curve and mode == "truck") else 1.0

		var h_total_excess: float = 0.0
		var h_worst_excess: float = 0.0
		for rid in active_route:
			var r: Dictionary = roads_by_id.get(rid, {})
			var base_cong: float = maxf(0.0, float(r.get("congestion", 0.0)))
			var eff_cong: float = base_cong * mult_h
			if eff_cong > JAM_FREE_THRESHOLD:
				var ex: float = eff_cong - JAM_FREE_THRESHOLD
				var prev_ex: float = float(excess_by_road.get(rid, 0.0))
				excess_by_road[rid] = prev_ex + ex * w_h
				h_total_excess += ex
				if ex > h_worst_excess:
					h_worst_excess = ex

		if h_total_excess > 0.0:
			var eff_ex: float = h_worst_excess + 0.25 * (h_total_excess - h_worst_excess)
			var raw_loss: float = (eff_ex * JAM_SEVERITY_SLOPE) / (1.0 + eff_ex * JAM_SEVERITY_SLOPE)
			var adj_loss: float = _clampf_val(raw_loss * cargo_mult, 0.0, JAM_MAX_LOSS_RATIO)
			weighted_loss_sum += adj_loss * w_h
		weight_total += w_h

	var total_excess_weight: float = 0.0
	for k in excess_by_road.keys():
		total_excess_weight += float(excess_by_road[k])

	if total_excess_weight <= 0.0 or weight_total <= 0.0:
		return {"delivery_ratio": 1.0, "reason": "clear", "road_shares": {}}

	var avg_loss_ratio: float = _clampf_val(weighted_loss_sum / weight_total, 0.0, JAM_MAX_LOSS_RATIO)
	var delivery_ratio: float = _clampf_val(1.0 - avg_loss_ratio, MIN_DELIVERY_RATIO, MAX_DELIVERY_RATIO)
	var road_shares: Dictionary = {}
	for k in excess_by_road.keys():
		road_shares[k] = float(excess_by_road[k]) / total_excess_weight

	return {"delivery_ratio": delivery_ratio, "reason": "traffic_jam", "road_shares": road_shares}


static func simulate_trade_traffic_improved(
	deals: Array,
	buildings: Array,
	borders: Array,
	roads: Array,
	routes: Dictionary,
	allow_truck_fallback: bool = true,
	allow_hourly_curve: bool = true
) -> Dictionary:
	var roads_by_id: Dictionary = {}
	for r_var in roads:
		var r: Dictionary = r_var
		var rid: String = str(r.get("id", ""))
		if rid != "":
			roads_by_id[rid] = r

	var borders_sorted: Array = borders.duplicate()
	borders_sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", ""))
	)
	var borders_by_id: Dictionary = {}
	var truck_borders: Array = []
	var train_borders: Array = []
	for b_var in borders_sorted:
		var b: Dictionary = b_var
		var bid: String = str(b.get("id", ""))
		if bid == "":
			continue
		borders_by_id[bid] = b
		var bmode: String = str(b.get("mode", "truck")).strip_edges().to_lower()
		if bmode == "train":
			train_borders.append(b)
		else:
			truck_borders.append(b)

	var buildings_sorted: Array = buildings.duplicate()
	buildings_sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", ""))
	)
	var buildings_by_id: Dictionary = {}
	var buildings_by_zone: Dictionary = {}
	for bld_var in buildings_sorted:
		var bld: Dictionary = bld_var
		var bld_id: String = str(bld.get("id", ""))
		if bld_id == "":
			continue
		buildings_by_id[bld_id] = bld
		var ztype: String = str(bld.get("zone_type", "industrial")).strip_edges().to_lower()
		if not buildings_by_zone.has(ztype):
			buildings_by_zone[ztype] = []
		(buildings_by_zone[ztype] as Array).append(bld)

	var total_planned: float = 0.0
	var total_earned: float = 0.0
	var total_lost: float = 0.0
	var total_truck_trips: int = 0
	var total_train_trips: int = 0
	var hourly_truck_totals: Array[int] = []
	var hourly_train_totals: Array[int] = []
	hourly_truck_totals.resize(24)
	hourly_train_totals.resize(24)
	for h in range(24):
		hourly_truck_totals[h] = 0
		hourly_train_totals[h] = 0

	var road_loss_money: Dictionary = {}
	var road_affected_trips: Dictionary = {}
	var road_loss_reason_money: Dictionary = {}
	var building_totals: Dictionary = {}
	var deal_results: Array = []

	var deals_sorted: Array = deals.duplicate()
	deals_sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", ""))
	)

	for deal_var in deals_sorted:
		var deal: Dictionary = deal_var
		var deal_id: String = str(deal.get("id", ""))
		var direction: String = str(deal.get("direction", "export")).strip_edges().to_lower()
		var commodity: String = str(deal.get("commodity", "goods")).strip_edges().to_lower()
		var cargo_type: String = str(deal.get("cargo_type", "standard")).strip_edges().to_lower()
		var monthly_units: float = maxf(0.0, float(deal.get("monthly_units", 0.0)))
		var unit_price: float = maxf(0.0, float(deal.get("unit_price", 0.0)))
		var requested_mode: String = str(deal.get("mode", "auto"))

		var planned_money: float = monthly_units * unit_price
		var daily_units: float = monthly_units / DAYS_PER_MONTH
		var mode: String = _choose_mode(requested_mode, daily_units, not train_borders.is_empty())
		total_planned += planned_money

		var pref_border_id: String = str(deal.get("preferred_border_id", ""))
		var border: Dictionary = {}
		if pref_border_id != "" and borders_by_id.has(pref_border_id):
			border = borders_by_id[pref_border_id]
		else:
			var pool: Array = train_borders if mode == "train" else truck_borders
			if not pool.is_empty():
				border = pool[0]

		var candidates: Array = []
		var explicit_ids: Array = deal.get("building_ids", [])
		if not explicit_ids.is_empty():
			var ids_copy: Array = explicit_ids.duplicate()
			ids_copy.sort()
			for eid_var in ids_copy:
				var eid: String = str(eid_var)
				if buildings_by_id.has(eid):
					candidates.append(buildings_by_id[eid])
		else:
			var zreq: String = str(deal.get("zone_type", "industrial")).strip_edges().to_lower()
			if buildings_by_zone.has(zreq):
				candidates = (buildings_by_zone[zreq] as Array).duplicate()

		if monthly_units <= 0.0 or candidates.is_empty() or border.is_empty():
			var lost_empty: float = planned_money if monthly_units > 0.0 else 0.0
			total_lost += lost_empty
			deal_results.append({
				"deal_id": deal_id,
				"direction": direction,
				"commodity": commodity,
				"cargo_type": cargo_type,
				"mode": mode,
				"fallback_used": false,
				"planned_monthly_money": planned_money,
				"earned_monthly_money": 0.0,
				"lost_monthly_money": lost_empty,
				"daily_trips": 0,
				"links": [],
			})
			continue

		var border_id: String = str(border.get("id", ""))
		var border_road_id: String = str(border.get("road_id", ""))
		var border_connected: bool = bool(border.get("connected", true))
		var border_has_track: bool = bool(border.get("has_track", mode != "train"))

		var cap_sum: float = 0.0
		for c_var in candidates:
			var c: Dictionary = c_var
			cap_sum += maxf(1.0, float(c.get("capacity_units_per_day", 100.0)))

		var deal_earned: float = 0.0
		var deal_lost: float = 0.0
		var deal_trips: int = 0
		var deal_fallback: bool = false
		var links: Array = []

		for c_var in candidates:
			var c: Dictionary = c_var
			var bld_id: String = str(c.get("id", ""))
			var bld_cap: float = maxf(1.0, float(c.get("capacity_units_per_day", 100.0)))
			var share: float = bld_cap / cap_sum
			var alloc_daily: float = daily_units * share
			var alloc_planned_money: float = monthly_units * share * unit_price

			var eff_mode: String = mode
			var veh_cap: float = TRAIN_CAPACITY_UNITS if eff_mode == "train" else TRUCK_CAPACITY_UNITS
			var weights: Array[float] = HOURLY_TRAIN_WEIGHTS if eff_mode == "train" else HOURLY_TRUCK_WEIGHTS
			var trips_day: int = int(ceil(alloc_daily / veh_cap)) if alloc_daily > 0.0 else 0
			if trips_day > MAX_TRIPS_PER_LINK_CAP:
				trips_day = MAX_TRIPS_PER_LINK_CAP
			var hourly_trips: Array[int] = _distribute_trips_over_day(trips_day, weights)

			var route_key: String = "%s->%s" % [bld_id, border_id]
			var route_ids: Array[String] = []
			if routes.has(route_key):
				for rid_var in (routes[route_key] as Array):
					route_ids.append(str(rid_var))
			if route_ids.is_empty():
				var start_key: String = "connected_station_id" if eff_mode == "train" else "connected_road_id"
				var start_rid: String = str(c.get(start_key, ""))
				if start_rid != "" and border_road_id != "" and start_rid != border_road_id:
					route_ids.append(start_rid)
					route_ids.append(border_road_id)
				elif start_rid != "":
					route_ids.append(start_rid)
				elif border_road_id != "":
					route_ids.append(border_road_id)

			var ev: Dictionary = _evaluate_route_hourly(
				route_ids,
				roads_by_id,
				eff_mode,
				cargo_type,
				border_connected,
				border_has_track,
				border_road_id,
				hourly_trips,
				allow_hourly_curve
			)

			var fallback_used: bool = false
			if str(ev["reason"]) == "missing_track" and allow_truck_fallback and not truck_borders.is_empty():
				var tb: Dictionary = truck_borders[0]
				if bool(tb.get("connected", true)):
					var tb_id: String = str(tb.get("id", ""))
					var tb_rid: String = str(tb.get("road_id", ""))
					var tb_route: Array[String] = []
					var tb_key: String = "%s->%s" % [bld_id, tb_id]
					if routes.has(tb_key):
						for tr_var in (routes[tb_key] as Array):
							tb_route.append(str(tr_var))
					if tb_route.is_empty():
						var br: String = str(c.get("connected_road_id", ""))
						if br != "" and tb_rid != "" and br != tb_rid:
							tb_route.append(br)
							tb_route.append(tb_rid)
						elif br != "":
							tb_route.append(br)
						elif tb_rid != "":
							tb_route.append(tb_rid)
					var fb_trips: int = int(ceil(alloc_daily / TRUCK_CAPACITY_UNITS)) if alloc_daily > 0.0 else 0
					if fb_trips > MAX_TRIPS_PER_LINK_CAP:
						fb_trips = MAX_TRIPS_PER_LINK_CAP
					var fb_hourly: Array[int] = _distribute_trips_over_day(fb_trips, HOURLY_TRUCK_WEIGHTS)
					var fb_ev: Dictionary = _evaluate_route_hourly(
						tb_route,
						roads_by_id,
						"truck",
						cargo_type,
						true,
						true,
						tb_rid,
						fb_hourly,
						allow_hourly_curve
					)
					if float(fb_ev["delivery_ratio"]) > 0.0:
						fallback_used = true
						deal_fallback = true
						eff_mode = "truck"
						trips_day = fb_trips
						hourly_trips = fb_hourly
						var orig_shares: Dictionary = ev["road_shares"]
						var pen_ratio: float = _clampf_val(
							float(fb_ev["delivery_ratio"]) * (1.0 - FALLBACK_TRUCK_PENALTY_RATIO),
							MIN_DELIVERY_RATIO,
							MAX_DELIVERY_RATIO
						)
						ev = {
							"delivery_ratio": pen_ratio,
							"reason": "missing_track_fallback_truck",
							"road_shares": orig_shares if not orig_shares.is_empty() else fb_ev["road_shares"],
						}

			var ratio: float = float(ev["delivery_ratio"])
			var earned_money: float = alloc_planned_money * ratio
			var lost_money: float = alloc_planned_money - earned_money
			deal_earned += earned_money
			deal_lost += lost_money
			deal_trips += trips_day

			if eff_mode == "train":
				total_train_trips += trips_day
				for h in range(24):
					hourly_train_totals[h] += hourly_trips[h]
			else:
				total_truck_trips += trips_day
				for h in range(24):
					hourly_truck_totals[h] += hourly_trips[h]

			if not building_totals.has(bld_id):
				building_totals[bld_id] = {"planned": 0.0, "earned": 0.0, "lost": 0.0}
			var bt: Dictionary = building_totals[bld_id]
			bt["planned"] = float(bt["planned"]) + alloc_planned_money
			bt["earned"] = float(bt["earned"]) + earned_money
			bt["lost"] = float(bt["lost"]) + lost_money

			if lost_money > 0.0:
				var rr: String = str(ev["reason"])
				var sh_map: Dictionary = ev["road_shares"]
				for rid_key in sh_map.keys():
					var rid_s: String = str(rid_key)
					var r_loss: float = lost_money * float(sh_map[rid_key])
					road_loss_money[rid_s] = float(road_loss_money.get(rid_s, 0.0)) + r_loss
					road_affected_trips[rid_s] = int(road_affected_trips.get(rid_s, 0)) + trips_day
					if not road_loss_reason_money.has(rid_s):
						road_loss_reason_money[rid_s] = {}
					var rm: Dictionary = road_loss_reason_money[rid_s]
					rm[rr] = float(rm.get(rr, 0.0)) + r_loss

			links.append({
				"building_id": bld_id,
				"border_id": border_id,
				"mode": eff_mode,
				"fallback_used": fallback_used,
				"daily_trips": trips_day,
				"delivery_ratio": ratio,
				"reason": str(ev["reason"]),
				"planned_monthly_money": alloc_planned_money,
				"earned_monthly_money": earned_money,
				"lost_monthly_money": lost_money,
			})

		total_earned += deal_earned
		total_lost += deal_lost
		deal_results.append({
			"deal_id": deal_id,
			"direction": direction,
			"commodity": commodity,
			"cargo_type": cargo_type,
			"mode": mode,
			"fallback_used": deal_fallback,
			"planned_monthly_money": planned_money,
			"earned_monthly_money": deal_earned,
			"lost_monthly_money": deal_lost,
			"daily_trips": deal_trips,
			"links": links,
		})

	var blockers: Array = []
	for rid_key in road_loss_money.keys():
		var rid_s: String = str(rid_key)
		var lm: float = float(road_loss_money[rid_s])
		if lm <= 0.0:
			continue
		var rm: Dictionary = road_loss_reason_money.get(rid_s, {})
		var top_reason: String = "traffic_jam"
		var top_val: float = -1.0
		var rkeys: Array = rm.keys()
		rkeys.sort()
		for rk in rkeys:
			var rv: float = float(rm[rk])
			if rv > top_val:
				top_val = rv
				top_reason = str(rk)
		var aff: int = int(road_affected_trips.get(rid_s, 0))
		blockers.append({
			"road_id": rid_s,
			"reason": top_reason,
			"affected_daily_trips": aff,
			"lost_monthly_money": lm,
			"sentence": format_blocker_sentence(rid_s, top_reason, aff, lm),
			"suggested_action": _action_for_reason(top_reason),
		})
	blockers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var la: float = float(a["lost_monthly_money"])
		var lb: float = float(b["lost_monthly_money"])
		if la == lb:
			return str(a["road_id"]) < str(b["road_id"])
		return la > lb
	)

	var building_breakdown: Array = []
	var bkeys: Array = building_totals.keys()
	bkeys.sort()
	for bk in bkeys:
		var bv: Dictionary = building_totals[bk]
		building_breakdown.append({
			"building_id": str(bk),
			"planned_monthly_money": float(bv["planned"]),
			"earned_monthly_money": float(bv["earned"]),
			"lost_monthly_money": float(bv["lost"]),
		})

	return {
		"planned_monthly_money": total_planned,
		"earned_monthly_money": total_earned,
		"lost_monthly_money": total_lost,
		"daily_truck_trips": total_truck_trips,
		"daily_train_trips": total_train_trips,
		"hourly_truck_trips": hourly_truck_totals,
		"hourly_train_trips": hourly_train_totals,
		"deal_results": deal_results,
		"blockers": blockers,
		"building_breakdown": building_breakdown,
	}
