# I10. SchoolYears — Syncity Unlimited (Worker I)
# GDScript not run in Godot.
# Plain deterministic logic: extends RefCounted, no scenes, nodes, or files.

class_name SchoolYears
extends RefCounted

const EDU_MIN: float = 0.0
const EDU_MAX: float = 200.0
const MAX_POP_CAP: int = 2000000
const MAX_YEARS_SIM: int = 100

const CHILD_SHARE: float = 0.16
const TEEN_SHARE: float = 0.10
const YOUNG_ADULT_SHARE: float = 0.09
const ADULT_GRAD_TURNOVER_PER_YEAR: float = 0.025

const ELEM_TARGET_EDU: float = 65.0
const HIGH_TARGET_EDU: float = 120.0
const COLLEGE_TARGET_EDU: float = 175.0
const LIBRARY_EDU_BONUS: float = 22.0
const FUNDING_EDU_MIN_MULT: float = 0.35
const FUNDING_EDU_MAX_MULT: float = 1.25

const COHORT_BLEND_SPEED_PER_YEAR: float = 0.11
const LIBRARY_BLEND_SPEED_PER_YEAR: float = 0.06
const NATURAL_ATTRITION_DECAY: float = 0.015

const JOB_SHIFT_SPEED_PER_YEAR: float = 0.16
const WORKFORCE_SHARE: float = 0.52

const EDU_DIRTY_FADE_START: float = 35.0
const EDU_DIRTY_FADE_END: float = 125.0
const EDU_MFG_PEAK: float = 95.0
const EDU_HITECH_START: float = 90.0
const EDU_HITECH_FULL: float = 165.0
const EDU_OFFICE_START: float = 60.0
const EDU_OFFICE_FULL: float = 160.0

const BASE_INCOME_MULT: float = 1.0
const INCOME_PER_EDU_POINT: float = 0.0085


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


static func compute_target_education(
	elem_coverage: float,
	high_coverage: float,
	college_coverage: float,
	library_coverage: float,
	funding_pct: float = 100.0
) -> float:
	var ec: float = _clamp_f(elem_coverage, 0.0, 1.0)
	var hc: float = _clamp_f(high_coverage, 0.0, 1.0)
	var cc: float = _clamp_f(college_coverage, 0.0, 1.0)
	var lc: float = _clamp_f(library_coverage, 0.0, 1.0)
	var fund_ratio: float = _clamp_f(funding_pct / 100.0, 0.0, 1.5)
	var fund_mult: float = FUNDING_EDU_MIN_MULT + (FUNDING_EDU_MAX_MULT - FUNDING_EDU_MIN_MULT) * _clamp_f(fund_ratio / 1.25, 0.0, 1.0)

	if ec == 0.0 and hc == 0.0 and cc == 0.0 and lc == 0.0:
		return 0.0

	var eff_elem: float = ec
	var eff_high: float = hc * (0.25 + 0.75 * eff_elem)
	var eff_college: float = cc * (0.15 + 0.85 * eff_high)

	var base_target: float = (
		eff_elem * ELEM_TARGET_EDU
		+ eff_high * (HIGH_TARGET_EDU - ELEM_TARGET_EDU)
		+ eff_college * (COLLEGE_TARGET_EDU - HIGH_TARGET_EDU)
	)
	var lib_bonus: float = lc * LIBRARY_EDU_BONUS
	var target: float = (base_target + lib_bonus) * fund_mult
	return snappedf(_clamp_f(target, EDU_MIN, EDU_MAX), 0.001)


static func compute_target_job_mix(education_eq: float) -> Dictionary:
	var edu: float = _clamp_f(education_eq, EDU_MIN, EDU_MAX)

	var dirty_w: float = 0.04
	if edu <= EDU_DIRTY_FADE_START:
		dirty_w = 0.70
	elif edu < EDU_DIRTY_FADE_END:
		var t: float = (edu - EDU_DIRTY_FADE_START) / (EDU_DIRTY_FADE_END - EDU_DIRTY_FADE_START)
		dirty_w = 0.70 * (1.0 - t) + 0.04 * t

	var dist_mfg: float = absf(edu - EDU_MFG_PEAK)
	var mfg_w: float = maxf(0.10, 0.42 - (dist_mfg / 110.0) * 0.30)

	var ht_w: float = 0.36
	if edu <= EDU_HITECH_START:
		ht_w = 0.02
	elif edu < EDU_HITECH_FULL:
		var t_ht: float = (edu - EDU_HITECH_START) / (EDU_HITECH_FULL - EDU_HITECH_START)
		ht_w = 0.02 + 0.34 * t_ht

	var off_w: float = 0.48
	if edu <= EDU_OFFICE_START:
		off_w = 0.12
	elif edu < EDU_OFFICE_FULL:
		var t_off: float = (edu - EDU_OFFICE_START) / (EDU_OFFICE_FULL - EDU_OFFICE_START)
		off_w = 0.12 + 0.36 * t_off

	var total_w: float = dirty_w + mfg_w + ht_w + off_w
	return {
		"dirty": dirty_w / total_w,
		"manufacturing": mfg_w / total_w,
		"high_tech": ht_w / total_w,
		"offices": off_w / total_w,
	}


static func stage_label(education_eq: float) -> String:
	var edu: float = _clamp_f(education_eq, EDU_MIN, EDU_MAX)
	if edu < 40.0:
		return "Low schooling — mostly dirty industry and basic labor"
	if edu < 85.0:
		return "Basic schooling — steady manufacturing and growing local shops"
	if edu < 130.0:
		return "Well-schooled — expanding offices and early high-tech jobs"
	return "Highly educated — strong high-tech and skilled office economy"


static func step_year(state: Dictionary) -> Dictionary:
	var pop: int = _clamp_i(int(state.get("population", 0)), 0, MAX_POP_CAP)
	var edu: float = _clamp_f(float(state.get("education_eq", 20.0)), EDU_MIN, EDU_MAX)
	var elem_cov: float = _clamp_f(float(state.get("elem_coverage", 0.0)), 0.0, 1.0)
	var high_cov: float = _clamp_f(float(state.get("high_coverage", 0.0)), 0.0, 1.0)
	var col_cov: float = _clamp_f(float(state.get("college_coverage", 0.0)), 0.0, 1.0)
	var lib_cov: float = _clamp_f(float(state.get("library_coverage", 0.0)), 0.0, 1.0)
	var funding_pct: float = _clamp_f(float(state.get("funding_pct", 100.0)), 0.0, 150.0)
	var year_idx: int = maxi(0, int(state.get("year", 0))) + 1

	var target_edu: float = compute_target_education(elem_cov, high_cov, col_cov, lib_cov, funding_pct)

	var new_edu: float = edu
	if funding_pct <= 0.0 or (elem_cov == 0.0 and high_cov == 0.0 and col_cov == 0.0 and lib_cov == 0.0):
		new_edu = maxf(EDU_MIN, edu * (1.0 - NATURAL_ATTRITION_DECAY - ADULT_GRAD_TURNOVER_PER_YEAR))
	else:
		var blend_rate: float = COHORT_BLEND_SPEED_PER_YEAR
		if lib_cov > 0.0:
			blend_rate += LIBRARY_BLEND_SPEED_PER_YEAR * lib_cov
		new_edu = _clamp_f(edu + (target_edu - edu) * blend_rate, EDU_MIN, EDU_MAX)

	var prev_shares: Dictionary = state.get("job_shares", {})
	var t_shares: Dictionary = compute_target_job_mix(new_edu)
	var new_shares: Dictionary = {}

	if prev_shares.is_empty():
		new_shares = t_shares.duplicate()
	else:
		var raw_s: Dictionary = {}
		var s_sum: float = 0.0
		var keys: Array[String] = ["dirty", "manufacturing", "high_tech", "offices"]
		for k: String in keys:
			var pv: float = maxf(0.0, float(prev_shares.get(k, t_shares[k])))
			var nv: float = pv + (float(t_shares[k]) - pv) * JOB_SHIFT_SPEED_PER_YEAR
			raw_s[k] = nv
			s_sum += nv
		if s_sum > 0.0:
			for k: String in keys:
				new_shares[k] = float(raw_s[k]) / s_sum
		else:
			new_shares = t_shares.duplicate()

	var total_jobs: int = int(round(float(pop) * WORKFORCE_SHARE))
	var jobs_dirty: int = int(round(float(total_jobs) * float(new_shares["dirty"])))
	var jobs_mfg: int = int(round(float(total_jobs) * float(new_shares["manufacturing"])))
	var jobs_ht: int = int(round(float(total_jobs) * float(new_shares["high_tech"])))
	var jobs_off: int = maxi(0, total_jobs - jobs_dirty - jobs_mfg - jobs_ht)
	var income_mult: float = snappedf(BASE_INCOME_MULT + new_edu * INCOME_PER_EDU_POINT, 0.0001)

	return {
		"year": year_idx,
		"population": pop,
		"education_eq": snappedf(new_edu, 0.01),
		"target_edu_eq": snappedf(target_edu, 0.01),
		"elem_coverage": elem_cov,
		"high_coverage": high_cov,
		"college_coverage": col_cov,
		"library_coverage": lib_cov,
		"funding_pct": funding_pct,
		"job_shares": {
			"dirty": snappedf(float(new_shares["dirty"]), 0.0001),
			"manufacturing": snappedf(float(new_shares["manufacturing"]), 0.0001),
			"high_tech": snappedf(float(new_shares["high_tech"]), 0.0001),
			"offices": snappedf(float(new_shares["offices"]), 0.0001),
		},
		"jobs": {
			"dirty": jobs_dirty,
			"manufacturing": jobs_mfg,
			"high_tech": jobs_ht,
			"offices": jobs_off,
			"total": total_jobs,
		},
		"students_enrolled": int(round(
			float(pop) * (CHILD_SHARE * elem_cov + TEEN_SHARE * high_cov + YOUNG_ADULT_SHARE * col_cov)
		)),
		"wage_multiplier": income_mult,
		"stage": stage_label(new_edu),
	}


static func simulate_years(initial_state: Dictionary, years: int) -> Array:
	var steps: int = _clamp_i(years, 0, MAX_YEARS_SIM)
	var cur: Dictionary = initial_state.duplicate(true)
	var history: Array = []
	for _y: int in range(steps):
		var nxt: Dictionary = step_year(cur)
		history.append(nxt)
		cur = nxt
	return history
