# Syncity Unlimited — Worker I, Job 6 (Improved): DistrictDemand
# GDScript not run in Godot.
# Pure deterministic logic (extends RefCounted, no scenes, nodes, or files).
# Tabs for indentation, static types on every variable, argument, and return value.

class_name DistrictDemand
extends RefCounted

# --- Designer-tunable constants ---
const NEUTRAL_TAX_PCT: float = 9.0
const TAX_SENSITIVITY: float = 7.5
const DEMAND_MIN: float = -100.0
const DEMAND_MAX: float = 100.0
const DEMAND_SMOOTHING_ALPHA: float = 0.22
const MAX_MONTHLY_DEMAND_STEP: float = 14.0

const WORKFORCE_SHARE: float = 0.52
const TARGET_SHOPS_PER_RES: float = 0.18
const TARGET_OFFICES_PER_RES: float = 0.16
const TARGET_IND_PER_RES: float = 0.18

const RES_MONTHLY_GROWTH_RATE: float = 0.028
const SHOP_MONTHLY_GROWTH_RATE: float = 0.030
const OFFICE_MONTHLY_GROWTH_RATE: float = 0.026
const IND_MONTHLY_GROWTH_RATE: float = 0.029
const DECLINE_RATE_MULT: float = 0.35

const EXTERNAL_SEED_RES: float = 24.0
const EXTERNAL_SEED_IND: float = 14.0
const EXTERNAL_SEED_SHOP: float = 10.0
const EXTERNAL_SEED_OFFICE: float = 6.0

const CAPACITY_DAMPING_START: float = 0.85
const MAX_ENTITY_CAP: float = 2000000.0


static func _safe_float(value: Variant, default_val: float) -> float:
	if value is bool:
		return 1.0 if bool(value) else 0.0
	if value is int or value is float:
		var f: float = float(value)
		if is_nan(f) or is_inf(f):
			return default_val
		return f
	return default_val


static func _round2(v: float) -> float:
	return round(v * 100.0) / 100.0


static func _round1(v: float) -> float:
	return round(v * 10.0) / 10.0


static func _round3(v: float) -> float:
	return round(v * 1000.0) / 1000.0


static func _step_toward(prev_val: float, target_val: float) -> float:
	var blended: float = prev_val + DEMAND_SMOOTHING_ALPHA * (target_val - prev_val)
	var delta: float = clampf(blended - prev_val, -MAX_MONTHLY_DEMAND_STEP, MAX_MONTHLY_DEMAND_STEP)
	return clampf(prev_val + delta, DEMAND_MIN, DEMAND_MAX)


static func _capacity_mult(current: float, cap: float) -> float:
	if cap <= 0.0:
		return 0.0
	var ratio: float = current / cap
	if ratio <= CAPACITY_DAMPING_START:
		return 1.0
	if ratio >= 1.0:
		return 0.0
	return clampf((1.0 - ratio) / (1.0 - CAPACITY_DAMPING_START), 0.0, 1.0)


static func _apply_growth(current: float, demand: float, rate: float, cap: float) -> float:
	var c: float = clampf(current, 0.0, cap)
	if demand >= 1.0:
		var cm: float = _capacity_mult(c, cap)
		if cm <= 0.0:
			return c
		var delta: float = (c * rate * (demand / 100.0)) * cm
		if delta < 1.0:
			delta = 1.0 * cm
		return clampf(c + delta, 0.0, cap)
	if demand <= -1.0 and c > 0.0:
		var decline: float = c * rate * DECLINE_RATE_MULT * (demand / 100.0)
		return clampf(c + decline, 0.0, cap)
	return c


static func _pick_driver(components: Dictionary) -> String:
	var keys: Array = components.keys()
	keys.sort()
	var best_key: String = "balanced"
	var best_abs: float = 4.0
	for k: Variant in keys:
		var ks: String = str(k)
		var v: float = absf(float(components[ks]))
		if v > best_abs:
			best_abs = v
			best_key = ks
	return best_key


static func step_demand_month(state: Dictionary, policy: Dictionary) -> Dictionary:
	var res: float = clampf(_safe_float(state.get("residential", 0.0), 0.0), 0.0, MAX_ENTITY_CAP)
	var shops: float = clampf(_safe_float(state.get("shops", 0.0), 0.0), 0.0, MAX_ENTITY_CAP)
	var offices: float = clampf(_safe_float(state.get("offices", 0.0), 0.0), 0.0, MAX_ENTITY_CAP)
	var ind: float = clampf(_safe_float(state.get("industry", 0.0), 0.0), 0.0, MAX_ENTITY_CAP)

	var prev_res_d: float = clampf(_safe_float(state.get("demand_res", 0.0), 0.0), DEMAND_MIN, DEMAND_MAX)
	var prev_shop_d: float = clampf(_safe_float(state.get("demand_shops", 0.0), 0.0), DEMAND_MIN, DEMAND_MAX)
	var prev_off_d: float = clampf(_safe_float(state.get("demand_offices", 0.0), 0.0), DEMAND_MIN, DEMAND_MAX)
	var prev_ind_d: float = clampf(_safe_float(state.get("demand_industry", 0.0), 0.0), DEMAND_MIN, DEMAND_MAX)

	var base_tax: float = clampf(_safe_float(policy.get("tax_pct", NEUTRAL_TAX_PCT), NEUTRAL_TAX_PCT), 0.0, 100.0)
	var tax_res: float = clampf(_safe_float(policy.get("tax_res", base_tax), base_tax), 0.0, 100.0)
	var tax_shops: float = clampf(_safe_float(policy.get("tax_shops", base_tax), base_tax), 0.0, 100.0)
	var tax_offices: float = clampf(_safe_float(policy.get("tax_offices", base_tax), base_tax), 0.0, 100.0)
	var tax_ind: float = clampf(_safe_float(policy.get("tax_ind", base_tax), base_tax), 0.0, 100.0)

	var wealth: float = clampf(_safe_float(policy.get("wealth", 50.0), 50.0), 0.0, 100.0)
	var schools: float = clampf(_safe_float(policy.get("schools", 50.0), 50.0), 0.0, 100.0)
	var connections: float = clampf(_safe_float(policy.get("connections", 50.0), 50.0), 0.0, 100.0)

	var cap_res: float = clampf(_safe_float(policy.get("zoned_cap_res", MAX_ENTITY_CAP), MAX_ENTITY_CAP), 0.0, MAX_ENTITY_CAP)
	var cap_shops: float = clampf(_safe_float(policy.get("zoned_cap_shops", MAX_ENTITY_CAP), MAX_ENTITY_CAP), 0.0, MAX_ENTITY_CAP)
	var cap_offices: float = clampf(_safe_float(policy.get("zoned_cap_offices", MAX_ENTITY_CAP), MAX_ENTITY_CAP), 0.0, MAX_ENTITY_CAP)
	var cap_ind: float = clampf(_safe_float(policy.get("zoned_cap_ind", MAX_ENTITY_CAP), MAX_ENTITY_CAP), 0.0, MAX_ENTITY_CAP)

	var conn_norm: float = connections / 100.0
	var edu_norm: float = schools / 100.0
	var wealth_norm: float = wealth / 100.0

	var workforce: float = res * WORKFORCE_SHARE
	var total_jobs: float = shops + offices + ind

	var jobs_ratio: float = 1.15
	var unemployment_pct: float = 0.0
	var job_vacancy_pct: float = 15.0 if total_jobs > 0.0 else 0.0
	if workforce > 1.0:
		jobs_ratio = total_jobs / workforce
		unemployment_pct = _round1(clampf((1.0 - jobs_ratio) * 100.0, 0.0, 100.0))
		job_vacancy_pct = _round1(clampf(((total_jobs - workforce) / maxf(total_jobs, 1.0)) * 100.0, 0.0, 100.0))

	var res_jobs_term: float = clampf((jobs_ratio - 0.85) * 65.0, -45.0, 45.0)
	var res_tax_term: float = clampf((NEUTRAL_TAX_PCT - tax_res) * TAX_SENSITIVITY, -75.0, 45.0)
	var res_school_term: float = (edu_norm - 0.40) * 18.0
	var res_conn_term: float = EXTERNAL_SEED_RES * (0.25 + 0.75 * conn_norm)
	var target_res: float = clampf(res_jobs_term + res_tax_term + res_school_term + res_conn_term, DEMAND_MIN, DEMAND_MAX)

	var shop_target_pop: float = maxf(12.0, res * TARGET_SHOPS_PER_RES * (0.75 + 0.55 * wealth_norm))
	var shop_gap_term: float = clampf(((shop_target_pop - shops) / maxf(shop_target_pop, 1.0)) * 60.0, -45.0, 50.0)
	var shop_tax_term: float = clampf((NEUTRAL_TAX_PCT - tax_shops) * TAX_SENSITIVITY, -75.0, 40.0)
	var shop_conn_term: float = EXTERNAL_SEED_SHOP * conn_norm
	var target_shops: float = clampf(shop_gap_term + shop_tax_term + shop_conn_term, DEMAND_MIN, DEMAND_MAX)

	var office_target_pop: float = maxf(8.0, res * TARGET_OFFICES_PER_RES * (0.35 + 1.15 * edu_norm) * (0.70 + 0.60 * wealth_norm))
	var office_gap_term: float = clampf(((office_target_pop - offices) / maxf(office_target_pop, 1.0)) * 58.0, -45.0, 48.0)
	var office_tax_term: float = clampf((NEUTRAL_TAX_PCT - tax_offices) * TAX_SENSITIVITY, -75.0, 40.0)
	var office_edu_term: float = (edu_norm - 0.45) * 28.0
	var office_conn_term: float = EXTERNAL_SEED_OFFICE * (0.2 + 0.8 * conn_norm)
	var target_offices: float = clampf(office_gap_term + office_tax_term + office_edu_term + office_conn_term, DEMAND_MIN, DEMAND_MAX)

	var ind_edu_shift: float = 1.35 - 0.75 * edu_norm
	var ind_target_pop: float = maxf(12.0, res * TARGET_IND_PER_RES * ind_edu_shift * (0.60 + 0.70 * conn_norm))
	var ind_gap_term: float = clampf(((ind_target_pop - ind) / maxf(ind_target_pop, 1.0)) * 58.0, -45.0, 48.0)
	var ind_tax_term: float = clampf((NEUTRAL_TAX_PCT - tax_ind) * TAX_SENSITIVITY, -75.0, 40.0)
	var ind_conn_term: float = EXTERNAL_SEED_IND * (0.20 + 0.80 * conn_norm)
	var target_ind: float = clampf(ind_gap_term + ind_tax_term + ind_conn_term, DEMAND_MIN, DEMAND_MAX)

	var d_res: float = _step_toward(prev_res_d, target_res)
	var d_shops: float = _step_toward(prev_shop_d, target_shops)
	var d_offices: float = _step_toward(prev_off_d, target_offices)
	var d_ind: float = _step_toward(prev_ind_d, target_ind)

	var ind_share: float = ind / maxf(total_jobs, 1.0)
	var off_share: float = offices / maxf(total_jobs, 1.0)
	var d_res_poor: float = _round2(clampf(d_res + (ind_share - 0.30) * 24.0 + (0.50 - wealth_norm) * 16.0, DEMAND_MIN, DEMAND_MAX))
	var d_res_middle: float = _round2(clampf(d_res + (edu_norm - 0.45) * 12.0, DEMAND_MIN, DEMAND_MAX))
	var d_res_rich: float = _round2(clampf(d_res + (off_share - 0.25) * 28.0 + (wealth_norm - 0.50) * 22.0 + (edu_norm - 0.55) * 16.0 - maxf(0.0, tax_res - 10.0) * 3.0, DEMAND_MIN, DEMAND_MAX))

	var next_res: float = _apply_growth(res, d_res, RES_MONTHLY_GROWTH_RATE, cap_res)
	var next_shops: float = _apply_growth(shops, d_shops, SHOP_MONTHLY_GROWTH_RATE, cap_shops)
	var next_offices: float = _apply_growth(offices, d_offices, OFFICE_MONTHLY_GROWTH_RATE, cap_offices)
	var next_ind: float = _apply_growth(ind, d_ind, IND_MONTHLY_GROWTH_RATE, cap_ind)

	var max_swing: float = maxf(
		maxf(absf(d_res - prev_res_d), absf(d_shops - prev_shop_d)),
		maxf(absf(d_offices - prev_off_d), absf(d_ind - prev_ind_d))
	)

	return {
		"residential": _round2(next_res),
		"shops": _round2(next_shops),
		"offices": _round2(next_offices),
		"industry": _round2(next_ind),
		"demand_res": _round2(d_res),
		"demand_shops": _round2(d_shops),
		"demand_offices": _round2(d_offices),
		"demand_industry": _round2(d_ind),
		"demand_res_by_wealth": {
			"poor": d_res_poor,
			"middle": d_res_middle,
			"rich": d_res_rich,
		},
		"unemployment_pct": unemployment_pct,
		"job_vacancy_pct": job_vacancy_pct,
		"jobs_per_worker": _round3(jobs_ratio),
		"max_monthly_swing": _round2(max_swing),
		"primary_drivers": {
			"residential": _pick_driver({"jobs": res_jobs_term, "tax": res_tax_term, "schools": res_school_term, "connections": res_conn_term}),
			"shops": _pick_driver({"market_gap": shop_gap_term, "tax": shop_tax_term, "connections": shop_conn_term}),
			"offices": _pick_driver({"market_gap": office_gap_term, "tax": office_tax_term, "schools": office_edu_term, "connections": office_conn_term}),
			"industry": _pick_driver({"market_gap": ind_gap_term, "tax": ind_tax_term, "connections": ind_conn_term}),
		},
	}
