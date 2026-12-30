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
## Shop and hotel jobs that visitors of the city ask for (set from the specialisations each month).
var tourist_commerce: float = 0.0
var bar_i: float = 0.0

## Set by the city from its rules, landmarks, popularity and neighbours; they only scale wishes above zero.
var mod_r: float = 1.0
var mod_c: float = 1.0
## Jobs that special buildings (the Crown Tower, the Sun Pyramid) add to the city, set by the world from its services.
var landmark_jobs: int = 0
var mod_i: float = 1.0
## Share of the homes, shops and factories that high taxes or a hated mayor keep empty (see MovingOut), set by the world each month.
var staying_away: Dictionary = {}
## 0..100. Educated people earn more, so more of the demand is for wealthy buildings.
var education: float = 25.0
var trade_routes: int = 0
## Workers who found no job they can reach in time, although there are free ones. Newcomers hear about that and stay away.
var stranded_workers: int = 0
## Open jobs that lack workers, pulling new residents into the city.
var worker_shortage: int = 0
## Reference to the aging system, set by SimWorld so workers come from adults only.
var aging: AgingSystem = null
var worker_total: int = 0

const KINDS_C: Array[String] = ["shops", "offices"]
const KINDS_I: Array[String] = ["farming", "heavy", "manufacturing", "high_tech"]
## What the player builds to let each part of the city grow further, shown when growth has hit its limit.
const LIMIT_HELP: Dictionary = {
	"homes": "Build parks, squares or sports fields: people want somewhere to go before more of them move in.",
	"shops": "Build a road to a neighbouring city, or a landmark that brings visitors.",
	"offices": "Build a library, high school, college or airport: offices need trained people and connections.",
	"industry": "Build a road to another neighbouring city, so factories can sell more.",
}

var jobs_by_kind: Dictionary = {} # kind -> jobs
var empty_plots: Dictionary = {} # Zones.Category -> zoned plots without a building, counted at every growth pass
var demand_by_kind: Dictionary = {} # kind -> wished-for extra jobs, below zero when there are too many
## "homes" (people), "shops", "offices", "industry" (jobs) -> the most the city can hold now. Missing means no limit.
var limits: Dictionary = {}
## Work drawn in by what the city is known for: kind -> factor.
var pull: Dictionary = {}
## Set by the cheat menu: every part of the city wants more.
var force_high: bool = false
## Share of what factories would have paid for imports that stays in the city when they use our own steel, plastics and fuel
## (0.0 .. 1.0). Raised by the Fuel Refinery and the processing plants; makes industry fill more jobs.
var industry_supply_bonus: float = 0.0
var held_back: Array[String] = [] # keys of `limits` that stop growth right now
## Kinds that have a tax of their own; the others pay the tax of their wealth level.
var kind_tax: Dictionary = {"offices": 9.0, "farming": 9.0}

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


func set_kind_tax(kind: String, pct: float) -> bool:
	if not kind_tax.has(kind):
		return false
	kind_tax[kind] = clampf(pct, 0.0, 20.0)
	return true


## The tax a building pays, in percent.
func tax_for(b: Dictionary) -> float:
	var kind: String = str(b.get("kind", ""))
	if kind_tax.has(kind):
		return float(kind_tax[kind])
	return get_tax_rate(int(b.get("zone_cat", Zones.Category.NONE)), clampi(int(b.get("tier", 1)), 1, 3))


## Buildings from old saves and mods may not say what kind they are.
static func kind_of(b: Dictionary, cat: int) -> String:
	var kind: String = str(b.get("kind", ""))
	if cat == Zones.Category.COMMERCIAL:
		return kind if KINDS_C.has(kind) else "shops"
	if cat == Zones.Category.INDUSTRIAL:
		return kind if KINDS_I.has(kind) else "manufacturing"
	return kind


func get_kind_demand(kind: String) -> float:
	return float(demand_by_kind.get(kind, 0.0))


func recompute(buildings: Dictionary, tuning: Dictionary, has_highway_conn: bool = false) -> void:
	pop_total = 0
	worker_total = 0
	pop_by_tier = [0, 0, 0]
	jobs_c = 0
	jobs_i = 0
	jobs_by_kind.clear()

	for b_v: Variant in buildings.values():
		var b: Dictionary = b_v as Dictionary
		if bool(b.get("abandoned", false)):
			continue
		var cat: int = int(b.get("zone_cat", Zones.Category.NONE))
		var tier: int = clampi(int(b.get("tier", 1)), 1, 3)
		if cat == Zones.Category.RESIDENTIAL:
			var res: int = int(b.get("residents", 0))
			if aging != null:
				worker_total += aging.workers_at(b, tuning)
			pop_total += res
			pop_by_tier[tier - 1] += res
		elif cat == Zones.Category.COMMERCIAL:
			jobs_c += int(b.get("jobs", 0))
			_add_kind_jobs(kind_of(b, cat), int(b.get("jobs", 0)))
		elif cat == Zones.Category.INDUSTRIAL:
			jobs_i += int(b.get("jobs", 0))
			_add_kind_jobs(kind_of(b, cat), int(b.get("jobs", 0)))

	_recompute_from_totals(tuning, has_highway_conn)


func apply_building_delta(cat: int, tier: int, res_delta: int, job_delta: int, tuning: Dictionary, has_highway_conn: bool = false, kind: String = "", worker_delta: int = 0) -> void:
	var t_clamped: int = clampi(tier, 1, 3)
	if cat == Zones.Category.RESIDENTIAL:
		worker_total += worker_delta
		pop_total += res_delta
		pop_by_tier[t_clamped - 1] += res_delta
	elif cat == Zones.Category.COMMERCIAL:
		jobs_c += job_delta
	elif cat == Zones.Category.INDUSTRIAL:
		jobs_i += job_delta
	if cat != Zones.Category.RESIDENTIAL:
		_add_kind_jobs(kind_of({"kind": kind}, cat), job_delta)
	_recompute_from_totals(tuning, has_highway_conn)


func _add_kind_jobs(kind: String, amount: int) -> void:
	jobs_by_kind[kind] = int(jobs_by_kind.get(kind, 0)) + amount


func _pull_of(kind: String) -> float:
	return float(pull.get(kind, 1.0))


## How the wished-for jobs are divided. Farms suit a small, simple town; offices and high-tech follow schools and size.
func _kind_shares() -> Dictionary:
	var smart: float = clampf(education / 100.0, 0.0, 1.0)
	var size_f: float = clampf(float(pop_total) / 4000.0, 0.0, 1.0)
	var offices: float = minf(0.65, clampf((float(pop_total) - 150.0) / 1500.0, 0.0, 0.5) * (0.5 + smart * 0.7) * _pull_of("offices"))
	var farming: float = lerpf(0.30, 0.05, size_f) * _pull_of("farming")
	var heavy: float = lerpf(0.34, 0.10, smart) * _pull_of("heavy")
	var high_tech: float = clampf((education - 35.0) / 65.0, 0.0, 1.0) * lerpf(0.3, 0.6, size_f) * _pull_of("high_tech")
	var making: float = 0.40 * _pull_of("manufacturing")
	var sum_i: float = farming + heavy + high_tech + making
	return {"shops": 1.0 - offices, "offices": offices, "farming": farming / sum_i, "heavy": heavy / sum_i, "manufacturing": making / sum_i, "high_tech": high_tech / sum_i}


## Splits a wish for jobs over the kinds, keeps each below its limit, and returns the wish for the whole group.
func _split_kinds(kinds: Array[String], target: float, boost: float, shares: Dictionary, d_cfg: Dictionary) -> float:
	var wanted: float = 0.0
	var missing: float = 0.0
	for kind: String in kinds:
		var wish: float = target * float(shares[kind]) - float(int(jobs_by_kind.get(kind, 0)))
		if wish > 0.0:
			wish *= boost
			if kinds == KINDS_C:
				wish = _hold_to_limit(kind, wish, float(int(jobs_by_kind.get(kind, 0))))
			if kind_tax.has(kind):
				wish *= _tax_factor(float(kind_tax[kind]), d_cfg)
			wanted += wish
		else:
			missing += wish
		demand_by_kind[kind] = wish
	return wanted if wanted > 0.0 else missing


func _hold_to_limit(key: String, wish: float, used: float) -> float:
	if not limits.has(key) or wish <= 0.0:
		return wish
	var room: float = float(limits[key]) - used
	if room < 1.0:
		held_back.append(key)
	return clampf(room, 0.0, wish)


func _tax_factor(pct: float, d_cfg: Dictionary) -> float:
	var t_div: float = maxf(0.1, float(d_cfg.get("tax_factor_divisor", 10.0)))
	return clampf(float(d_cfg.get("tax_factor_base", 1.4)) - pct / t_div, float(d_cfg.get("tax_factor_min", 0.2)), float(d_cfg.get("tax_factor_max", 1.4)))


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

	var p_workers: float
	if aging != null:
		p_workers = float(worker_total)
	else:
		p_workers = float(pop_total) * workers_ratio
	var base_r: float = float(jobs_c + jobs_i + landmark_jobs) * r_job_ratio * (1.0 - float(staying_away.get("homes", 0.0))) - p_workers + r_base_growth
	base_r -= float(stranded_workers) * r_job_ratio
	if worker_shortage > 0:
		base_r += float(worker_shortage) * 0.4
	held_back.clear()
	base_r *= mod_r if base_r > 0.0 else 1.0
	base_r = _hold_to_limit("homes", base_r, float(pop_total))
	var kind_shares: Dictionary = _kind_shares()
	var base_c: float = _split_kinds(KINDS_C, (float(pop_total) * c_pop_ratio + tourist_commerce) * (1.0 - float(staying_away.get("shops", 0.0))), mod_c, kind_shares, d_cfg)
	var base_i: float = _split_kinds(KINDS_I, (float(pop_total) * i_pop_ratio + i_export) * (1.0 - float(staying_away.get("industry", 0.0))), mod_i, kind_shares, d_cfg)
	if (jobs_c + jobs_i) > 0 and worker_shortage > 0:
		var shortage_drag: float = clampf(1.0 - float(worker_shortage) / float(maxi(1, jobs_c + jobs_i)) * 0.5, 0.4, 1.0)
		base_c *= shortage_drag
		base_i *= shortage_drag
	if base_i > 0.0:
		var room_i: float = _hold_to_limit("industry", base_i, float(jobs_i))
		for kind: String in KINDS_I:
			if float(demand_by_kind[kind]) > 0.0:
				demand_by_kind[kind] = float(demand_by_kind[kind]) * room_i / base_i
		base_i = room_i
	# With our own steel, plastics and fuel in stock, factories fill more jobs: the bonus stays in the city instead of going
	# out to pay for imports.
	if base_i > 0.0 and industry_supply_bonus > 0.0:
		base_i *= 1.0 + industry_supply_bonus

	var shares: Array[float] = _tier_shares()
	raw_r = _apply_tiers(Zones.Category.RESIDENTIAL, base_r, shares, d_cfg)
	raw_c = _apply_tiers(Zones.Category.COMMERCIAL, base_c, shares, d_cfg)
	raw_i = _apply_tiers(Zones.Category.INDUSTRIAL, base_i, shares, d_cfg)

	# A full bar means "one more large district is welcome", so in a metropolis the bars don't sink to nothing while thousands of jobs
	# are still missing.
	var norm: float = 30.0 + minf(float(pop_total), 20000.0) * 0.20 + maxf(0.0, float(pop_total) - 20000.0) * 0.04
	bar_r = clampf(raw_r / norm, -1.0, 1.0)
	bar_c = clampf(raw_c / norm, -1.0, 1.0)
	bar_i = clampf(raw_i / norm, -1.0, 1.0)
	if force_high:
		_force_high_demand()


func _force_high_demand() -> void:
	raw_r = maxf(raw_r, 300.0)
	raw_c = maxf(raw_c, 300.0)
	raw_i = maxf(raw_i, 300.0)
	bar_r = 1.0
	bar_c = 1.0
	bar_i = 1.0
	for cat: int in [Zones.Category.RESIDENTIAL, Zones.Category.COMMERCIAL, Zones.Category.INDUSTRIAL]:
		demand_by_cat_tier[cat] = [300.0, 300.0, 300.0]
	for kind: String in KINDS_C + KINDS_I:
		demand_by_kind[kind] = maxf(float(demand_by_kind.get(kind, 0.0)), 300.0)
	held_back.clear()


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
	var share_sum: float = shares[0] + shares[1] + shares[2]
	var tier_arr: Array = demand_by_cat_tier[cat] as Array
	var sum_val: float = 0.0
	for i: int in range(3):
		var factor: float = _tax_factor(get_tax_rate(cat, i + 1), d_cfg)
		var val: float = base_demand * (shares[i] / share_sum) * factor if base_demand > 0.0 else base_demand * (shares[i] / share_sum)
		tier_arr[i] = val
		sum_val += val
	return sum_val
