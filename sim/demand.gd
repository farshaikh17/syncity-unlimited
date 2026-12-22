class_name DemandModel
extends RefCounted
## Computes R/C/I and per-wealth-tier demand and normalized UI bars per SIMULATION.md §3.

var pop_total: int = 0
var pop_by_tier: Array[int] = [0, 0, 0]
var jobs_c: int = 0
var jobs_i: int = 0

var raw_r: float = 0.0
var raw_c: float = 0.0
var raw_i: float = 0.0
var bar_r: float = 0.0
var bar_c: float = 0.0
var bar_i: float = 0.0

## Set by the city from its rules, landmarks, popularity and neighbours; they only scale wishes above zero.
var mod_r: float = 1.0
var mod_c: float = 1.0
var mod_i: float = 1.0
## 0..100. Educated people earn more, so more of the demand is for wealthy buildings.
var education: float = 25.0
var trade_routes: int = 0

var demand_by_cat_tier: Dictionary = {} # Zones.Category -> Array[float] (3 tiers)
var tax_rates: Dictionary = {} # Zones.Category -> Array[float] (3 tiers, 0..20)


func _init(default_tax: float = 9.0) -> void:
	for cat: int in [Zones.Category.RESIDENTIAL, Zones.Category.COMMERCIAL, Zones.Category.INDUSTRIAL]:
		tax_rates[cat] = [default_tax, default_tax, default_tax]
		demand_by_cat_tier[cat] = [0.0, 0.0, 0.0]


func set_tax_rate(cat: int, tier: int, pct: float) -> void:
	if not tax_rates.has(cat) or tier < 1 or tier > 3:
		return
	var arr: Array = tax_rates[cat] as Array
	arr[tier - 1] = clampf(pct, 0.0, 20.0)


func get_tax_rate(cat: int, tier: int) -> float:
	if not tax_rates.has(cat) or tier < 1 or tier > 3:
		return 9.0
	var arr: Array = tax_rates[cat] as Array
	return float(arr[tier - 1])


func recompute(buildings: Dictionary, tuning: Dictionary, has_highway_conn: bool = false) -> void:
	pop_total = 0
	pop_by_tier = [0, 0, 0]
	jobs_c = 0
	jobs_i = 0

	for b_v: Variant in buildings.values():
		var b: Dictionary = b_v as Dictionary
		if bool(b.get("abandoned", false)):
			continue
		var cat: int = int(b.get("zone_cat", Zones.Category.NONE))
		var tier: int = clampi(int(b.get("tier", 1)), 1, 3)
		if cat == Zones.Category.RESIDENTIAL:
			var res: int = int(b.get("residents", 0))
			pop_total += res
			pop_by_tier[tier - 1] += res
		elif cat == Zones.Category.COMMERCIAL:
			jobs_c += int(b.get("jobs", 0))
		elif cat == Zones.Category.INDUSTRIAL:
			jobs_i += int(b.get("jobs", 0))

	_recompute_from_totals(tuning, has_highway_conn)


func apply_building_delta(cat: int, tier: int, res_delta: int, job_delta: int, tuning: Dictionary, has_highway_conn: bool = false) -> void:
	var t_clamped: int = clampi(tier, 1, 3)
	if cat == Zones.Category.RESIDENTIAL:
		pop_total += res_delta
		pop_by_tier[t_clamped - 1] += res_delta
	elif cat == Zones.Category.COMMERCIAL:
		jobs_c += job_delta
	elif cat == Zones.Category.INDUSTRIAL:
		jobs_i += job_delta
	_recompute_from_totals(tuning, has_highway_conn)


func _recompute_from_totals(tuning: Dictionary, has_highway_conn: bool = false) -> void:

	var d_cfg: Dictionary = tuning.get("demand", {}) as Dictionary
	var r_job_ratio: float = float(d_cfg.get("residential_job_ratio", 1.1))
	var r_base_growth: float = float(d_cfg.get("residential_base_growth", 200.0))
	var workers_ratio: float = float(d_cfg.get("workers_per_resident", 1.0))
	var c_pop_ratio: float = float(d_cfg.get("commercial_pop_ratio", 0.25))
	var i_pop_ratio: float = float(d_cfg.get("industrial_pop_ratio", 0.30))
	var i_export: float = float(d_cfg.get("industrial_export_demand", 150.0))
	i_export *= 1.0 + 0.5 * float(maxi(trade_routes, 1 if has_highway_conn else 0))
	# Trade grows with the city, so industry stays useful in a metropolis.
	i_export += float(pop_total) * 0.02 * float(trade_routes)

	# Newcomers looking for a fresh start fill a young town; a grown city only attracts people it has jobs for.
	r_base_growth *= clampf(1.0 - float(pop_total) / maxf(1.0, float(d_cfg.get("residential_base_growth_until", 2000.0))), 0.0, 1.0)

	var p_workers: float = float(pop_total) * workers_ratio
	var base_r: float = float(jobs_c + jobs_i) * r_job_ratio - p_workers + r_base_growth
	var base_c: float = float(pop_total) * c_pop_ratio - float(jobs_c)
	var base_i: float = float(pop_total) * i_pop_ratio - float(jobs_i) + i_export

	base_r *= mod_r if base_r > 0.0 else 1.0
	base_c *= mod_c if base_c > 0.0 else 1.0
	base_i *= mod_i if base_i > 0.0 else 1.0

	var shares: Array[float] = _tier_shares()
	raw_r = _apply_tiers(Zones.Category.RESIDENTIAL, base_r, shares, d_cfg)
	raw_c = _apply_tiers(Zones.Category.COMMERCIAL, base_c, shares, d_cfg)
	raw_i = _apply_tiers(Zones.Category.INDUSTRIAL, base_i, shares, d_cfg)

	var norm: float = maxf(120.0, float(pop_total) * 0.20 + 120.0)
	bar_r = clampf(raw_r / norm, -1.0, 1.0)
	bar_c = clampf(raw_c / norm, -1.0, 1.0)
	bar_i = clampf(raw_i / norm, -1.0, 1.0)


func get_tier_demand(cat: int, tier: int) -> float:
	if not demand_by_cat_tier.has(cat) or tier < 1 or tier > 3:
		return 0.0
	var arr: Array = demand_by_cat_tier[cat] as Array
	return float(arr[tier - 1])


func _tier_shares() -> Array[float]:
	if pop_total <= 0:
		return [0.6, 0.3, 0.1]
	var total_f: float = float(pop_total)
	var smart: float = clampf((education - 25.0) / 75.0, 0.0, 1.0)
	return [
		maxf(0.15, float(pop_by_tier[0]) / total_f) * (1.0 - smart * 0.5),
		maxf(0.10, float(pop_by_tier[1]) / total_f) + smart * 0.20,
		maxf(0.05, float(pop_by_tier[2]) / total_f) + smart * 0.15,
	]


func _apply_tiers(cat: int, base_demand: float, shares: Array[float], d_cfg: Dictionary) -> float:
	var t_base: float = float(d_cfg.get("tax_factor_base", 1.4))
	var t_div: float = maxf(0.1, float(d_cfg.get("tax_factor_divisor", 10.0)))
	var t_min: float = float(d_cfg.get("tax_factor_min", 0.2))
	var t_max: float = float(d_cfg.get("tax_factor_max", 1.4))
	var share_sum: float = shares[0] + shares[1] + shares[2]
	var tier_arr: Array = demand_by_cat_tier[cat] as Array
	var sum_val: float = 0.0
	for i: int in range(3):
		var t_pct: float = get_tax_rate(cat, i + 1)
		var factor: float = clampf(t_base - t_pct / t_div, t_min, t_max)
		var val: float = base_demand * (shares[i] / share_sum) * factor if base_demand > 0.0 else base_demand * (shares[i] / share_sum)
		tier_arr[i] = val
		sum_val += val
	return sum_val
