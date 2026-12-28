class_name TicketPrice
extends RefCounted

# GDScript not run in Godot.
# Syncity Unlimited - Worker I Job 4 (Improved): TicketPrice
# Plain deterministic logic: no scenes, nodes, or file I/O.

const DAYS_PER_MONTH: float = 30.0
const TRIPS_PER_COMMUTER_DAY: float = 2.0
const DEFAULT_CAR_OCCUPANCY: float = 1.3
const MAX_CRUSH_LOAD_RATIO: float = 1.30
const MAX_SLIDER_PRICE_CAP: float = 10000.0
const OVERCROWD_OPEX_SURCHARGE_MAX: float = 0.15
const CROSS_MODE_SUBSTITUTION_SHARE: float = 0.25

const MODES_ORDER: Array[String] = ["bus", "tram", "train", "metro"]

const MODE_SPECS: Dictionary = {
	"bus": {
		"ref_price": 2.0,
		"free_boost": 1.32,
		"elasticity": 1.75,
		"car_diversion_share": 0.62,
		"choke_price_mult": 8.0,
	},
	"tram": {
		"ref_price": 3.0,
		"free_boost": 1.28,
		"elasticity": 1.65,
		"car_diversion_share": 0.70,
		"choke_price_mult": 9.0,
	},
	"train": {
		"ref_price": 4.0,
		"free_boost": 1.24,
		"elasticity": 1.55,
		"car_diversion_share": 0.78,
		"choke_price_mult": 10.0,
	},
	"metro": {
		"ref_price": 5.0,
		"free_boost": 1.22,
		"elasticity": 1.50,
		"car_diversion_share": 0.84,
		"choke_price_mult": 11.0,
	},
}

const WEALTH_PRICE_TOLERANCE: Dictionary = {
	"poor": 0.60,
	"middle": 1.00,
	"rich": 1.85,
}

const DEFAULT_WEALTH_MIX: Dictionary = {
	"poor": 0.35,
	"middle": 0.45,
	"rich": 0.20,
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


static func _normalize_wealth_mix(wealth_mix: Dictionary) -> Dictionary:
	var p: float = maxf(0.0, _safe_float(wealth_mix.get("poor", DEFAULT_WEALTH_MIX["poor"]), float(DEFAULT_WEALTH_MIX["poor"])))
	var m: float = maxf(0.0, _safe_float(wealth_mix.get("middle", DEFAULT_WEALTH_MIX["middle"]), float(DEFAULT_WEALTH_MIX["middle"])))
	var r: float = maxf(0.0, _safe_float(wealth_mix.get("rich", DEFAULT_WEALTH_MIX["rich"]), float(DEFAULT_WEALTH_MIX["rich"])))
	var s: float = p + m + r
	if s <= 0.0:
		return DEFAULT_WEALTH_MIX.duplicate()
	return {"poor": p / s, "middle": m / s, "rich": r / s}


static func _demand_multiplier_for_wealth(
	price: float,
	ref_price: float,
	free_boost: float,
	elasticity: float,
	choke_mult: float,
	tol: float
) -> float:
	if price <= 0.0:
		return free_boost
	var eff_ref: float = maxf(0.1, ref_price * tol)
	var choke_price: float = eff_ref * choke_mult
	if price >= choke_price:
		return 0.0
	var ratio: float = price / eff_ref
	var base_decay: float = free_boost / (1.0 + pow(ratio, elasticity))
	var taper: float = 0.5 * (1.0 + cos(PI * (price / choke_price)))
	return _clampf_val(base_decay * taper, 0.0, free_boost)


static func evaluate_mode_fare_improved(
	mode: String,
	price: Variant,
	base_daily_riders: Variant,
	daily_capacity: Variant,
	monthly_operating_cost: Variant,
	wealth_mix: Dictionary,
	car_occupancy: float = DEFAULT_CAR_OCCUPANCY,
	bonus_spillover_riders: float = 0.0
) -> Dictionary:
	var m_key: String = mode.strip_edges().to_lower()
	if not MODE_SPECS.has(m_key):
		m_key = "bus"
	var spec: Dictionary = MODE_SPECS[m_key]
	var ref_price: float = float(spec["ref_price"])
	var free_boost: float = float(spec["free_boost"])
	var elasticity: float = float(spec["elasticity"])
	var choke_mult: float = float(spec["choke_price_mult"])
	var diversion: float = float(spec["car_diversion_share"])

	var clean_price: float = _clampf_val(_safe_float(price, ref_price), 0.0, MAX_SLIDER_PRICE_CAP)
	var clean_base: float = maxf(0.0, _safe_float(base_daily_riders, 0.0))
	var clean_cap: float = maxf(0.0, _safe_float(daily_capacity, 0.0))
	var clean_op_cost: float = maxf(0.0, _safe_float(monthly_operating_cost, 0.0))
	var clean_occ: float = maxf(1.0, _safe_float(car_occupancy, DEFAULT_CAR_OCCUPANCY))
	var clean_bonus: float = maxf(0.0, _safe_float(bonus_spillover_riders, 0.0))
	var w_mix: Dictionary = _normalize_wealth_mix(wealth_mix)

	var ref_norm: float = _demand_multiplier_for_wealth(ref_price, ref_price, free_boost, elasticity, choke_mult, 1.0)
	if ref_norm <= 0.0:
		ref_norm = 0.5

	var tiers: Array[String] = ["poor", "middle", "rich"]
	var tier_unconstrained: Dictionary = {}
	var unconstrained_sum: float = 0.0
	for w_tier in tiers:
		var mult: float = _demand_multiplier_for_wealth(
			clean_price, ref_price, free_boost, elasticity, choke_mult, float(WEALTH_PRICE_TOLERANCE[w_tier])
		)
		var t_riders: float = clean_base * float(w_mix[w_tier]) * (mult / ref_norm)
		tier_unconstrained[w_tier] = t_riders
		unconstrained_sum += t_riders

	var total_demand: float = unconstrained_sum + clean_bonus
	var max_boardable: float = clean_cap * MAX_CRUSH_LOAD_RATIO
	var actual_daily_riders: float = minf(total_demand, max_boardable) if clean_cap > 0.0 else 0.0
	var crowding_ratio: float = (actual_daily_riders / clean_cap) if clean_cap > 0.0 else 0.0
	var unmet_riders: float = maxf(0.0, total_demand - actual_daily_riders)

	var scale: float = (actual_daily_riders / total_demand) if total_demand > 0.0 else 0.0
	var riders_by_wealth: Dictionary = {}
	for w_tier in tiers:
		var bonus_share: float = clean_bonus * float(w_mix[w_tier])
		riders_by_wealth[w_tier] = int(round((float(tier_unconstrained[w_tier]) + bonus_share) * scale))

	var poor_ref_mult: float = _demand_multiplier_for_wealth(ref_price, ref_price, free_boost, elasticity, choke_mult, float(WEALTH_PRICE_TOLERANCE["poor"]))
	var poor_ref_riders: float = clean_base * float(w_mix["poor"]) * (poor_ref_mult / ref_norm)
	var poor_access_pct: float = snappedf(_clampf_val((float(riders_by_wealth["poor"]) / poor_ref_riders) * 100.0, 0.0, 200.0), 0.1) if poor_ref_riders > 0.0 else 0.0

	var overcrowd_frac: float = _clampf_val((crowding_ratio - 1.0) / maxf(0.01, MAX_CRUSH_LOAD_RATIO - 1.0), 0.0, 1.0)
	var effective_op_cost: float = clean_op_cost * (1.0 + overcrowd_frac * OVERCROWD_OPEX_SURCHARGE_MAX)

	var daily_riders_int: int = int(round(actual_daily_riders))
	var monthly_riders: float = float(daily_riders_int) * DAYS_PER_MONTH
	var monthly_fare_income: float = monthly_riders * clean_price
	var monthly_net_balance: float = monthly_fare_income - effective_op_cost
	var farebox_recovery_pct: float = snappedf((monthly_fare_income / effective_op_cost) * 100.0, 0.1) if effective_op_cost > 0.0 else 0.0

	var cars_removed_daily: float = (actual_daily_riders * diversion) / (TRIPS_PER_COMMUTER_DAY * clean_occ)
	var ref_daily_riders: float = minf(clean_base, max_boardable) if clean_cap > 0.0 else 0.0
	var ref_cars_removed: float = (ref_daily_riders * diversion) / (TRIPS_PER_COMMUTER_DAY * clean_occ)
	var extra_cars_vs_ref: float = ref_cars_removed - cars_removed_daily

	return {
		"mode": m_key,
		"ticket_price": snappedf(clean_price, 0.01),
		"daily_riders": daily_riders_int,
		"unmet_daily_riders": int(round(unmet_riders)),
		"riders_by_wealth": riders_by_wealth,
		"poor_access_pct": poor_access_pct,
		"monthly_riders": int(round(monthly_riders)),
		"crowding_ratio": snappedf(crowding_ratio, 0.001),
		"monthly_fare_income": int(round(monthly_fare_income)),
		"monthly_operating_cost": int(round(effective_op_cost)),
		"monthly_net_balance": int(round(monthly_net_balance)),
		"farebox_recovery_pct": farebox_recovery_pct,
		"daily_cars_removed": int(round(cars_removed_daily)),
		"extra_cars_vs_ref_fare": int(round(extra_cars_vs_ref)),
	}


static func find_optimal_fare(
	mode: String,
	base_daily_riders: float,
	daily_capacity: float,
	monthly_operating_cost: float,
	wealth_mix: Dictionary,
	car_occupancy: float = DEFAULT_CAR_OCCUPANCY
) -> Dictionary:
	var m_key: String = mode.strip_edges().to_lower()
	if not MODE_SPECS.has(m_key):
		m_key = "bus"
	var ref_p: float = float(MODE_SPECS[m_key]["ref_price"])
	var max_scan: float = ref_p * 6.0
	var best_res: Dictionary = evaluate_mode_fare_improved(m_key, 0.0, base_daily_riders, daily_capacity, monthly_operating_cost, wealth_mix, car_occupancy)
	var p: float = 0.5
	while p <= max_scan + 0.0001:
		var cand: Dictionary = evaluate_mode_fare_improved(m_key, p, base_daily_riders, daily_capacity, monthly_operating_cost, wealth_mix, car_occupancy)
		if int(cand["monthly_fare_income"]) > int(best_res["monthly_fare_income"]):
			best_res = cand
		p += 0.5
	return {
		"mode": m_key,
		"optimal_revenue_price": float(best_res["ticket_price"]),
		"max_monthly_fare_income": int(best_res["monthly_fare_income"]),
		"daily_riders_at_optimal": int(best_res["daily_riders"]),
		"daily_cars_removed_at_optimal": int(best_res["daily_cars_removed"]),
		"farebox_recovery_pct": float(best_res["farebox_recovery_pct"]),
	}


static func evaluate_city_fares_improved(
	prices_by_mode: Dictionary,
	mode_configs: Dictionary,
	wealth_mix: Dictionary,
	enable_cross_mode_substitution: bool = true
) -> Dictionary:
	var active_modes: Array[String] = []
	for m_key in MODES_ORDER:
		if mode_configs.has(m_key) and not (mode_configs[m_key] as Dictionary).is_empty():
			active_modes.append(m_key)

	if active_modes.is_empty():
		return {
			"total_daily_riders": 0,
			"total_monthly_fare_income": 0,
			"total_monthly_operating_cost": 0,
			"total_monthly_net_balance": 0,
			"total_farebox_recovery_pct": 0.0,
			"total_daily_cars_removed": 0,
			"cross_mode_shifted_riders": 0,
			"modes": {},
		}

	var pass1: Dictionary = {}
	var price_ratios: Dictionary = {}
	for m_key in active_modes:
		var cfg: Dictionary = mode_configs[m_key]
		var ref_p: float = float(MODE_SPECS[m_key]["ref_price"])
		var p_val: float = _clampf_val(_safe_float(prices_by_mode.get(m_key, ref_p), ref_p), 0.0, MAX_SLIDER_PRICE_CAP)
		price_ratios[m_key] = p_val / ref_p
		pass1[m_key] = evaluate_mode_fare_improved(
			m_key, p_val,
			_safe_float(cfg.get("base_daily_riders", 0.0), 0.0),
			_safe_float(cfg.get("daily_capacity", 0.0), 0.0),
			_safe_float(cfg.get("monthly_operating_cost", 0.0), 0.0),
			wealth_mix,
			_safe_float(cfg.get("car_occupancy", DEFAULT_CAR_OCCUPANCY), DEFAULT_CAR_OCCUPANCY)
		)

	var spillover_in: Dictionary = {}
	for m_key in active_modes:
		spillover_in[m_key] = 0.0
	var total_shifted_pool: float = 0.0

	if enable_cross_mode_substitution and active_modes.size() >= 2:
		for m_key in active_modes:
			if float(price_ratios[m_key]) > 1.15:
				var cfg: Dictionary = mode_configs[m_key]
				var base_r: float = maxf(0.0, _safe_float(cfg.get("base_daily_riders", 0.0), 0.0))
				var lost_r: float = maxf(0.0, base_r - float((pass1[m_key] as Dictionary)["daily_riders"]))
				if lost_r <= 0.0:
					continue
				var cheaper: Array[Dictionary] = []
				var w_sum: float = 0.0
				for alt in active_modes:
					if alt == m_key:
						continue
					if float(price_ratios[alt]) < float(price_ratios[m_key]) and float(price_ratios[alt]) <= 1.25:
						var w: float = maxf(0.1, float(price_ratios[m_key]) - float(price_ratios[alt]))
						cheaper.append({"alt": alt, "w": w})
						w_sum += w
				if not cheaper.is_empty() and w_sum > 0.0:
					var shift_total: float = lost_r * CROSS_MODE_SUBSTITUTION_SHARE
					total_shifted_pool += shift_total
					for c in cheaper:
						var alt_k: String = str(c["alt"])
						spillover_in[alt_k] = float(spillover_in[alt_k]) + shift_total * (float(c["w"]) / w_sum)

	var per_mode: Dictionary = {}
	var total_daily_riders: int = 0
	var total_monthly_income: int = 0
	var total_monthly_cost: int = 0
	var total_cars_removed: int = 0

	for m_key in active_modes:
		var cfg: Dictionary = mode_configs[m_key]
		var ref_p: float = float(MODE_SPECS[m_key]["ref_price"])
		var p_val: float = _clampf_val(_safe_float(prices_by_mode.get(m_key, ref_p), ref_p), 0.0, MAX_SLIDER_PRICE_CAP)
		var res: Dictionary = pass1[m_key]
		if float(spillover_in[m_key]) > 0.0:
			res = evaluate_mode_fare_improved(
				m_key, p_val,
				_safe_float(cfg.get("base_daily_riders", 0.0), 0.0),
				_safe_float(cfg.get("daily_capacity", 0.0), 0.0),
				_safe_float(cfg.get("monthly_operating_cost", 0.0), 0.0),
				wealth_mix,
				_safe_float(cfg.get("car_occupancy", DEFAULT_CAR_OCCUPANCY), DEFAULT_CAR_OCCUPANCY),
				float(spillover_in[m_key])
			)
		per_mode[m_key] = res
		total_daily_riders += int(res["daily_riders"])
		total_monthly_income += int(res["monthly_fare_income"])
		total_monthly_cost += int(res["monthly_operating_cost"])
		total_cars_removed += int(res["daily_cars_removed"])

	var total_recovery: float = snappedf((float(total_monthly_income) / float(total_monthly_cost)) * 100.0, 0.1) if total_monthly_cost > 0 else 0.0

	return {
		"total_daily_riders": total_daily_riders,
		"total_monthly_fare_income": total_monthly_income,
		"total_monthly_operating_cost": total_monthly_cost,
		"total_monthly_net_balance": total_monthly_income - total_monthly_cost,
		"total_farebox_recovery_pct": total_recovery,
		"total_daily_cars_removed": total_cars_removed,
		"cross_mode_shifted_riders": int(round(total_shifted_pool)),
		"modes": per_mode,
	}
