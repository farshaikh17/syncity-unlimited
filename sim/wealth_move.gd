# Syncity Unlimited — Worker I, Job 7 (Improved): WealthMove
# GDScript not run in Godot.
# Pure deterministic logic (extends RefCounted, no scenes, nodes, or files).
# Tabs for indentation, static types on every variable, argument, and return value.

class_name WealthMove
extends RefCounted

# --- Designer-tunable constants ---
const MAX_MONTHLY_SHIFT_FRAC: float = 0.04
const DECLINE_DAMPING: float = 0.50
const RECOVERY_SPEED_MULT: float = 1.15
const PULL_GAP_THRESHOLD: float = 5.0
const PULL_GAP_RAMP_SPAN: float = 10.0
const PULL_GAP_RATE: float = 0.00055
const SCORE_TEMPERATURE: float = 14.0
const TREND_DEADBAND: float = 0.0020

const HIGH_BASE_SCORE: float = 42.0
const HIGH_LAND_VALUE_W: float = 0.24
const HIGH_SCHOOLS_W: float = 0.26
const HIGH_VIEWS_W: float = 0.28
const HIGH_CRIME_W: float = -0.42
const HIGH_POLLUTION_W: float = -0.38
const HIGH_LAND_VALUE_FLOOR: float = 45.0

const MID_BASE_SCORE: float = 52.0
const MID_SCHOOLS_W: float = 0.28
const MID_VIEWS_W: float = 0.14
const MID_CRIME_W: float = -0.30
const MID_POLLUTION_W: float = -0.28
const MID_IDEAL_LAND_VALUE: float = 55.0

const LOW_BASE_SCORE: float = 62.0
const LOW_AFFORDABILITY_W: float = 0.42
const LOW_CRIME_W: float = -0.16
const LOW_POLLUTION_W: float = -0.14
const LOW_GENTRIFY_LV_START: float = 60.0
const LOW_GENTRIFY_PENALTY: float = 0.55

const MAX_POP_PER_TIER: int = 20000000


static func _safe_float(value: Variant, default_val: float) -> float:
	if value is bool:
		return 1.0 if bool(value) else 0.0
	if value is int or value is float:
		var f: float = float(value)
		if is_nan(f) or is_inf(f):
			return default_val
		return f
	return default_val


static func _safe_int(value: Variant, default_val: int) -> int:
	return int(round(_safe_float(value, float(default_val))))


static func _round1(v: float) -> float:
	return round(v * 10.0) / 10.0


static func _round2(v: float) -> float:
	return round(v * 100.0) / 100.0


static func _round4(v: float) -> float:
	return round(v * 10000.0) / 10000.0


static func score_district(d: Dictionary) -> Dictionary:
	var lv: float = clampf(_safe_float(d.get("land_value", 50.0), 50.0), 0.0, 100.0)
	var cr: float = clampf(_safe_float(d.get("crime", 20.0), 20.0), 0.0, 100.0)
	var po: float = clampf(_safe_float(d.get("pollution", 20.0), 20.0), 0.0, 100.0)
	var sc: float = clampf(_safe_float(d.get("schools", 50.0), 50.0), 0.0, 100.0)
	var vw: float = clampf(_safe_float(d.get("views", 50.0), 50.0), 0.0, 100.0)

	var high_lv_pen: float = maxf(0.0, HIGH_LAND_VALUE_FLOOR - lv) * 0.55
	var s_high: float = HIGH_BASE_SCORE + lv * HIGH_LAND_VALUE_W + sc * HIGH_SCHOOLS_W + vw * HIGH_VIEWS_W + cr * HIGH_CRIME_W + po * HIGH_POLLUTION_W - high_lv_pen

	var mid_lv_pen: float = absf(lv - MID_IDEAL_LAND_VALUE) * 0.22
	var s_mid: float = MID_BASE_SCORE + sc * MID_SCHOOLS_W + vw * MID_VIEWS_W + cr * MID_CRIME_W + po * MID_POLLUTION_W - mid_lv_pen

	var gentrify_pen: float = maxf(0.0, lv - LOW_GENTRIFY_LV_START) * LOW_GENTRIFY_PENALTY
	var s_low: float = LOW_BASE_SCORE + (100.0 - lv) * LOW_AFFORDABILITY_W + cr * LOW_CRIME_W + po * LOW_POLLUTION_W - gentrify_pen

	return {
		"low": _round2(clampf(s_low, 0.0, 100.0)),
		"mid": _round2(clampf(s_mid, 0.0, 100.0)),
		"high": _round2(clampf(s_high, 0.0, 100.0)),
	}


static func _wealth_index(lo: int, mi: int, hi: int) -> float:
	var tot: int = lo + mi + hi
	if tot <= 0:
		return 0.0
	return _round4((0.5 * float(mi) + float(hi)) / float(tot))


static func _diagnose_factors(d: Dictionary) -> Dictionary:
	var lv: float = clampf(_safe_float(d.get("land_value", 50.0), 50.0), 0.0, 100.0)
	var cr: float = clampf(_safe_float(d.get("crime", 20.0), 20.0), 0.0, 100.0)
	var po: float = clampf(_safe_float(d.get("pollution", 20.0), 20.0), 0.0, 100.0)
	var sc: float = clampf(_safe_float(d.get("schools", 50.0), 50.0), 0.0, 100.0)
	var vw: float = clampf(_safe_float(d.get("views", 50.0), 50.0), 0.0, 100.0)

	var push_name: String = "none"
	var push_val: float = 34.999
	var push_candidates: Array[Dictionary] = [
		{"name": "gentrification_cost", "val": maxf(0.0, lv - LOW_GENTRIFY_LV_START) * 1.4},
		{"name": "high_crime", "val": cr},
		{"name": "high_pollution", "val": po},
		{"name": "weak_schools", "val": 100.0 - sc},
	]
	for p: Dictionary in push_candidates:
		var pv: float = float(p["val"])
		var pn: String = str(p["name"])
		if pv > push_val or (pv == push_val and pn < push_name):
			push_val = pv
			push_name = pn

	var pull_name: String = "balanced"
	var pull_val: float = 54.999
	var pull_candidates: Array[Dictionary] = [
		{"name": "affordable_housing", "val": 100.0 - lv},
		{"name": "high_land_value", "val": lv},
		{"name": "scenic_views", "val": vw},
		{"name": "strong_schools", "val": sc},
	]
	for q: Dictionary in pull_candidates:
		var qv: float = float(q["val"])
		var qn: String = str(q["name"])
		if qv > pull_val or (qv == pull_val and qn < pull_name):
			pull_val = qv
			pull_name = qn

	return {"push": push_name, "pull": pull_name}


static func _sort_remainders(a: Dictionary, b: Dictionary) -> bool:
	var ra: float = float(a["rem"])
	var rb: float = float(b["rem"])
	if ra != rb:
		return ra > rb
	return int(a["idx"]) < int(b["idx"])


static func step_wealth_move_month(districts: Array[Dictionary]) -> Dictionary:
	var n: int = districts.size()
	if n == 0:
		return {
			"districts": [],
			"total_low": 0,
			"total_mid": 0,
			"total_high": 0,
			"total_population": 0,
			"total_moved": 0,
		}

	var clean: Array[Dictionary] = []
	var scores: Array[Dictionary] = []
	var caps: PackedInt64Array = PackedInt64Array()
	var cur_pop: Array[Dictionary] = []
	var next_pop: Array[Dictionary] = []
	var prev_wi: PackedFloat64Array = PackedFloat64Array()

	for idx: int in range(n):
		var d: Dictionary = districts[idx]
		var did: String = str(d.get("district_id", "district_%d" % idx))
		var lo: int = clampi(_safe_int(d.get("low", 0), 0), 0, MAX_POP_PER_TIER)
		var mi: int = clampi(_safe_int(d.get("mid", 0), 0), 0, MAX_POP_PER_TIER)
		var hi: int = clampi(_safe_int(d.get("high", 0), 0), 0, MAX_POP_PER_TIER)
		var tot: int = lo + mi + hi
		var default_cap: int = maxi(tot, 10000)
		var cap: int = clampi(_safe_int(d.get("housing_capacity", default_cap), default_cap), 0, MAX_POP_PER_TIER * 3)
		var c: Dictionary = {
			"district_id": did,
			"land_value": clampf(_safe_float(d.get("land_value", 50.0), 50.0), 0.0, 100.0),
			"crime": clampf(_safe_float(d.get("crime", 20.0), 20.0), 0.0, 100.0),
			"pollution": clampf(_safe_float(d.get("pollution", 20.0), 20.0), 0.0, 100.0),
			"schools": clampf(_safe_float(d.get("schools", 50.0), 50.0), 0.0, 100.0),
			"views": clampf(_safe_float(d.get("views", 50.0), 50.0), 0.0, 100.0),
			"housing_capacity": cap,
		}
		clean.append(c)
		scores.append(score_district(c))
		caps.append(cap)
		cur_pop.append({"low": lo, "mid": mi, "high": hi})
		next_pop.append({"low": lo, "mid": mi, "high": hi})
		prev_wi.append(_wealth_index(lo, mi, hi))

	var total_moved: int = 0
	if n > 1:
		var tiers: PackedStringArray = PackedStringArray(["high", "mid", "low"])
		for tier: String in tiers:
			var max_score: float = -1.0
			for i: int in range(n):
				var sv: float = float(scores[i][tier])
				if sv > max_score:
					max_score = sv

			var damping: float = DECLINE_DAMPING if (tier == "high" or tier == "mid") else 1.0
			var outflows: PackedInt64Array = PackedInt64Array()
			outflows.resize(n)
			var pool: int = 0

			for i: int in range(n):
				var pop_i: int = int(cur_pop[i][tier])
				if pop_i <= 0:
					continue
				var gap: float = max_score - float(scores[i][tier])
				if gap <= PULL_GAP_THRESHOLD:
					continue
				var excess: float = gap - PULL_GAP_THRESHOLD
				var ramp: float = minf(1.0, excess / PULL_GAP_RAMP_SPAN)
				var raw_frac: float = excess * PULL_GAP_RATE * (0.5 + 0.5 * ramp) * damping
				var frac: float = clampf(raw_frac, 0.0, MAX_MONTHLY_SHIFT_FRAC)
				var out_i: int = mini(pop_i, int(floor(float(pop_i) * frac)))
				if out_i > 0:
					outflows[i] = out_i
					next_pop[i][tier] = int(next_pop[i][tier]) - out_i
					pool += out_i

			if pool <= 0:
				continue

			var weights: PackedFloat64Array = PackedFloat64Array()
			var headrooms: PackedInt64Array = PackedInt64Array()
			weights.resize(n)
			headrooms.resize(n)
			for j: int in range(n):
				var tot_j: int = int(next_pop[j]["low"]) + int(next_pop[j]["mid"]) + int(next_pop[j]["high"])
				var hr: int = maxi(0, int(caps[j]) - tot_j)
				headrooms[j] = hr
				if hr <= 0:
					weights[j] = 0.0
				else:
					var bonus: float = RECOVERY_SPEED_MULT if float(scores[j][tier]) >= (max_score - 8.0) else 1.0
					weights[j] = exp((float(scores[j][tier]) - max_score) / SCORE_TEMPERATURE) * bonus

			var remaining: int = pool
			for _pass: int in range(3):
				if remaining <= 0:
					break
				var w_sum: float = 0.0
				for j: int in range(n):
					if int(headrooms[j]) > 0:
						w_sum += float(weights[j])
				if w_sum <= 0.0:
					break
				var allocated_round: int = 0
				var remainders: Array[Dictionary] = []
				for j: int in range(n):
					if int(headrooms[j]) <= 0 or float(weights[j]) <= 0.0:
						continue
					var exact: float = float(remaining) * (float(weights[j]) / w_sum)
					var take: int = mini(int(headrooms[j]), int(floor(exact)))
					if take > 0:
						next_pop[j][tier] = int(next_pop[j][tier]) + take
						headrooms[j] = int(headrooms[j]) - take
						allocated_round += take
					remainders.append({"rem": exact - floor(exact), "idx": j})
				remaining -= allocated_round
				if remaining > 0:
					remainders.sort_custom(_sort_remainders)
					for item: Dictionary in remainders:
						if remaining <= 0:
							break
						var rj: int = int(item["idx"])
						if int(headrooms[rj]) > 0:
							next_pop[rj][tier] = int(next_pop[rj][tier]) + 1
							headrooms[rj] = int(headrooms[rj]) - 1
							remaining -= 1
							allocated_round += 1
				if allocated_round == 0:
					break

			if remaining > 0:
				for i: int in range(n):
					if remaining <= 0:
						break
					if int(outflows[i]) > 0:
						var ret: int = mini(int(outflows[i]), remaining)
						next_pop[i][tier] = int(next_pop[i][tier]) + ret
						outflows[i] = int(outflows[i]) - ret
						remaining -= ret

			total_moved += (pool - remaining)

	var out_districts: Array[Dictionary] = []
	var tot_low: int = 0
	var tot_mid: int = 0
	var tot_high: int = 0

	for i: int in range(n):
		var lo: int = int(next_pop[i]["low"])
		var mi: int = int(next_pop[i]["mid"])
		var hi: int = int(next_pop[i]["high"])
		var tot: int = lo + mi + hi
		tot_low += lo
		tot_mid += mi
		tot_high += hi

		var wi: float = _wealth_index(lo, mi, hi)
		var wi_delta: float = wi - float(prev_wi[i])
		var trend: String = "stable"
		if wi_delta > TREND_DEADBAND:
			trend = "rising"
		elif wi_delta < -TREND_DEADBAND:
			trend = "declining"

		var cur_lo: int = int(cur_pop[i]["low"])
		var displaced_low: int = maxi(0, cur_lo - lo)
		var gentrifying: bool = float(clean[i]["land_value"]) > LOW_GENTRIFY_LV_START and cur_lo > 0 and (float(displaced_low) / float(cur_lo)) >= 0.01
		if gentrifying:
			trend = "gentrifying"

		var diag: Dictionary = _diagnose_factors(clean[i])
		var occ_pct: float = _round1((float(tot) / float(caps[i])) * 100.0) if int(caps[i]) > 0 else 100.0

		var out_item: Dictionary = clean[i].duplicate()
		out_item["low"] = lo
		out_item["mid"] = mi
		out_item["high"] = hi
		out_item["total_pop"] = tot
		out_item["wealth_index"] = wi
		out_item["scores"] = scores[i]
		out_item["trend_status"] = trend
		out_item["gentrifying"] = gentrifying
		out_item["displaced_low_monthly"] = displaced_low
		out_item["occupancy_pct"] = occ_pct
		out_item["main_push_factor"] = str(diag["push"])
		out_item["main_pull_factor"] = str(diag["pull"])
		out_districts.append(out_item)

	return {
		"districts": out_districts,
		"total_low": tot_low,
		"total_mid": tot_mid,
		"total_high": tot_high,
		"total_population": tot_low + tot_mid + tot_high,
		"total_moved": total_moved,
	}
