class_name BudgetSystem
extends RefCounted
## Monthly tax collection, road/utility/service upkeep, and bankruptcy tracking (§11).

signal bankruptcy_warning(months_in_debt: int)

var last_tax_income: int = 0
var last_road_upkeep: int = 0
var last_utility_upkeep: int = 0
var last_service_upkeep: int = 0
var last_net: int = 0
var months_in_bankruptcy: int = 0
var bankruptcy_enabled: bool = true
var bankruptcy_triggered: bool = false


func step_month(world: SimWorld) -> Dictionary:
	var econ_cfg: Dictionary = world.tuning.get("economy", {}) as Dictionary
	var tier_rates: Array = econ_cfg.get("tier_rates", [3.0, 4.5, 7.0]) as Array
	var limit: int = int(econ_cfg.get("bankruptcy_limit", -100000))
	var max_months: int = int(econ_cfg.get("bankruptcy_months", 12))

	var tax_sum: float = 0.0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if bool(b.get("abandoned", false)):
			continue
		var cat: int = int(b.get("zone_cat", Zones.Category.NONE))
		var tier: int = clampi(int(b.get("tier", 1)), 1, 3)
		var occupants: int = int(b.get("residents", 0)) if cat == Zones.Category.RESIDENTIAL else int(b.get("jobs", 0))
		var rate: float = float(tier_rates[tier - 1])
		var tax_pct: float = world.demand_model.get_tax_rate(cat, tier)
		tax_sum += float(occupants) * rate * (tax_pct / 100.0)

	last_tax_income = roundi(tax_sum)
	last_road_upkeep = world.road_graph.total_upkeep()
	last_utility_upkeep = world.utilities.total_upkeep()
	last_service_upkeep = world.get_service_upkeep()
	last_net = last_tax_income - (last_road_upkeep + last_utility_upkeep + last_service_upkeep)
	world.funds += last_net

	if world.funds <= limit:
		months_in_bankruptcy += 1
		if bankruptcy_enabled and months_in_bankruptcy >= max_months:
			bankruptcy_triggered = true
			bankruptcy_warning.emit(months_in_bankruptcy)
	else:
		months_in_bankruptcy = 0
		bankruptcy_triggered = false

	return {
		"income": last_tax_income,
		"road_upkeep": last_road_upkeep,
		"utility_upkeep": last_utility_upkeep,
		"service_upkeep": last_service_upkeep,
		"net": last_net,
	}
