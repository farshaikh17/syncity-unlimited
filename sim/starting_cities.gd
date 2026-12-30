class_name StartingCities
extends RefCounted
## Twelve starting cities to choose from (data/starting_cities.json) and their special rules (docs/ANTIGRAVITY-LIST-A.md Job 3).
## Each starting city defines starting treasury, land terrain, climate, neighbours, and a distinct active special rule.

const PATH: String = "res://data/starting_cities.json"

const LAND_MAP: Dictionary = {
	"flat_river_valley": "valley",
	"coastal_bay": "coast",
	"fertile_plains": "plains",
	"wooded_peninsula": "coast",
	"rolling_hills": "plains",
	"twin_islands": "islands",
	"mountain_basin": "mountains",
	"river_delta": "coast",
	"highland_plateau": "mountains",
	"arid_oasis": "lakes",
	"fjord_inlet": "coast",
	"terrace_canyon": "valley",
}

const CLIMATE_MAP: Dictionary = {
	"mild": "temperate",
	"temperate": "temperate",
	"cold": "cold",
	"hot": "hot",
	"wet": "wet",
	"dry": "dry",
}

static var _cached: Array[Dictionary] = []


static func all() -> Array[Dictionary]:
	if not _cached.is_empty():
		return _cached
	var out: Array[Dictionary] = []
	var file: FileAccess = FileAccess.open(PATH, FileAccess.READ)
	if file != null:
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if parsed is Array:
			for c_v: Variant in (parsed as Array):
				if c_v is Dictionary:
					out.append(c_v as Dictionary)
	_cached = out
	return _cached


static func find(id: String) -> Dictionary:
	for c: Dictionary in all():
		if str(c.get("id", "")) == id:
			return c
	return {}


static func active_city(world: SimWorld) -> Dictionary:
	if world == null or world.starting_city_id.is_empty():
		return {}
	return find(world.starting_city_id)


static func active_rule(world: SimWorld) -> Dictionary:
	var city: Dictionary = active_city(world)
	return city.get("special_rule", {}) as Dictionary


static func active_rule_name(world: SimWorld) -> String:
	return str(active_rule(world).get("name", ""))


static func active_rule_summary(world: SimWorld) -> String:
	return str(active_rule(world).get("effect_summary", ""))


static func get_param(world: SimWorld, param_name: String, default_value: Variant = null) -> Variant:
	if world == null or world.starting_city_id.is_empty():
		return default_value
	var rule: Dictionary = active_rule(world)
	var params: Dictionary = rule.get("params", {}) as Dictionary
	return params.get(param_name, default_value)


static func apply_city(world: SimWorld, id: String) -> bool:
	var city: Dictionary = find(id)
	if city.is_empty() or world == null:
		return false

	world.starting_city_id = id
	world.city_name = str(city.get("name", world.city_name))
	world.funds = int(city.get("starting_money", world.funds))

	var extra_build: int = int(get_param(world, "starter_build_extra", 0))
	if extra_build > 0:
		world.funds += extra_build

	var cl: String = str(city.get("climate", "mild"))
	var resolved_climate: String = str(CLIMATE_MAP.get(cl, "temperate"))
	world.wide.set_climate(resolved_climate)

	var land_spec: String = str(city.get("land", ""))
	var land_type: String = str(LAND_MAP.get(land_spec, "valley"))
	LandGen.apply(world, land_type)

	var n_data: Dictionary = city.get("neighbours", {}) as Dictionary
	var n_count: int = int(n_data.get("count", 4))
	world.wide.empty_sides.clear()
	if n_count < 4:
		for i: int in range(n_count, 4):
			world.wide.empty_sides.append(NeighbourSystem.SIDES[i])
	world.neighbours.refresh_connections(world)

	world.road_graph.bridge_cost_mult = get_bridge_cost_mult(world)
	return true


static func get_service_upkeep_mult(world: SimWorld) -> float:
	if world == null or world.starting_city_id.is_empty():
		return 1.0
	# Rule 1: Gentle Starter Charter (Sunlit Valley)
	if world.month_count < 36:
		var p_early: Variant = get_param(world, "service_upkeep_mult_first_36m")
		if p_early != null:
			return float(p_early)
	# Rule 9: No Easy Loans (Penny Charter) - debt-free bonus
	if world.budget != null and world.budget.loans.is_empty():
		var p_debt_free: Variant = get_param(world, "debt_free_upkeep_mult")
		if p_debt_free != null:
			return float(p_debt_free)
	return 1.0


static func get_export_income_mult(world: SimWorld) -> float:
	# Rule 2: Maritime Trade Bonus (Harbour Breeze)
	return float(get_param(world, "export_income_mult", 1.0))


static func get_farm_yield_mult(world: SimWorld) -> float:
	# Rule 3: Bountiful Soil (Golden Orchards)
	return float(get_param(world, "farm_yield_mult", 1.0))


static func get_food_export_bonus(world: SimWorld) -> int:
	# Rule 3: Bountiful Soil (Golden Orchards)
	return int(get_param(world, "food_export_bonus", 0))


static func get_park_cost_mult(world: SimWorld) -> float:
	# Rule 4: Civic Parks Endowment (Garden Trust)
	return float(get_param(world, "park_cost_mult", 1.0))


static func get_tax_bonus_mult(world: SimWorld) -> float:
	# Rule 4: Civic Parks Endowment (Garden Trust)
	return float(get_param(world, "tax_bonus_mult", 1.0))


static func get_ind_tax_mult(world: SimWorld) -> float:
	# Rule 5: Heavy Industry Boom (Iron River)
	return float(get_param(world, "ind_tax_mult", 1.0))


static func get_smog_mult(world: SimWorld) -> float:
	# Rule 5: Heavy Industry Boom (Iron River)
	return float(get_param(world, "smog_mult", 1.0))


static func get_bridge_cost_mult(world: SimWorld) -> float:
	# Rule 6: Bridge Builder Rebate (Twin Isles)
	return float(get_param(world, "bridge_cost_mult", 1.0))


static func get_winter_power_extra(world: SimWorld) -> float:
	# Rule 7: Winter Heating Surge (Frostpine Basin) & Rule 11: Long Frost, Clean Hydro (Northern Fjord)
	return float(get_param(world, "winter_power_extra", 0.0))


static func get_winter_comm_bonus(world: SimWorld) -> float:
	# Rule 7: Winter Heating Surge (Frostpine Basin)
	return float(get_param(world, "winter_comm_bonus", 1.0))


static func get_solar_output_mult(world: SimWorld) -> float:
	# Rule 8: Solar Abundance (Delta Crossroads)
	return float(get_param(world, "solar_output_mult", 1.0))


static func get_summer_water_extra(world: SimWorld) -> float:
	# Rule 8: Solar Abundance (Delta Crossroads) & Rule 10: Precious Water (Dry Oasis)
	return float(get_param(world, "summer_water_extra", 0.0))


static func get_loan_interest_mult(world: SimWorld) -> float:
	# Rule 9: No Easy Loans (Penny Charter)
	return float(get_param(world, "loan_interest_mult", 1.0))


static func get_water_upkeep_mult(world: SimWorld) -> float:
	# Rule 10: Precious Water (Dry Oasis)
	return float(get_param(world, "water_upkeep_mult", 1.0))


static func get_policy_discount(world: SimWorld, policy_def: Dictionary) -> float:
	# Rule 10: Precious Water (Dry Oasis) - water-saving policies discount
	if world == null or world.starting_city_id.is_empty():
		return 1.0
	var fx: Dictionary = policy_def.get("effects", {}) as Dictionary
	if fx.has("water") or fx.has("water_pollution"):
		return float(get_param(world, "policy_discount", 1.0))
	return 1.0


static func get_hydro_upkeep_mult(world: SimWorld) -> float:
	# Rule 11: Long Frost, Clean Hydro (Northern Fjord)
	return float(get_param(world, "hydro_upkeep_mult", 1.0))


static func get_hydro_export_bonus(world: SimWorld) -> int:
	# Rule 11: Long Frost, Clean Hydro (Northern Fjord)
	return int(get_param(world, "hydro_export_bonus", 0))


static func get_bulldoze_cost_mult(world: SimWorld) -> float:
	# Rule 12: Historic Preservation Pact (Old Stone Terrace)
	return float(get_param(world, "bulldoze_cost_mult", 1.0))


static func get_heritage_chance_mult(world: SimWorld) -> float:
	# Rule 12: Historic Preservation Pact (Old Stone Terrace)
	if world != null and world.starting_city_id == "old_stone_terrace":
		return 2.0
	return 1.0


static func get_heritage_tax_bonus(world: SimWorld) -> float:
	# Rule 12: Historic Preservation Pact (Old Stone Terrace)
	return float(get_param(world, "heritage_tax_bonus", 1.0))
