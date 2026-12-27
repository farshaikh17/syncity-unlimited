# I9. CrimeModel — Syncity Unlimited (Worker I)
# GDScript not run in Godot.
# Plain deterministic logic: extends RefCounted, no scenes, nodes, or files.

class_name CrimeModel
extends RefCounted

const SCORE_MIN: float = 0.0
const SCORE_MAX: float = 100.0
const MAX_POP_CAP: int = 2000000

const BASE_CRIME_FLOOR: float = 4.0
const UNEMPLOYMENT_WEIGHT: float = 0.85
const POVERTY_WEIGHT: float = 0.22
const LOW_SCHOOLS_WEIGHT: float = 0.28
const EMPTY_BUILDING_WEIGHT: float = 0.65

const MAX_POLICE_SUPPRESSION_FRAC: float = 0.55
const POLICE_COVER_HALF_SAT: float = 45.0
const PATROL_PER_10K_HALF_SAT: float = 6.0
const POLICE_COVER_SHARE: float = 0.62
const PATROL_SHARE: float = 0.38

const INCIDENTS_PER_1000_AT_MAX: float = 18.0
const ARREST_RATE_MIN: float = 0.10
const ARREST_RATE_MAX: float = 0.65
const PRISON_DETERRENCE_MAX: float = 0.08
const OVERFLOW_CRIME_PENALTY_MAX: float = 18.0
const MONTHLY_RELEASE_FRAC: float = 0.08
const RECIDIVISM_BASE: float = 0.32
const RECIDIVISM_SCHOOL_REDUCTION: float = 0.16
const RECIDIVISM_JOB_REDUCTION: float = 0.14
const CRIME_SMOOTHING_ALPHA: float = 0.30
const POLICE_MONTHLY_COST_PER_PATROL: float = 450.0
const PRISON_MONTHLY_COST_PER_CELL: float = 12.0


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


static func compute_root_pressure(
	unemployment_pct: float,
	wealth: float,
	schools: float,
	empty_building_pct: float
) -> float:
	var unemp: float = _clamp_f(unemployment_pct, SCORE_MIN, SCORE_MAX)
	var w: float = _clamp_f(wealth, SCORE_MIN, SCORE_MAX)
	var sc: float = _clamp_f(schools, SCORE_MIN, SCORE_MAX)
	var emp: float = _clamp_f(empty_building_pct, SCORE_MIN, SCORE_MAX)

	var pressure: float = (
		BASE_CRIME_FLOOR
		+ unemp * UNEMPLOYMENT_WEIGHT
		+ (SCORE_MAX - w) * POVERTY_WEIGHT
		+ (SCORE_MAX - sc) * LOW_SCHOOLS_WEIGHT
		+ emp * EMPTY_BUILDING_WEIGHT
	)
	return snappedf(_clamp_f(pressure, SCORE_MIN, SCORE_MAX), 0.0001)


static func compute_police_suppression(
	police_cover: float,
	patrol_cars: int,
	population: int
) -> float:
	var cov: float = _clamp_f(police_cover, SCORE_MIN, SCORE_MAX)
	var cars: int = maxi(0, patrol_cars)
	var pop: int = maxi(0, population)

	var cov_eff: float = cov / (cov + POLICE_COVER_HALF_SAT) if cov > 0.0 else 0.0
	var patrols_per_10k: float = (float(cars) * 10000.0) / float(maxi(1000, pop))
	var patrol_eff: float = patrols_per_10k / (patrols_per_10k + PATROL_PER_10K_HALF_SAT) if patrols_per_10k > 0.0 else 0.0

	var combined: float = POLICE_COVER_SHARE * cov_eff + PATROL_SHARE * patrol_eff
	var suppression: float = _clamp_f(combined * MAX_POLICE_SUPPRESSION_FRAC, 0.0, MAX_POLICE_SUPPRESSION_FRAC)
	return snappedf(suppression, 0.0001)


static func advice_for_district(
	crime_rate: float,
	unemployment_pct: float,
	schools: float,
	empty_building_pct: float,
	police_cover: float,
	prison_overflow_ratio: float
) -> String:
	if crime_rate < 15.0:
		return "Crime is low; keep jobs, schools, and patrols steady."
	if prison_overflow_ratio > 0.15:
		return "Prisons are overcrowded and releasing offenders early; expand prison space or cut root crime."
	if police_cover >= 70.0:
		var roots: PackedStringArray = PackedStringArray()
		if unemployment_pct >= 12.0:
			roots.append("create more jobs")
		if schools <= 55.0:
			roots.append("improve schools")
		if empty_building_pct >= 12.0:
			roots.append("clear or refill empty buildings")
		if roots.is_empty():
			roots.append("raise local wealth and education")
		return "More police alone will not solve crime here; " + ", ".join(roots) + "."
	return "Add police patrol coverage while addressing unemployment, schools, and empty buildings."


static func step_city(
	districts: Array,
	prison_capacity: int,
	current_inmates: int
) -> Dictionary:
	var cap: int = _clamp_i(prison_capacity, 0, MAX_POP_CAP)
	var inmates: int = _clamp_i(current_inmates, 0, MAX_POP_CAP)

	if districts.is_empty():
		return {
			"districts": [],
			"city_crime_avg": 0.0,
			"total_incidents": 0,
			"total_arrests": 0,
			"prison_capacity": cap,
			"inmates_end": inmates,
			"prison_overflow_ratio": 0.0,
			"released_inmates": 0,
			"monthly_security_cost": snappedf(float(cap) * PRISON_MONTHLY_COST_PER_CELL, 0.01),
		}

	var overflow_ratio: float = 0.0
	if cap <= 0:
		overflow_ratio = 1.0 if inmates > 0 else 0.0
	else:
		overflow_ratio = maxf(0.0, float(inmates - cap) / float(cap))
	var overflow_penalty: float = minf(OVERFLOW_CRIME_PENALTY_MAX, overflow_ratio * 22.0)

	var out_districts: Array = []
	var total_pop: int = 0
	var weighted_crime_sum: float = 0.0
	var total_incidents: int = 0
	var total_arrests: int = 0
	var total_patrols: int = 0
	var weighted_schools_sum: float = 0.0
	var weighted_unemp_sum: float = 0.0

	for idx: int in range(districts.size()):
		var raw: Dictionary = districts[idx]
		var d_id: String = str(raw.get("id", "d_" + str(idx)))
		var name_str: String = str(raw.get("name", d_id))
		var pop: int = _clamp_i(int(raw.get("population", 0)), 0, MAX_POP_CAP)
		var unemp: float = _clamp_f(float(raw.get("unemployment_pct", 8.0)), SCORE_MIN, SCORE_MAX)
		var wealth: float = _clamp_f(float(raw.get("wealth", 50.0)), SCORE_MIN, SCORE_MAX)
		var schools: float = _clamp_f(float(raw.get("schools", 50.0)), SCORE_MIN, SCORE_MAX)
		var empty_pct: float = _clamp_f(float(raw.get("empty_building_pct", 5.0)), SCORE_MIN, SCORE_MAX)
		var police_cov: float = _clamp_f(float(raw.get("police_cover", 40.0)), SCORE_MIN, SCORE_MAX)
		var patrols: int = _clamp_i(int(raw.get("patrol_cars", 0)), 0, 100000)
		var prev_crime: float = _clamp_f(float(raw.get("crime", 20.0)), SCORE_MIN, SCORE_MAX)

		var root_p: float = compute_root_pressure(unemp, wealth, schools, empty_pct)
		var supp: float = compute_police_suppression(police_cov, patrols, pop)

		var prison_deter: float = 0.0
		if cap > 0 and overflow_ratio == 0.0 and police_cov > 0.0:
			prison_deter = PRISON_DETERRENCE_MAX * (police_cov / 100.0)

		var effective_supp: float = minf(MAX_POLICE_SUPPRESSION_FRAC + PRISON_DETERRENCE_MAX, supp + prison_deter)
		var target_crime: float = _clamp_f(root_p * (1.0 - effective_supp) + overflow_penalty, SCORE_MIN, SCORE_MAX)
		var new_crime: float = _clamp_f(
			prev_crime + (target_crime - prev_crime) * CRIME_SMOOTHING_ALPHA,
			SCORE_MIN,
			SCORE_MAX
		)

		var incidents: int = int(round((float(pop) / 1000.0) * (new_crime / 100.0) * INCIDENTS_PER_1000_AT_MAX))
		var patrols_per_10k: float = (float(patrols) * 10000.0) / float(maxi(1000, pop))
		var arrest_rate: float = _clamp_f(
			ARREST_RATE_MIN + (police_cov / 100.0) * 0.30 + (patrols_per_10k / (patrols_per_10k + 8.0)) * 0.25,
			ARREST_RATE_MIN,
			ARREST_RATE_MAX
		)
		if overflow_ratio > 0.0:
			arrest_rate *= maxf(0.35, 1.0 - overflow_ratio * 0.5)
		var arrests: int = int(round(float(incidents) * arrest_rate)) if incidents > 0 else 0

		var advice: String = advice_for_district(
			new_crime, unemp, schools, empty_pct, police_cov, overflow_ratio
		)

		total_pop += pop
		weighted_crime_sum += new_crime * float(pop)
		weighted_schools_sum += schools * float(pop)
		weighted_unemp_sum += unemp * float(pop)
		total_incidents += incidents
		total_arrests += arrests
		total_patrols += patrols

		out_districts.append({
			"id": d_id,
			"name": name_str,
			"population": pop,
			"unemployment_pct": unemp,
			"wealth": wealth,
			"schools": schools,
			"empty_building_pct": empty_pct,
			"police_cover": police_cov,
			"patrol_cars": patrols,
			"root_pressure": root_p,
			"police_suppression": supp,
			"crime": snappedf(new_crime, 0.01),
			"target_crime": snappedf(target_crime, 0.01),
			"incidents": incidents,
			"arrests": arrests,
			"advice": advice,
		})

	var avg_schools: float = weighted_schools_sum / float(total_pop) if total_pop > 0 else 50.0
	var avg_unemp: float = weighted_unemp_sum / float(total_pop) if total_pop > 0 else 10.0
	var recidivism_rate: float = _clamp_f(
		RECIDIVISM_BASE
		- (avg_schools / 100.0) * RECIDIVISM_SCHOOL_REDUCTION
		- ((100.0 - avg_unemp) / 100.0) * RECIDIVISM_JOB_REDUCTION,
		0.05,
		0.55
	)
	var released: int = int(round(float(inmates) * MONTHLY_RELEASE_FRAC))
	var reoffenders: int = int(round(float(released) * recidivism_rate))
	var max_hold: int = int(round(float(cap) * 1.5)) if cap > 0 else 0
	var new_inmates: int = _clamp_i(inmates - released + total_arrests + reoffenders, 0, max_hold)
	var end_overflow: float = 0.0
	if cap > 0:
		end_overflow = maxf(0.0, float(new_inmates - cap) / float(cap))
	elif new_inmates > 0:
		end_overflow = 1.0

	var city_crime_avg: float = snappedf(weighted_crime_sum / float(total_pop), 0.01) if total_pop > 0 else 0.0
	var security_cost: float = snappedf(
		float(total_patrols) * POLICE_MONTHLY_COST_PER_PATROL + float(cap) * PRISON_MONTHLY_COST_PER_CELL,
		0.01
	)

	return {
		"districts": out_districts,
		"city_crime_avg": city_crime_avg,
		"total_incidents": total_incidents,
		"total_arrests": total_arrests,
		"prison_capacity": cap,
		"inmates_end": new_inmates,
		"prison_overflow_ratio": snappedf(end_overflow, 0.0001),
		"released_inmates": released,
		"recidivism_rate": snappedf(recidivism_rate, 0.0001),
		"monthly_security_cost": security_cost,
	}


static func simulate_months(
	districts: Array,
	prison_capacity: int,
	initial_inmates: int,
	months: int
) -> Array:
	var steps: int = _clamp_i(months, 0, 600)
	var cur_d: Array = []
	for item: Dictionary in districts:
		cur_d.append(item.duplicate(true))
	var cur_inmates: int = maxi(0, initial_inmates)
	var hist: Array = []
	for _m: int in range(steps):
		var res: Dictionary = step_city(cur_d, prison_capacity, cur_inmates)
		hist.append(res)
		cur_d = res["districts"]
		cur_inmates = int(res["inmates_end"])
	return hist
