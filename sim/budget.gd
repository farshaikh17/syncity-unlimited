class_name BudgetSystem
extends RefCounted
## Monthly money: taxes, running costs with a funding level per department, city rules, loans, deals with neighbours, and
## bankruptcy (§11).

signal bankruptcy_warning(months_in_debt: int)
## A letter from the state: "worried", then "last_warning", then "resign".
signal state_letter(kind: String)

## Departments with their own funding slider.
const DEPARTMENTS: Array[String] = ["roads", "power", "water", "police", "fire", "health", "education", "park", "garbage", "transit"]
const FUNDING_MIN: float = 0.5
const FUNDING_MAX: float = 1.2
const LOAN_SIZES: Array[int] = [10000, 25000, 60000]
const LOAN_MONTHS: int = 120
const LOAN_INTEREST: float = 0.40
## Every loan that is still running makes the next one dearer, because the banks trust the city less.
const LOAN_INTEREST_STEP: float = 0.15
const MAX_LOANS: int = 4

var last_tax_income: int = 0
var last_road_upkeep: int = 0
var last_utility_upkeep: int = 0
var last_service_upkeep: int = 0
var last_net: int = 0
var months_in_bankruptcy: int = 0
var bankruptcy_enabled: bool = true
var bankruptcy_triggered: bool = false

var last_tax_by_cat: Array[int] = [0, 0, 0]
var last_policy_cost: int = 0
var last_loan_cost: int = 0
var last_staff_cost: int = 0
var last_deal_net: int = 0
var last_project_income: int = 0
var last_lending_income: int = 0
## Mines, wells and factories: what they sold, less their running costs and the fuel bought for power plants.
var last_resource_net: int = 0
var last_transit_income: int = 0
var last_toll_income: int = 0 # highway tolls, less their running costs
var last_repair_cost: int = 0 # worn roads repaired, see RoadWear
var last_special_income: int = 0 # visitors, food, machines, trade and students, minus promotion
var last_farm_income: int = 0 # modest monthly earnings from living farms
var last_department_cost: Dictionary = {} # department -> int
var funding: Dictionary = {} # department -> 0.5..1.2
var loans: Array[Dictionary] = [] # {"amount", "monthly", "months_left"}


func _init() -> void:
	for d: String in DEPARTMENTS:
		funding[d] = 1.0


func get_funding(department: String) -> float:
	return float(funding.get(department, 1.0))


func set_funding(department: String, level: float) -> bool:
	if not DEPARTMENTS.has(department):
		return false
	funding[department] = clampf(level, FUNDING_MIN, FUNDING_MAX)
	return true


func take_loan(world: SimWorld, amount: int) -> bool:
	if bankruptcy_triggered or not LOAN_SIZES.has(amount) or loans.size() >= MAX_LOANS:
		return false
	loans.append({"amount": amount, "monthly": loan_monthly(amount, next_interest(world)), "months_left": LOAN_MONTHS})
	world.funds += amount
	return true


static func loan_monthly(amount: int, interest: float = LOAN_INTEREST) -> int:
	return ceili(float(amount) * (1.0 + interest) / float(LOAN_MONTHS))


## What the next loan would cost extra, as a share of the amount.
func next_interest(world: SimWorld = null) -> float:
	var base_int: float = LOAN_INTEREST + LOAN_INTEREST_STEP * float(loans.size())
	if world != null:
		base_int *= StartingCities.get_loan_interest_mult(world)
	return base_int


func debt_left() -> int:
	var sum: int = 0
	for loan: Dictionary in loans:
		sum += int(loan["monthly"]) * int(loan["months_left"])
	return sum


## The state loses patience with a city that is deep in debt, or that has every loan it can get, can't pay them back from its
## savings, and still loses money.
func is_failing(world: SimWorld, limit: int) -> bool:
	if world.cheats.unlimited_money:
		return false
	if world.funds <= limit:
		return true
	return loans.size() >= MAX_LOANS and (last_net < 0 or world.funds < 0) and world.funds < debt_left()


## Counts the months in trouble. A good month makes up for two bad ones, so a city that turns round is soon left alone.
func _step_trouble(world: SimWorld, limit: int, max_months: int) -> void:
	if not is_failing(world, limit):
		months_in_bankruptcy = 0 if world.cheats.unlimited_money else maxi(0, months_in_bankruptcy - 2)
		bankruptcy_triggered = false
		return
	months_in_bankruptcy += 1
	if not bankruptcy_enabled:
		return
	if months_in_bankruptcy >= max_months:
		bankruptcy_triggered = true
		bankruptcy_warning.emit(months_in_bankruptcy)
		if months_in_bankruptcy == max_months:
			state_letter.emit("resign")
	elif months_in_bankruptcy == 1:
		state_letter.emit("worried")
	elif months_in_bankruptcy == max_months / 2:
		state_letter.emit("last_warning")


## Running costs of one department at its funding level.
func department_cost(world: SimWorld, department: String) -> int:
	var full: int = 0
	match department:
		"roads":
			full = world.road_graph.total_upkeep()
		"power", "water":
			full = world.utilities.upkeep_for(department, world)
		"transit":
			full = world.transit.upkeep()
		_:
			full = world.services.upkeep_for(department)
			if department == "park":
				full = roundi(float(full) * StartingCities.get_park_cost_mult(world))
	return roundi(float(full) * get_funding(department))


## A big city needs clerks, inspectors and cleaners that a town does without, so riches grow more slowly than the city does.
static func staff_cost(people: int, econ_cfg: Dictionary) -> int:
	var cost: float = float(maxi(0, people - int(econ_cfg.get("staff_from_people", 1500)))) * float(econ_cfg.get("staff_per_person", 0.0))
	# A very big city needs offices to run its offices. A newcomer still brings in more than this, so growing always pays.
	cost += float(maxi(0, people - int(econ_cfg.get("big_city_from_people", 15000)))) * float(econ_cfg.get("big_city_staff_per_person", 0.0))
	return roundi(cost)


## The game collects the taxes one step earlier, because going past every building takes a while in a big city.
func step_month(world: SimWorld, taxes_done: bool = false) -> Dictionary:
	var econ_cfg: Dictionary = world.tuning.get("economy", {}) as Dictionary
	var limit: int = int(econ_cfg.get("bankruptcy_limit", -100000))
	var max_months: int = int(econ_cfg.get("bankruptcy_months", 12))

	if not taxes_done:
		collect_taxes(world)
	last_department_cost.clear()
	last_utility_upkeep = 0
	last_service_upkeep = 0
	for d: String in DEPARTMENTS:
		var cost: int = department_cost(world, d)
		last_department_cost[d] = cost
		if d == "roads":
			last_road_upkeep = cost
		elif d == "power" or d == "water":
			last_utility_upkeep += cost
		else:
			last_service_upkeep += cost
	var s_mult: float = StartingCities.get_service_upkeep_mult(world)
	if s_mult != 1.0:
		last_service_upkeep = roundi(float(last_service_upkeep) * s_mult)
	last_policy_cost = world.policies.monthly_cost(world.demand_model.pop_total, world) + world.wide.districts.monthly_policy_cost()
	last_staff_cost = staff_cost(world.demand_model.pop_total, econ_cfg)
	last_loan_cost = 0
	for i: int in range(loans.size() - 1, -1, -1):
		last_loan_cost += int(loans[i]["monthly"])
		loans[i]["months_left"] = int(loans[i]["months_left"]) - 1
		if int(loans[i]["months_left"]) <= 0:
			loans.remove_at(i)
	last_deal_net = world.neighbours.settle_month(world) - world.housing.next_door_bill(world)
	last_resource_net = world.wide.resources.settle_month(world)
	last_transit_income = world.transit.step_month(world)
	last_toll_income = Tolls.month_income(world)
	last_repair_cost = world.road_wear.step_month(world)
	last_special_income = world.specialisations.step_month(world)
	var hydro_bonus: int = StartingCities.get_hydro_export_bonus(world)
	if hydro_bonus > 0:
		for u_v: Variant in world.utilities.utility_buildings.values():
			var u: Dictionary = u_v as Dictionary
			if str(u.get("def_id", "")).begins_with("hydro_"):
				last_special_income += hydro_bonus
				break
	last_farm_income = LivingFarms.monthly_income(world)
	last_project_income = MegaProjects.step_month(world)
	last_lending_income = world.lending.step_month(world)
	last_net = last_lending_income + last_project_income + last_tax_income + last_deal_net + last_resource_net + last_transit_income + last_toll_income + last_special_income + last_farm_income - (last_road_upkeep + last_utility_upkeep + last_service_upkeep + last_policy_cost + last_loan_cost + last_staff_cost + last_repair_cost)
	world.funds += last_net

	_step_trouble(world, limit, max_months)

	return {
		"income": last_tax_income,
		"farm_income": last_farm_income,
		"road_upkeep": last_road_upkeep,
		"utility_upkeep": last_utility_upkeep,
		"service_upkeep": last_service_upkeep,
		"net": last_net,
	}


func collect_taxes(world: SimWorld) -> void:
	var econ_cfg: Dictionary = world.tuning.get("economy", {}) as Dictionary
	var land_rates: Array = econ_cfg.get("land_rates", [0.0, 0.0, 0.0]) as Array
	var tier_rates: Array = econ_cfg.get("tier_rates", [3.0, 4.5, 7.0]) as Array
	var sums: Array[float] = [0.0, 0.0, 0.0]
	# This runs over every building at once, so the rates are looked up beforehand.
	var dm: DemandModel = world.demand_model
	var rates: PackedFloat64Array = PackedFloat64Array()
	for cat: int in range(4):
		for tier: int in range(4):
			rates.append(dm.get_tax_rate(cat, maxi(1, tier)) if cat > 0 else 0.0)
	var special: Dictionary = dm.kind_tax
	var districts: DistrictsSystem = world.wide.districts
	var in_districts: bool = not districts.districts.is_empty()
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if b.get("abandoned", false):
			continue
		var cat: int = b.get("zone_cat", Zones.Category.NONE)
		if cat < Zones.Category.RESIDENTIAL or cat > Zones.Category.INDUSTRIAL:
			continue
		var tier: int = clampi(b.get("tier", 1), 1, 3)
		var occupants: int = b.get("residents" if cat == Zones.Category.RESIDENTIAL else "jobs", 0)
		var rate: float = rates[cat * 4 + tier]
		if cat != Zones.Category.RESIDENTIAL and special.has(b.get("kind", "")):
			rate = float(special[b["kind"]])
		if in_districts:
			rate = maxf(0.0, rate + districts.tax_mod_at(b["origin"] as Vector2i))
		var plot: Vector2i = b["size"]
		var item_tax: float = (float(occupants) * float(tier_rates[tier - 1]) + float(plot.x * plot.y) * float(land_rates[tier - 1])) * rate * 0.01
		if cat == Zones.Category.COMMERCIAL:
			var h_tax_bonus: float = StartingCities.get_heritage_tax_bonus(world)
			if h_tax_bonus != 1.0:
				item_tax *= h_tax_bonus
		sums[cat - 1] += item_tax
	var ind_mult: float = StartingCities.get_ind_tax_mult(world)
	if ind_mult != 1.0:
		sums[2] *= ind_mult
	if Weather.season_for_month(world.month_count) == Weather.Season.WINTER:
		var comm_bonus: float = StartingCities.get_winter_comm_bonus(world)
		if comm_bonus != 1.0:
			sums[1] *= comm_bonus
	var work: float = world.housing.work_factor(world.slums.people())
	var tax_bonus: float = StartingCities.get_tax_bonus_mult(world)
	last_tax_income = roundi((sums[0] + (sums[1] + sums[2]) * work * Goods.earnings(world) * world.parking.earnings()) * tax_bonus)
	for i: int in range(3):
		last_tax_by_cat[i] = roundi(sums[i] * tax_bonus)


## Money at the end of each of the next months if nothing changes: used for the forecast line in the budget.
func forecast(world: SimWorld, months: int = 12) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var money: int = world.funds
	for m: int in range(months):
		var net: int = last_net
		for loan: Dictionary in loans:
			if int(loan["months_left"]) <= m:
				net += int(loan["monthly"])
		money += net
		out.append(money)
	return out
