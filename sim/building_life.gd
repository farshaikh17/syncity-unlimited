class_name BuildingLife
extends RefCounted
## The life of a plot: scaffold, finished, worn, rebuilt.

const STAGE_EMPTY: String = "empty"
const STAGE_FOUNDATION: String = "foundation"
const STAGE_SCAFFOLDING: String = "scaffolding"
const STAGE_FINISHED: String = "finished"
const STAGE_WORN: String = "worn"
const STAGE_EMPTY_BUILDING: String = "empty_building"
const STAGE_TORN_DOWN: String = "torn_down"
const STAGE_REBUILT_BIGGER: String = "rebuilt_bigger"

const VALID_STAGES: Array[String] = [
	STAGE_EMPTY,
	STAGE_FOUNDATION,
	STAGE_SCAFFOLDING,
	STAGE_FINISHED,
	STAGE_WORN,
	STAGE_EMPTY_BUILDING,
	STAGE_TORN_DOWN,
	STAGE_REBUILT_BIGGER,
]

const MIN_TIER: int = 1
const MAX_TIER: int = 4
const MIN_WEALTH: int = 1
const MAX_WEALTH: int = 3
const CRANE_MIN_TIER: int = 2

# Designer-tunable base stage durations (months)
const BASE_EMPTY_MONTHS: int = 2
const BASE_FOUNDATION_MONTHS: int = 2
const BASE_SCAFFOLDING_MONTHS: int = 3
const BASE_FINISHED_MONTHS: int = 84
const BASE_WORN_MONTHS: int = 24
const BASE_EMPTY_BUILDING_MONTHS: int = 18
const BASE_TORN_DOWN_MONTHS: int = 2
const BASE_REBUILT_BIGGER_MONTHS: int = 4
const WEALTH_FINISHED_BONUS_MONTHS: int = 12

# Designer-tunable tier height ranges in metres: tier -> [min_m, max_m]
const TIER_HEIGHT_RANGES: Dictionary = {
	1: [6.0, 12.0],
	2: [14.0, 28.0],
	3: [32.0, 68.0],
	4: [75.0, 160.0],
}

# Designer-tunable demand thresholds (-1.0 to 1.0)
const BUILD_DEMAND_THRESHOLD: float = 0.05
const ABANDON_DEMAND_THRESHOLD: float = -0.10
const RENOVATE_DEMAND_THRESHOLD: float = 0.15
const REOCCUPY_DEMAND_THRESHOLD: float = 0.20
const REBUILD_DEMAND_THRESHOLD: float = 0.45

const BASE_REPAIR_COST: int = 50

var plot_id: int = 0
var tier: int = MIN_TIER
var wealth: int = 2
var stage: String = STAGE_EMPTY
var months_in_stage: int = 0
var total_age_months: int = 0
var rebuild_count: int = 0
var renovation_count: int = 0
var target_height_m: float = 6.0

func _init(p_plot_id: int = 0, initial_tier: int = MIN_TIER, initial_wealth: int = 2) -> void:
	plot_id = p_plot_id
	tier = clampi(initial_tier, MIN_TIER, MAX_TIER)
	wealth = clampi(initial_wealth, MIN_WEALTH, MAX_WEALTH)
	stage = STAGE_EMPTY
	months_in_stage = 0
	total_age_months = 0
	rebuild_count = 0
	renovation_count = 0
	target_height_m = compute_target_height(plot_id, tier)

static func plot_hash(p_plot_id: int, salt: int) -> int:
	var x: int = ((p_plot_id & 0x7FFFFFFF) ^ ((salt * 2654435761) & 0x7FFFFFFF)) & 0x7FFFFFFF
	x = ((x * 1103515245) + 12345) & 0x7FFFFFFF
	x = (x ^ (x >> 16)) & 0x7FFFFFFF
	return x

static func compute_target_height(p_plot_id: int, p_tier: int) -> float:
	var t: int = clampi(p_tier, MIN_TIER, MAX_TIER)
	var bounds: Array = TIER_HEIGHT_RANGES[t]
	var lo: float = float(bounds[0])
	var hi: float = float(bounds[1])
	var h: int = plot_hash(p_plot_id, 100 + t)
	var frac: float = float(h % 1001) / 1000.0
	return snappedf(lo + (hi - lo) * frac, 0.01)

func stage_duration(stage_name: String, plot_tier: int = -1, plot_wealth: int = -1) -> int:
	var t: int = tier if plot_tier < 0 else clampi(plot_tier, MIN_TIER, MAX_TIER)
	var w: int = wealth if plot_wealth < 0 else clampi(plot_wealth, MIN_WEALTH, MAX_WEALTH)
	var st: String = stage_name if VALID_STAGES.has(stage_name) else STAGE_EMPTY
	var salt: int = VALID_STAGES.find(st) * 17 + t
	var jitter: int = plot_hash(plot_id, salt) % 3

	if st == STAGE_EMPTY:
		return BASE_EMPTY_MONTHS + (jitter % 2)
	if st == STAGE_FOUNDATION:
		return BASE_FOUNDATION_MONTHS + (t - 1) + (jitter % 2)
	if st == STAGE_SCAFFOLDING:
		return BASE_SCAFFOLDING_MONTHS + (t - 1) * 2 + jitter
	if st == STAGE_FINISHED:
		return BASE_FINISHED_MONTHS + (t - 1) * 18 + (w - 1) * WEALTH_FINISHED_BONUS_MONTHS + jitter * 6
	if st == STAGE_WORN:
		return BASE_WORN_MONTHS + (t - 1) * 4 + jitter * 4
	if st == STAGE_EMPTY_BUILDING:
		return BASE_EMPTY_BUILDING_MONTHS + jitter * 3
	if st == STAGE_TORN_DOWN:
		return BASE_TORN_DOWN_MONTHS + (1 if t >= 3 else 0)
	if st == STAGE_REBUILT_BIGGER:
		return BASE_REBUILT_BIGGER_MONTHS + (t - 1) * 2 + jitter
	return 1

func stage_progress() -> float:
	var dur: int = maxi(1, stage_duration(stage, tier, wealth))
	return snappedf(clampf(float(months_in_stage) / float(dur), 0.0, 1.0), 0.0001)

func months_remaining() -> int:
	var dur: int = stage_duration(stage, tier, wealth)
	return maxi(0, dur - months_in_stage)

func current_height_m() -> float:
	var progress: float = stage_progress()
	if stage == STAGE_EMPTY:
		return 0.0
	if stage == STAGE_FOUNDATION:
		return snappedf(target_height_m * 0.05, 0.01)
	if stage == STAGE_SCAFFOLDING or stage == STAGE_REBUILT_BIGGER:
		return snappedf(target_height_m * (0.15 + 0.80 * progress), 0.01)
	if stage == STAGE_FINISHED or stage == STAGE_WORN or stage == STAGE_EMPTY_BUILDING:
		return target_height_m
	if stage == STAGE_TORN_DOWN:
		return snappedf(target_height_m * maxf(0.0, 0.30 * (1.0 - progress)), 0.01)
	return 0.0

func show_scaffolding() -> bool:
	return stage == STAGE_SCAFFOLDING or stage == STAGE_REBUILT_BIGGER

func show_crane() -> bool:
	if stage == STAGE_REBUILT_BIGGER:
		return true
	if stage == STAGE_FOUNDATION or stage == STAGE_SCAFFOLDING or stage == STAGE_TORN_DOWN:
		return tier >= CRANE_MIN_TIER
	return false


func wear() -> float:
	var progress: float = stage_progress()
	if stage == STAGE_EMPTY or stage == STAGE_FOUNDATION or stage == STAGE_SCAFFOLDING:
		return 0.0
	if stage == STAGE_FINISHED:
		return snappedf(0.35 * progress, 0.01)
	if stage == STAGE_WORN:
		return snappedf(0.40 + 0.60 * progress, 0.01)
	if stage == STAGE_EMPTY_BUILDING or stage == STAGE_TORN_DOWN:
		return 1.0
	if stage == STAGE_REBUILT_BIGGER:
		return 0.0
	return 0.0


func is_worn() -> bool:
	return stage == STAGE_WORN or stage == STAGE_EMPTY_BUILDING or wear() >= 0.40


func repair_cost(base_cost: int = BASE_REPAIR_COST) -> int:
	var t: int = clampi(tier, MIN_TIER, MAX_TIER)
	var w: int = clampi(wealth, MIN_WEALTH, MAX_WEALTH)
	var factor: float = maxf(0.3, wear())
	return maxi(25, roundi(float(base_cost * t * w) * factor))


func repair() -> bool:
	if stage == STAGE_WORN or stage == STAGE_EMPTY_BUILDING:
		stage = STAGE_FINISHED
		months_in_stage = 0
		renovation_count += 1
		return true
	return false


func get_snapshot() -> Dictionary:
	return {
		"plot_id": plot_id,
		"stage": stage,
		"tier": tier,
		"wealth": wealth,
		"months_in_stage": months_in_stage,
		"duration_months": stage_duration(stage, tier, wealth),
		"months_remaining": months_remaining(),
		"stage_progress": stage_progress(),
		"height_m": current_height_m(),
		"target_height_m": target_height_m,
		"show_scaffolding": show_scaffolding(),
		"show_crane": show_crane(),
		"total_age_months": total_age_months,
		"rebuild_count": rebuild_count,
		"renovation_count": renovation_count,
		"wear": wear(),
		"is_worn": is_worn(),
		"repair_cost": repair_cost(),
	}

func step_month(demand: float, is_protected: bool = false) -> Dictionary:
	var d: float = clampf(demand, -1.0, 1.0)
	total_age_months += 1
	months_in_stage += 1
	var dur: int = stage_duration(stage, tier, wealth)

	if stage == STAGE_EMPTY:
		if d >= BUILD_DEMAND_THRESHOLD and months_in_stage >= dur:
			stage = STAGE_FOUNDATION
			months_in_stage = 0
			target_height_m = compute_target_height(plot_id, tier)
	elif stage == STAGE_FOUNDATION:
		if months_in_stage >= dur:
			stage = STAGE_SCAFFOLDING
			months_in_stage = 0
	elif stage == STAGE_SCAFFOLDING:
		if months_in_stage >= dur:
			stage = STAGE_FINISHED
			months_in_stage = 0
	elif stage == STAGE_FINISHED:
		if months_in_stage >= dur:
			stage = STAGE_WORN
			months_in_stage = 0
	elif stage == STAGE_WORN:
		if months_in_stage >= dur:
			if is_protected:
				stage = STAGE_FINISHED
				months_in_stage = 0
				renovation_count += 1
			elif d < ABANDON_DEMAND_THRESHOLD:
				stage = STAGE_EMPTY_BUILDING
				months_in_stage = 0
			elif d >= REBUILD_DEMAND_THRESHOLD and tier < MAX_TIER:
				stage = STAGE_TORN_DOWN
				months_in_stage = 0
			elif tier >= MAX_TIER and d >= RENOVATE_DEMAND_THRESHOLD:
				stage = STAGE_FINISHED
				months_in_stage = 0
				renovation_count += 1
			else:
				months_in_stage = dur
	elif stage == STAGE_EMPTY_BUILDING:
		if is_protected or d >= REOCCUPY_DEMAND_THRESHOLD:
			stage = STAGE_WORN
			months_in_stage = 0
		elif months_in_stage >= dur:
			stage = STAGE_TORN_DOWN
			months_in_stage = 0
	elif stage == STAGE_TORN_DOWN:
		if months_in_stage >= dur:
			if (not is_protected) and d >= REBUILD_DEMAND_THRESHOLD and tier < MAX_TIER:
				tier += 1
				rebuild_count += 1
				target_height_m = compute_target_height(plot_id, tier)
				stage = STAGE_REBUILT_BIGGER
				months_in_stage = 0
			else:
				tier = MIN_TIER
				target_height_m = compute_target_height(plot_id, tier)
				stage = STAGE_EMPTY
				months_in_stage = 0
	elif stage == STAGE_REBUILT_BIGGER:
		if months_in_stage >= dur:
			stage = STAGE_FINISHED
			months_in_stage = 0

	return get_snapshot()

func to_dict() -> Dictionary:
	return {
		"plot_id": plot_id,
		"tier": tier,
		"wealth": wealth,
		"stage": stage,
		"months_in_stage": months_in_stage,
		"total_age_months": total_age_months,
		"rebuild_count": rebuild_count,
		"renovation_count": renovation_count,
		"target_height_m": target_height_m,
	}

static func from_dict(data: Dictionary) -> BuildingLife:
	var p_id: int = int(data.get("plot_id", 0))
	var p_tier: int = clampi(int(data.get("tier", MIN_TIER)), MIN_TIER, MAX_TIER)
	var p_wealth: int = clampi(int(data.get("wealth", 2)), MIN_WEALTH, MAX_WEALTH)
	var obj: BuildingLife = BuildingLife.new(p_id, p_tier, p_wealth)
	var st: String = str(data.get("stage", STAGE_EMPTY))
	obj.stage = st if VALID_STAGES.has(st) else STAGE_EMPTY
	obj.months_in_stage = maxi(0, int(data.get("months_in_stage", 0)))
	obj.total_age_months = maxi(0, int(data.get("total_age_months", 0)))
	obj.rebuild_count = maxi(0, int(data.get("rebuild_count", 0)))
	obj.renovation_count = maxi(0, int(data.get("renovation_count", 0)))
	var th: float = float(data.get("target_height_m", obj.target_height_m))
	obj.target_height_m = th if th > 0.0 else compute_target_height(p_id, p_tier)
	return obj
