extends RefCounted
## Tests for Starting Cities and their special rules (docs/ANTIGRAVITY-LIST-A.md Job 3).
## Verifies all 12 starting cities load, apply to SimWorld, and each special rule has real tested effects.

static func run(assert_fn: Callable) -> void:
	_test_starting_cities_data(assert_fn)
	_test_apply_city(assert_fn)
	_test_rule_1_gentle_starter_charter(assert_fn)
	_test_rule_2_maritime_trade_bonus(assert_fn)
	_test_rule_3_bountiful_soil(assert_fn)
	_test_rule_4_civic_parks_endowment(assert_fn)
	_test_rule_5_heavy_industry_boom(assert_fn)
	_test_rule_6_bridge_builder_rebate(assert_fn)
	_test_rule_7_winter_heating_surge(assert_fn)
	_test_rule_8_solar_abundance(assert_fn)
	_test_rule_9_no_easy_loans(assert_fn)
	_test_rule_10_precious_water(assert_fn)
	_test_rule_11_long_frost_clean_hydro(assert_fn)
	_test_rule_12_historic_preservation_pact(assert_fn)
	_test_save_load_persistence(assert_fn)


static func _test_starting_cities_data(assert_fn: Callable) -> void:
	var cities: Array[Dictionary] = StartingCities.all()
	assert_fn.call(cities.size() == 12, "StartingCities has exactly 12 cities")
	var ids: Dictionary = {}
	for c: Dictionary in cities:
		var cid: String = str(c.get("id", ""))
		assert_fn.call(not cid.is_empty(), "city has valid id: " + cid)
		ids[cid] = true
		assert_fn.call(int(c.get("starting_money", 0)) > 0, cid + " has starting money")
		assert_fn.call(c.has("difficulty"), cid + " has difficulty")
		assert_fn.call(c.has("climate"), cid + " has climate")
		assert_fn.call(c.has("land"), cid + " has land")
		assert_fn.call(c.has("neighbours"), cid + " has neighbours")
		assert_fn.call(c.has("special_rule"), cid + " has special rule")
		var rule: Dictionary = c.get("special_rule", {}) as Dictionary
		assert_fn.call(not str(rule.get("name", "")).is_empty(), cid + " rule has name")
		assert_fn.call(not str(rule.get("effect_summary", "")).is_empty(), cid + " rule has summary")
		assert_fn.call(rule.get("params", {}) is Dictionary and not (rule.get("params", {}) as Dictionary).is_empty(), cid + " rule has params")
	assert_fn.call(ids.size() == 12, "all 12 city IDs are unique")


static func _test_apply_city(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(101, 64, 64)
	var ok: bool = StartingCities.apply_city(world, "sunlit_valley")
	assert_fn.call(ok, "apply_city sunlit_valley succeeds")
	assert_fn.call(world.starting_city_id == "sunlit_valley", "world.starting_city_id is sunlit_valley")
	assert_fn.call(world.city_name == "Sunlit Valley", "world.city_name is Sunlit Valley")
	assert_fn.call(world.funds == 100000, "world.funds matches sunlit_valley starting money (100000)")
	assert_fn.call(world.wide.climate == "temperate", "sunlit_valley climate is temperate")
	assert_fn.call(world.neighbours.connected.size() <= 3, "sunlit_valley has at most 3 connected neighbours")

	var non_existent: bool = StartingCities.apply_city(world, "non_existent_city")
	assert_fn.call(not non_existent, "apply_city with unknown id returns false")


static func _test_rule_1_gentle_starter_charter(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(102, 64, 64)
	StartingCities.apply_city(world, "sunlit_valley")
	world.month_count = 10
	var mult_early: float = StartingCities.get_service_upkeep_mult(world)
	assert_fn.call(is_equal_approx(mult_early, 0.85), "Gentle Starter Charter gives 0.85 service upkeep before month 36")

	world.month_count = 36
	var mult_late: float = StartingCities.get_service_upkeep_mult(world)
	assert_fn.call(is_equal_approx(mult_late, 1.0), "Gentle Starter Charter reverts to 1.0 service upkeep at month 36+")


static func _test_rule_2_maritime_trade_bonus(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(103, 64, 64)
	StartingCities.apply_city(world, "harbour_breeze")
	var mult: float = StartingCities.get_export_income_mult(world)
	assert_fn.call(is_equal_approx(mult, 1.1), "Maritime Trade Bonus gives 1.1 export income multiplier")

	world.resources.stock["coal"] = 100
	var normal_price: float = world.resources.price(world, "coal")
	var money: int = world.resources.sell(world, "coal", 10, false)
	var expected_money: int = roundi(10.0 * normal_price * 1.1)
	assert_fn.call(money == expected_money, "Harbour Breeze resource export pays 1.1x normal price")


static func _test_rule_3_bountiful_soil(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(104, 64, 64)
	StartingCities.apply_city(world, "golden_orchards")
	var yield_mult: float = StartingCities.get_farm_yield_mult(world)
	var food_bonus: int = StartingCities.get_food_export_bonus(world)
	assert_fn.call(is_equal_approx(yield_mult, 1.25), "Bountiful Soil gives 1.25 farm yield multiplier")
	assert_fn.call(food_bonus == 220, "Bountiful Soil gives 220 food export bonus")


static func _test_rule_4_civic_parks_endowment(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(105, 64, 64)
	StartingCities.apply_city(world, "garden_trust")
	var park_cost_mult: float = StartingCities.get_park_cost_mult(world)
	var tax_bonus_mult: float = StartingCities.get_tax_bonus_mult(world)
	assert_fn.call(is_equal_approx(park_cost_mult, 0.5), "Civic Parks Endowment gives 0.5 park cost multiplier")
	assert_fn.call(is_equal_approx(tax_bonus_mult, 1.05), "Civic Parks Endowment gives 1.05 tax bonus multiplier")


static func _test_rule_5_heavy_industry_boom(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(106, 64, 64)
	StartingCities.apply_city(world, "iron_river")
	var ind_tax_mult: float = StartingCities.get_ind_tax_mult(world)
	var smog_mult: float = StartingCities.get_smog_mult(world)
	assert_fn.call(is_equal_approx(ind_tax_mult, 1.15), "Heavy Industry Boom gives 1.15 industrial tax multiplier")
	assert_fn.call(is_equal_approx(smog_mult, 1.15), "Heavy Industry Boom gives 1.15 smog multiplier")


static func _test_rule_6_bridge_builder_rebate(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(107, 64, 64)
	StartingCities.apply_city(world, "twin_isles")
	var bridge_cost_mult: float = StartingCities.get_bridge_cost_mult(world)
	assert_fn.call(is_equal_approx(bridge_cost_mult, 0.7), "Bridge Builder Rebate gives 0.7 bridge cost multiplier")
	assert_fn.call(world.funds == 80000 + 4000, "Twin Isles starts with 80000 + 4000 starter build extra ($84000)")


static func _test_rule_7_winter_heating_surge(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(108, 64, 64)
	StartingCities.apply_city(world, "frostpine_basin")
	var winter_power_extra: float = StartingCities.get_winter_power_extra(world)
	var winter_comm_bonus: float = StartingCities.get_winter_comm_bonus(world)
	assert_fn.call(is_equal_approx(winter_power_extra, 0.25), "Winter Heating Surge gives 0.25 extra winter power demand")
	assert_fn.call(is_equal_approx(winter_comm_bonus, 1.08), "Winter Heating Surge gives 1.08 winter commercial tax bonus")


static func _test_rule_8_solar_abundance(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(109, 64, 64)
	StartingCities.apply_city(world, "delta_crossroads")
	var solar_mult: float = StartingCities.get_solar_output_mult(world)
	var summer_water_extra: float = StartingCities.get_summer_water_extra(world)
	assert_fn.call(is_equal_approx(solar_mult, 1.25), "Solar Abundance gives 1.25 solar power multiplier")
	assert_fn.call(is_equal_approx(summer_water_extra, 0.2), "Solar Abundance gives 0.2 extra summer water demand")


static func _test_rule_9_no_easy_loans(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(110, 64, 64)
	StartingCities.apply_city(world, "penny_charter")
	var loan_mult: float = StartingCities.get_loan_interest_mult(world)
	assert_fn.call(is_equal_approx(loan_mult, 2.0), "No Easy Loans doubles loan interest (2.0 mult)")

	world.budget.loans.clear()
	var debt_free_upkeep_mult: float = StartingCities.get_service_upkeep_mult(world)
	assert_fn.call(is_equal_approx(debt_free_upkeep_mult, 0.9), "Debt-free Penny Charter city earns 0.9 upkeep multiplier")


static func _test_rule_10_precious_water(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(111, 64, 64)
	StartingCities.apply_city(world, "dry_oasis")
	var water_upkeep_mult: float = StartingCities.get_water_upkeep_mult(world)
	var summer_water_extra: float = StartingCities.get_summer_water_extra(world)
	var policy_discount: float = StartingCities.get_policy_discount(world, {"effects": {"water": -0.15}})
	var non_water_discount: float = StartingCities.get_policy_discount(world, {"effects": {"crime": -0.12}})
	assert_fn.call(is_equal_approx(water_upkeep_mult, 1.25), "Precious Water water upkeep multiplier is 1.25")
	assert_fn.call(is_equal_approx(summer_water_extra, 0.3), "Precious Water summer water extra is 0.3")
	assert_fn.call(is_equal_approx(policy_discount, 0.7), "Water saving policy receives 0.7 cost multiplier")
	assert_fn.call(is_equal_approx(non_water_discount, 1.0), "Non-water policy receives 1.0 cost multiplier")


static func _test_rule_11_long_frost_clean_hydro(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(112, 64, 64)
	StartingCities.apply_city(world, "northern_fjord")
	var hydro_upkeep_mult: float = StartingCities.get_hydro_upkeep_mult(world)
	var winter_power_extra: float = StartingCities.get_winter_power_extra(world)
	var hydro_bonus: int = StartingCities.get_hydro_export_bonus(world)
	assert_fn.call(is_equal_approx(hydro_upkeep_mult, 0.75), "Long Frost, Clean Hydro hydro upkeep multiplier is 0.75")
	assert_fn.call(is_equal_approx(winter_power_extra, 0.25), "Long Frost, Clean Hydro winter power extra is 0.25")
	assert_fn.call(hydro_bonus == 180, "Long Frost, Clean Hydro hydro export bonus is 180")


static func _test_rule_12_historic_preservation_pact(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(113, 64, 64)
	StartingCities.apply_city(world, "old_stone_terrace")
	var bulldoze_cost_mult: float = StartingCities.get_bulldoze_cost_mult(world)
	var heritage_tax_bonus: float = StartingCities.get_heritage_tax_bonus(world)
	var heritage_chance_mult: float = StartingCities.get_heritage_chance_mult(world)
	assert_fn.call(is_equal_approx(bulldoze_cost_mult, 3.0), "Historic Preservation Pact triples bulldoze cost (3.0 mult)")
	assert_fn.call(is_equal_approx(heritage_tax_bonus, 1.12), "Historic Preservation Pact heritage tax bonus is 1.12")
	assert_fn.call(is_equal_approx(heritage_chance_mult, 2.0), "Historic Preservation Pact heritage appearance chance is doubled (2.0)")


static func _test_save_load_persistence(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(114, 64, 64)
	StartingCities.apply_city(world, "harbour_breeze")
	world.month_count = 5
	world.funds = 123456

	var dict: Dictionary = SaveLoad.save_to_dict(world)
	assert_fn.call(dict.get("starting_city_id", "") == "harbour_breeze", "saved dict includes starting_city_id")

	var loaded: SimWorld = SaveLoad.load_from_dict(dict)
	assert_fn.call(loaded != null, "loaded SimWorld is not null")
	assert_fn.call(loaded.starting_city_id == "harbour_breeze", "loaded SimWorld preserves starting_city_id")
	assert_fn.call(is_equal_approx(StartingCities.get_export_income_mult(loaded), 1.1), "loaded city retains 1.1 export multiplier")

	# Test backward compatibility: old save dict without starting_city_id
	dict.erase("starting_city_id")
	var legacy: SimWorld = SaveLoad.load_from_dict(dict)
	assert_fn.call(legacy != null, "legacy save dict loads cleanly")
	assert_fn.call(legacy.starting_city_id.is_empty(), "legacy save defaults starting_city_id to empty string")
	assert_fn.call(is_equal_approx(StartingCities.get_export_income_mult(legacy), 1.0), "legacy save has default 1.0 multiplier")
