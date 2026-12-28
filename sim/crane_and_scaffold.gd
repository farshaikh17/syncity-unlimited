class_name CraneAndScaffold
extends RefCounted

# GDScript not run in Godot
# Syncity Unlimited - Worker H Job 8: CraneAndScaffold
# Deterministic demolition & construction phase schedules + city-wide active site caps.

const TILE_SIZE_M: float = 8.0
const DAYS_PER_MONTH: int = 30
const MAX_HEIGHT_M: float = 300.0
const MAX_FOOTPRINT_TILES: int = 64
const MAX_CITY_POP: int = 2000000

const TOWER_CRANE_MIN_HEIGHT_M: float = 18.0
const DUAL_CRANE_MIN_HEIGHT_M: float = 90.0
const DUAL_CRANE_MIN_FOOTPRINT: int = 9
const MOBILE_CRANE_MIN_HEIGHT_M: float = 9.0
const CRANE_CLEARANCE_ABOVE_M: float = 12.0

const HOARDING_BASE_DAYS: float = 3.0
const SITE_PREP_BASE_DAYS: float = 2.5
const DEMO_BASE_DAYS: float = 4.0
const DEMO_DAYS_PER_10M: float = 1.8
const CLEARING_BASE_DAYS: float = 3.0
const FOUNDATION_BASE_DAYS: float = 5.0
const FOUNDATION_DAYS_PER_10M: float = 1.4
const FRAME_BASE_DAYS: float = 8.0
const FRAME_DAYS_PER_10M: float = 4.2
const FACADE_BASE_DAYS: float = 6.0
const FACADE_DAYS_PER_10M: float = 2.6
const FITOUT_BASE_DAYS: float = 5.0
const FITOUT_DAYS_PER_10M: float = 1.2

const KIND_TIME_MULT: Dictionary = {
	"homes": 1.0,
	"shops": 0.92,
	"offices": 1.12,
	"industry": 0.78,
	"service": 1.08,
}
const WEALTH_TIME_MULT: Array[float] = [0.92, 1.0, 1.12]
const DURATION_JITTER_PCT: float = 0.12

const MIN_ACTIVE_SITES_WHEN_DEMAND: int = 3
const MAX_CITY_SITES_HARD_CAP: int = 140
const MAX_TOWER_CRANES_CAP: int = 48
const TOWER_CRANE_SHARE_OF_SITES: float = 0.42
const MAX_CONCURRENT_PLOT_SHARE: float = 0.06
const POP_SITE_SCALE_COEFF: float = 0.145
const POP_SITE_EXPONENT: float = 0.52
const MASK32: int = 0xFFFFFFFF


static func det_hash(a: int, b: int, c: int, seed_val: int) -> int:
	var x: int = (seed_val & MASK32) ^ 0x9E3779B9
	x = ((x ^ (a & MASK32)) * 0x85EBCA6B) & MASK32
	x = ((x ^ (x >> 13)) ^ (b & MASK32)) & MASK32
	x = (x * 0xC2B2AE35) & MASK32
	x = ((x ^ (x >> 16)) ^ (c & MASK32)) & MASK32
	x = ((x ^ (x >> 15)) * 0x2C1B3C6D) & MASK32
	x = (x ^ (x >> 12)) & MASK32
	return x


static func hash_unit(a: int, b: int, c: int, seed_val: int) -> float:
	return float(det_hash(a, b, c, seed_val) & 0xFFFFFF) / 16777216.0


static func _clean_height(h: float) -> float:
	if not is_finite(h) or h <= 0.0:
		return 0.0
	return minf(h, MAX_HEIGHT_M)


static func _crane_for_height(new_h: float, footprint_tiles: int) -> String:
	if new_h >= DUAL_CRANE_MIN_HEIGHT_M and footprint_tiles >= DUAL_CRANE_MIN_FOOTPRINT:
		return "dual_tower"
	if new_h >= TOWER_CRANE_MIN_HEIGHT_M:
		return "tower"
	if new_h >= MOBILE_CRANE_MIN_HEIGHT_M:
		return "mobile"
	return "none"


static func compute_site_schedule(
	plot_id: int,
	old_height_m: float,
	new_height_m: float,
	footprint_tiles: int,
	kind: String,
	wealth: int,
	seed_val: int = 0
) -> Dictionary:
	var nh: float = _clean_height(new_height_m)
	var oh: float = _clean_height(old_height_m)
	if nh <= 0.0 or footprint_tiles <= 0 or not KIND_TIME_MULT.has(kind):
		return {
			"valid": false,
			"is_redevelopment": false,
			"total_days": 0,
			"total_months": 0.0,
			"crane_type": "none",
			"crane_height_m": 0.0,
			"old_height_m": 0.0,
			"new_height_m": 0.0,
			"phases": [],
		}

	var fp: int = mini(footprint_tiles, MAX_FOOTPRINT_TILES)
	var wlth: int = clampi(wealth, 0, 2)
	var fp_mult: float = 1.0 + 0.18 * sqrt(float(maxi(0, fp - 1)))
	var speed_mult: float = float(KIND_TIME_MULT[kind]) * WEALTH_TIME_MULT[wlth] * fp_mult
	var jitter: float = 1.0 + (hash_unit(plot_id, fp, wlth, seed_val) * 2.0 - 1.0) * DURATION_JITTER_PCT
	var scale: float = speed_mult * jitter

	var crane_type: String = _crane_for_height(nh, fp)
	var crane_height_m: float = 0.0
	if crane_type == "tower" or crane_type == "dual_tower":
		crane_height_m = snappedf(nh + CRANE_CLEARANCE_ABOVE_M, 0.1)
	elif crane_type == "mobile":
		crane_height_m = snappedf(nh + 4.0, 0.1)
	var is_redev: bool = oh > 0.0

	var raw_phases: Array[Dictionary] = []
	if is_redev:
		var hoard_d: int = maxi(2, int(roundf((HOARDING_BASE_DAYS + 0.03 * oh) * jitter)))
		var demo_d: int = maxi(3, int(roundf((DEMO_BASE_DAYS + (oh / 10.0) * DEMO_DAYS_PER_10M) * fp_mult * jitter)))
		var clear_d: int = maxi(2, int(roundf((CLEARING_BASE_DAYS + 0.05 * oh) * fp_mult * jitter)))
		raw_phases.append({"name": "hoarding", "duration_days": hoard_d, "has_fence": true, "has_excavator": false, "has_scaffolding": oh >= 16.0, "crane_type": "none"})
		raw_phases.append({"name": "demolition", "duration_days": demo_d, "has_fence": true, "has_excavator": true, "has_scaffolding": oh >= 18.0, "crane_type": "mobile" if oh >= 20.0 else "none"})
		raw_phases.append({"name": "clearing", "duration_days": clear_d, "has_fence": true, "has_excavator": true, "has_scaffolding": false, "crane_type": "none"})
	else:
		var prep_d: int = maxi(2, int(roundf(SITE_PREP_BASE_DAYS * fp_mult * jitter)))
		raw_phases.append({"name": "site_prep", "duration_days": prep_d, "has_fence": true, "has_excavator": true, "has_scaffolding": false, "crane_type": "none"})

	var found_d: int = maxi(3, int(roundf((FOUNDATION_BASE_DAYS + (nh / 10.0) * FOUNDATION_DAYS_PER_10M) * scale * 0.75)))
	var frame_d: int = maxi(5, int(roundf((FRAME_BASE_DAYS + (nh / 10.0) * FRAME_DAYS_PER_10M) * scale)))
	var facade_d: int = maxi(4, int(roundf((FACADE_BASE_DAYS + (nh / 10.0) * FACADE_DAYS_PER_10M) * scale)))
	var fitout_d: int = maxi(4, int(roundf((FITOUT_BASE_DAYS + (nh / 10.0) * FITOUT_DAYS_PER_10M) * scale * 0.85)))

	raw_phases.append({"name": "foundation", "duration_days": found_d, "has_fence": true, "has_excavator": true, "has_scaffolding": false, "crane_type": "mobile" if crane_type != "none" else "none"})
	raw_phases.append({"name": "frame_and_crane", "duration_days": frame_d, "has_fence": true, "has_excavator": false, "has_scaffolding": true, "crane_type": crane_type})
	raw_phases.append({"name": "facade_and_scaffold", "duration_days": facade_d, "has_fence": true, "has_excavator": false, "has_scaffolding": true, "crane_type": crane_type})
	raw_phases.append({"name": "fitout_and_finish", "duration_days": fitout_d, "has_fence": true, "has_excavator": false, "has_scaffolding": false, "crane_type": "none"})

	var phases: Array[Dictionary] = []
	var day_cursor: int = 0
	for p: Dictionary in raw_phases:
		var dur: int = int(p["duration_days"])
		var p_out: Dictionary = p.duplicate()
		p_out["start_day"] = day_cursor
		p_out["end_day"] = day_cursor + dur
		day_cursor += dur
		phases.append(p_out)

	return {
		"valid": true,
		"is_redevelopment": is_redev,
		"total_days": day_cursor,
		"total_months": snappedf(float(day_cursor) / float(DAYS_PER_MONTH), 0.01),
		"crane_type": crane_type,
		"crane_height_m": crane_height_m,
		"old_height_m": snappedf(oh, 0.1),
		"new_height_m": snappedf(nh, 0.1),
		"phases": phases,
	}


static func evaluate_site_at_day(schedule: Dictionary, elapsed_day: float) -> Dictionary:
	if not bool(schedule.get("valid", false)):
		return {"phase": "invalid", "phase_progress": 0.0, "overall_progress": 0.0, "is_complete": false, "visible_height_m": 0.0, "crane_type": "none", "has_scaffolding": false}

	var total_days: int = int(schedule["total_days"])
	var old_h: float = float(schedule["old_height_m"])
	var new_h: float = float(schedule["new_height_m"])
	var phases: Array = schedule["phases"]

	var day: float = 0.0 if (not is_finite(elapsed_day) or elapsed_day < 0.0) else elapsed_day
	if day >= float(total_days):
		return {
			"phase": "complete",
			"phase_progress": 1.0,
			"overall_progress": 1.0,
			"is_complete": true,
			"visible_height_m": new_h,
			"crane_type": "none",
			"has_scaffolding": false,
		}

	var active: Dictionary = phases[phases.size() - 1]
	for p: Dictionary in phases:
		if day < float(p["end_day"]):
			active = p
			break

	var st: float = float(active["start_day"])
	var dur: float = maxf(1.0, float(active["duration_days"]))
	var p_prog: float = clampf((day - st) / dur, 0.0, 1.0)
	var o_prog: float = clampf(day / float(maxi(1, total_days)), 0.0, 1.0)
	var name: String = String(active["name"])

	var vis_h: float = new_h
	if name == "hoarding":
		vis_h = old_h
	elif name == "demolition":
		vis_h = old_h * (1.0 - p_prog)
	elif name == "clearing" or name == "site_prep" or name == "foundation":
		vis_h = 0.0
	elif name == "frame_and_crane":
		vis_h = new_h * (0.12 + 0.88 * p_prog)

	return {
		"phase": name,
		"phase_progress": snappedf(p_prog, 0.001),
		"overall_progress": snappedf(o_prog, 0.001),
		"is_complete": false,
		"visible_height_m": snappedf(vis_h, 0.01),
		"crane_type": String(active["crane_type"]),
		"has_scaffolding": bool(active["has_scaffolding"]),
	}


static func compute_max_active_sites(
	city_population: int,
	zoned_demand_01: float,
	active_plots_total: int,
	budget_health_01: float = 1.0
) -> Dictionary:
	var pop: int = clampi(city_population, 0, MAX_CITY_POP)
	var plots: int = maxi(0, active_plots_total)
	var dem: float = 0.0 if not is_finite(zoned_demand_01) else clampf(zoned_demand_01, 0.0, 1.0)
	var bud: float = 0.0 if not is_finite(budget_health_01) else clampf(budget_health_01, 0.0, 1.0)

	if plots == 0 or dem <= 0.01:
		return {"max_active_sites": 0, "max_tower_cranes": 0, "monthly_new_starts_cap": 0}

	var base_sites: float = POP_SITE_SCALE_COEFF * pow(float(maxi(100, pop)), POP_SITE_EXPONENT)
	var demand_mult: float = 0.45 + 0.85 * dem
	var health_mult: float = 0.65 + 0.35 * bud
	var raw_sites: int = int(roundf(base_sites * demand_mult * health_mult))

	var plot_cap: int = maxi(MIN_ACTIVE_SITES_WHEN_DEMAND, int(floorf(float(plots) * MAX_CONCURRENT_PLOT_SHARE)))
	var max_sites: int = maxi(1, mini(MAX_CITY_SITES_HARD_CAP, mini(plots, mini(plot_cap, maxi(MIN_ACTIVE_SITES_WHEN_DEMAND, raw_sites)))))
	var max_cranes: int = mini(MAX_TOWER_CRANES_CAP, maxi(0, int(roundf(float(max_sites) * TOWER_CRANE_SHARE_OF_SITES))))
	if pop < 5000:
		max_cranes = mini(max_cranes, 2)
	var monthly_starts: int = maxi(1, int(roundf(float(max_sites) * 0.45)))

	return {
		"max_active_sites": max_sites,
		"max_tower_cranes": max_cranes,
		"monthly_new_starts_cap": monthly_starts,
	}


static func can_start_new_site(
	current_active_sites: int,
	current_tower_cranes: int,
	needs_tower_crane: bool,
	limits: Dictionary
) -> bool:
	var cur_s: int = maxi(0, current_active_sites)
	var cur_c: int = maxi(0, current_tower_cranes)
	if cur_s >= int(limits.get("max_active_sites", 0)):
		return false
	if needs_tower_crane and cur_c >= int(limits.get("max_tower_cranes", 0)):
		return false
	return true
