class_name BuildingLifeSystem
extends RefCounted
## City-wide manager for building life, aging, wear, repair and cost.
## Buildings age over months, progress through life stages (finished -> worn),
## accumulate wear that affects desirability, and can be maintained/repaired.

const MAX_AUTO_REPAIRS_PER_MONTH: int = 6
const BASE_REPAIR_COST: int = 50

var buildings: Dictionary = {} # int building_id -> BuildingLife
var last_repair_cost: int = 0
var last_repairs_count: int = 0
var last_worn_count: int = 0
var total_repairs: int = 0


func register_building(bid: int, tier: int = 1, wealth: int = 2, stage: String = BuildingLife.STAGE_FINISHED, built_month: int = -1, current_month: int = 0) -> BuildingLife:
	var life: BuildingLife = BuildingLife.new(bid, tier, wealth)
	life.stage = stage if BuildingLife.VALID_STAGES.has(stage) else BuildingLife.STAGE_FINISHED
	if built_month >= 0 and current_month >= built_month:
		life.total_age_months = current_month - built_month
		life.months_in_stage = current_month - built_month
	else:
		life.total_age_months = 0
		life.months_in_stage = 0
	buildings[bid] = life
	return life


func remove_building(bid: int) -> void:
	buildings.erase(bid)


func get_life(bid: int) -> BuildingLife:
	return buildings.get(bid, null) as BuildingLife


func has_building(bid: int) -> bool:
	return buildings.has(bid)


func get_wear(bid: int) -> float:
	var life: BuildingLife = get_life(bid)
	return life.wear() if life != null else 0.0


func is_worn(bid: int) -> bool:
	var life: BuildingLife = get_life(bid)
	return life.is_worn() if life != null else false


func compute_repair_cost(bid: int, b: Dictionary) -> int:
	var life: BuildingLife = get_life(bid)
	var tier: int = clampi(int(b.get("tier", 1)), 1, 4)
	var size: Vector2i = b.get("size", Vector2i.ONE) as Vector2i
	var area: int = maxi(1, size.x * size.y)
	var wealth: int = life.wealth if life != null else clampi(int(b.get("density", 1)), 1, 3)
	var wear_val: float = life.wear() if life != null else 0.5
	return maxi(25, roundi(float(BASE_REPAIR_COST * tier * area) * (0.6 + 0.2 * float(wealth)) * maxf(0.3, wear_val)))


func repair_building(world: SimWorld, bid: int) -> Dictionary:
	if not buildings.has(bid) or not world.buildings.has(bid):
		return {"ok": false, "reason": "not_found"}
	var life: BuildingLife = buildings[bid] as BuildingLife
	if not life.is_worn():
		return {"ok": false, "reason": "not_worn"}
	var b: Dictionary = world.buildings[bid] as Dictionary
	var cost: int = compute_repair_cost(bid, b)
	if world.funds < cost and not world.cheats.unlimited_money:
		return {"ok": false, "reason": "insufficient_funds", "cost": cost}
	world.funds -= cost
	life.repair()
	b["wear"] = life.wear()
	b["life_stage"] = life.stage
	b["renovations"] = life.renovation_count
	last_repair_cost += cost
	last_repairs_count += 1
	total_repairs += 1
	world.building_state_changed.emit(bid)
	return {"ok": true, "cost": cost, "bid": bid, "stage": life.stage}


func step_month(world: SimWorld) -> Dictionary:
	last_repair_cost = 0
	last_repairs_count = 0
	last_worn_count = 0
	if not world.options.building_life:
		return {"worn_count": 0, "repairs_count": 0, "repair_cost": 0}

	var dm: DemandModel = world.demand_model
	var norm_divisor: float = maxf(1.0, float(dm.pop_total + 1000))
	var demand_by_cat: Dictionary = {
		Zones.Category.RESIDENTIAL: clampf(dm.raw_r / norm_divisor, -1.0, 1.0),
		Zones.Category.COMMERCIAL: clampf(dm.raw_c / norm_divisor, -1.0, 1.0),
		Zones.Category.INDUSTRIAL: clampf(dm.raw_i / norm_divisor, -1.0, 1.0),
	}

	var worn_candidates: Array[int] = []

	for bid_v: Variant in world.buildings.keys():
		var bid: int = int(bid_v)
		var b: Dictionary = world.buildings[bid] as Dictionary
		var life: BuildingLife = buildings.get(bid, null) as BuildingLife
		if life == null:
			life = register_building(bid, int(b.get("tier", 1)), clampi(int(b.get("density", 1)), 1, 3), BuildingLife.STAGE_FINISHED, int(b.get("built_month", world.month_count)), world.month_count)

		var cat: int = int(b.get("zone_cat", Zones.Category.RESIDENTIAL))
		var d: float = float(demand_by_cat.get(cat, 0.1))
		var is_prot: bool = world.heritage.is_protected(bid) if world.get("heritage") != null else false

		# If building was abandoned by growth system, reflect it in life
		if bool(b.get("abandoned", false)) and life.stage != BuildingLife.STAGE_EMPTY_BUILDING:
			life.stage = BuildingLife.STAGE_EMPTY_BUILDING
			life.months_in_stage = 0

		life.step_month(d, is_prot)

		b["age_months"] = life.total_age_months
		b["life_stage"] = life.stage
		b["wear"] = life.wear()
		b["renovations"] = life.renovation_count
		b["rebuilds"] = life.rebuild_count

		if life.is_worn():
			last_worn_count += 1
			worn_candidates.append(bid)

	# Auto-maintenance: if city is economically viable, repair some worn buildings
	if not world.budget.is_failing(world, -10000) and world.funds > 1000:
		worn_candidates.sort_custom(func(a: int, b: int) -> bool:
			return float((buildings[a] as BuildingLife).wear()) > float((buildings[b] as BuildingLife).wear())
		)
		var repairs_this_month: int = mini(MAX_AUTO_REPAIRS_PER_MONTH, worn_candidates.size())
		for i: int in range(repairs_this_month):
			var bid: int = worn_candidates[i]
			var b: Dictionary = world.buildings.get(bid, {}) as Dictionary
			if b.is_empty():
				continue
			var cost: int = compute_repair_cost(bid, b)
			if world.funds >= cost or world.cheats.unlimited_money:
				world.funds -= cost
				var life: BuildingLife = buildings[bid] as BuildingLife
				life.repair()
				b["wear"] = life.wear()
				b["life_stage"] = life.stage
				b["renovations"] = life.renovation_count
				last_repair_cost += cost
				last_repairs_count += 1
				total_repairs += 1
				world.building_state_changed.emit(bid)

	return {
		"worn_count": last_worn_count,
		"repairs_count": last_repairs_count,
		"repair_cost": last_repair_cost,
	}


func restore_from_buildings(world_buildings: Dictionary, current_month: int) -> void:
	buildings.clear()
	for bid_v: Variant in world_buildings.keys():
		var bid: int = int(bid_v)
		var b: Dictionary = world_buildings[bid] as Dictionary
		var built_m: int = int(b.get("built_month", current_month))
		var age: int = maxi(0, current_month - built_m)
		var tier: int = clampi(int(b.get("tier", 1)), 1, 4)
		var wealth: int = clampi(int(b.get("density", 1)), 1, 3)
		var life: BuildingLife = BuildingLife.new(bid, tier, wealth)
		life.total_age_months = age
		var fin_dur: int = life.stage_duration(BuildingLife.STAGE_FINISHED, tier, wealth)
		if bool(b.get("abandoned", false)):
			life.stage = BuildingLife.STAGE_EMPTY_BUILDING
			life.months_in_stage = maxi(0, age - fin_dur)
		elif age >= fin_dur:
			life.stage = BuildingLife.STAGE_WORN
			life.months_in_stage = age - fin_dur
		else:
			life.stage = BuildingLife.STAGE_FINISHED
			life.months_in_stage = age
		buildings[bid] = life
		b["age_months"] = life.total_age_months
		b["life_stage"] = life.stage
		b["wear"] = life.wear()


func to_dict() -> Dictionary:
	var b_out: Dictionary = {}
	for bid_v: Variant in buildings.keys():
		var bid: int = int(bid_v)
		var life: BuildingLife = buildings[bid] as BuildingLife
		b_out[str(bid)] = life.to_dict()
	return {
		"buildings": b_out,
		"last_repair_cost": last_repair_cost,
		"last_repairs_count": last_repairs_count,
		"last_worn_count": last_worn_count,
		"total_repairs": total_repairs,
	}


static func from_dict(data: Dictionary) -> BuildingLifeSystem:
	var sys: BuildingLifeSystem = BuildingLifeSystem.new()
	sys.last_repair_cost = maxi(0, int(data.get("last_repair_cost", 0)))
	sys.last_repairs_count = maxi(0, int(data.get("last_repairs_count", 0)))
	sys.last_worn_count = maxi(0, int(data.get("last_worn_count", 0)))
	sys.total_repairs = maxi(0, int(data.get("total_repairs", 0)))
	var raw_b: Variant = data.get("buildings", {})
	if raw_b is Dictionary:
		var b_dict: Dictionary = raw_b
		for key: Variant in b_dict.keys():
			var val: Variant = b_dict[key]
			if val is Dictionary:
				var life: BuildingLife = BuildingLife.from_dict(val as Dictionary)
				sys.buildings[int(key)] = life
	return sys
