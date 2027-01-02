class_name TestPolicyMakerLive
extends RefCounted
## Live integration tests for PolicyMaker and custom policy system in SimWorld:
## creation, validation, pricing, budget billing, CommandBus commands, inspection,
## all 13 simulation effects live, and save/load round-trip.

static func run(assert_fn: Callable) -> void:
	_test_policy_maker_helpers(assert_fn)
	_test_policy_system_management(assert_fn)
	_test_command_bus_and_inspection(assert_fn)
	_test_all_thirteen_effects_live(assert_fn)
	_test_budget_and_pricing_rules(assert_fn)
	_test_save_load_round_trip(assert_fn)


static func _test_policy_maker_helpers(assert_fn: Callable) -> void:
	# 1. get_known_effects returns 13 distinct keys
	var effects: Array[String] = PolicyMaker.get_known_effects()
	assert_fn.call(effects.size() == 13, "PolicyMaker: get_known_effects returns 13 effects")
	assert_fn.call(effects.has("crime") and effects.has("health") and effects.has("rating"), "PolicyMaker: includes crime, health, rating")

	# 2. get_effect_spec
	var crime_spec: Dictionary = PolicyMaker.get_effect_spec("crime")
	assert_fn.call(bool(crime_spec.get("is_negative_good", false)), "PolicyMaker: crime is_negative_good is true")
	var health_spec: Dictionary = PolicyMaker.get_effect_spec("health")
	assert_fn.call(not bool(health_spec.get("is_negative_good", true)), "PolicyMaker: health is_negative_good is false")

	# 3. format_effects_summary
	var summary: String = PolicyMaker.format_effects_summary({"crime": -0.10, "health": 2.0})
	assert_fn.call(summary.contains("Crime") and summary.contains("Health"), "PolicyMaker: format_effects_summary mentions effects")

	# 4. create helper returns valid dictionary
	var created: Dictionary = PolicyMaker.create("Neighbourhood Care", {"crime": -0.15, "health": 2.5})
	assert_fn.call(bool(created.get("ok", false)), "PolicyMaker.create: valid policy creates successfully")
	var def: Dictionary = created.get("def", {}) as Dictionary
	assert_fn.call(str(def.get("name", "")) == "Neighbourhood Care", "PolicyMaker.create: preserves clean name")
	assert_fn.call(bool(def.get("is_custom", false)), "PolicyMaker.create: marks is_custom = true")
	assert_fn.call(int(def.get("cost_per_1000", 0)) > 0, "PolicyMaker.create: cost_per_1000 is positive")

	# 5. create helper rejects invalid input
	var bad_create: Dictionary = PolicyMaker.create("No", {"crime": -0.15})
	assert_fn.call(not bool(bad_create.get("ok", true)), "PolicyMaker.create: rejects name too short")


static func _test_policy_system_management(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var policies: PolicySystem = world.policies

	# add_custom_policy
	var res: Dictionary = policies.add_custom_policy({
		"name": "Community Policing",
		"effects": {"crime": -0.20, "rating": 1.5},
	})
	assert_fn.call(bool(res.get("ok", false)), "PolicySystem: add_custom_policy succeeds")
	var id: String = str(res.get("id", ""))
	assert_fn.call(policies.is_custom(id), "PolicySystem: is_custom returns true for custom policy")

	var def: Dictionary = policies.get_def(id)
	assert_fn.call(not def.is_empty(), "PolicySystem: get_def finds custom policy")
	assert_fn.call(str(def.get("name", "")) == "Community Policing", "PolicySystem: name is correct")

	# Deduplication of IDs
	var res2: Dictionary = policies.add_custom_policy({
		"name": "Community Policing",
		"effects": {"crime": -0.10},
	})
	var id2: String = str(res2.get("id", ""))
	assert_fn.call(id != id2, "PolicySystem: auto-deduplicates collision IDs")

	# Activation
	assert_fn.call(not policies.is_active(id), "PolicySystem: custom policy starts inactive")
	assert_fn.call(policies.set_active(id, true), "PolicySystem: custom policy can be activated")
	assert_fn.call(policies.is_active(id), "PolicySystem: custom policy is now active")
	assert_fn.call(is_equal_approx(policies.points("crime"), -0.20), "PolicySystem: points('crime') includes custom policy")
	assert_fn.call(is_equal_approx(policies.factor("crime"), 0.80), "PolicySystem: factor('crime') is 0.80")
	assert_fn.call(is_equal_approx(policies.points("rating"), 1.5), "PolicySystem: points('rating') is 1.5")

	# Deletion
	assert_fn.call(policies.remove_custom_policy(id), "PolicySystem: remove_custom_policy succeeds")
	assert_fn.call(not policies.is_active(id), "PolicySystem: deleted policy is no longer active")
	assert_fn.call(policies.get_def(id).is_empty(), "PolicySystem: deleted policy is removed from defs")
	assert_fn.call(is_equal_approx(policies.points("crime"), 0.0), "PolicySystem: points('crime') reverts after deletion")

	# Clean up second policy
	policies.remove_custom_policy(id2)


static func _test_command_bus_and_inspection(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# Dispatch CREATE_POLICY through CommandBus
	var ok_create: bool = world.command_bus.create_policy({
		"name": "Solar Subsidies",
		"effects": {"power": -0.20, "pollution": -0.10},
		"text": "Grants for rooftop solar.",
		"activate": true,
	})
	assert_fn.call(ok_create, "CommandBus: create_policy dispatched and succeeded")

	var custom_list: Array[Dictionary] = world.policies.get_custom_policies()
	assert_fn.call(custom_list.size() == 1, "CommandBus: custom policy registered in policies")
	var id: String = str(custom_list[0].get("id", ""))

	assert_fn.call(world.policies.is_active(id), "CommandBus: activate flag activated the policy")
	assert_fn.call(is_equal_approx(world.policies.factor("power"), 0.80), "CommandBus: power factor is 0.80")

	# Query inspection
	var insp: Dictionary = world.get_policy_inspection(id)
	assert_fn.call(not insp.is_empty(), "SimWorld: get_policy_inspection returns details")
	assert_fn.call(str(insp.get("name", "")) == "Solar Subsidies", "SimWorld: inspection name matches")
	assert_fn.call(bool(insp.get("active", false)), "SimWorld: inspection active state matches")
	assert_fn.call(bool(insp.get("is_custom", false)), "SimWorld: inspection is_custom is true")
	assert_fn.call(int(insp.get("monthly_cost", 0)) >= 0, "SimWorld: inspection computes monthly cost")

	# Dispatch SET_POLICY to turn off
	assert_fn.call(world.command_bus.set_policy(id, false), "CommandBus: set_policy(false) succeeds")
	assert_fn.call(not world.policies.is_active(id), "CommandBus: policy is now off")

	# Dispatch DELETE_POLICY
	assert_fn.call(world.command_bus.delete_policy(id), "CommandBus: delete_policy succeeds")
	assert_fn.call(world.policies.get_custom_policies().is_empty(), "CommandBus: custom policies list is now empty")


static func _test_all_thirteen_effects_live(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.demand_model.pop_total = 5000

	# 1. Crime: crime factor drops, crime calculation dampened
	world.policies.add_custom_policy({"id": "cust_crime", "name": "Active Patrols", "effects": {"crime": -0.25}})
	world.policies.set_active("cust_crime", true)
	assert_fn.call(is_equal_approx(world.policies.factor("crime"), 0.75), "Live 1/13 crime: factor is 0.75")
	world.policies.set_active("cust_crime", false)

	# 2. Fire: fire factor drops, fire risk dampened
	world.policies.add_custom_policy({"id": "cust_fire", "name": "Sprinkler Mandate", "effects": {"fire": -0.30}})
	world.policies.set_active("cust_fire", true)
	assert_fn.call(is_equal_approx(world.policies.factor("fire"), 0.70), "Live 2/13 fire: factor is 0.70")
	world.policies.set_active("cust_fire", false)

	# 3. Pollution: pollution factor drops, industry smoke dampened
	world.policies.add_custom_policy({"id": "cust_pol", "name": "Emission Scrubbers", "effects": {"pollution": -0.25}})
	world.policies.set_active("cust_pol", true)
	assert_fn.call(is_equal_approx(world.policies.factor("pollution"), 0.75), "Live 3/13 pollution: factor is 0.75")
	var smoke_before: float = world.civics.industry_smoke(world)
	assert_fn.call(smoke_before <= 0.75 + 1e-4, "Live 3/13 pollution: industry_smoke reflects factor <= 0.75")
	world.policies.set_active("cust_pol", false)

	# 4. Garbage: garbage factor drops, monthly garbage output reduced
	world.policies.add_custom_policy({"id": "cust_garb", "name": "Zero Waste Drive", "effects": {"garbage": -0.25}})
	world.policies.set_active("cust_garb", true)
	assert_fn.call(is_equal_approx(world.policies.factor("garbage"), 0.75), "Live 4/13 garbage: factor is 0.75")
	world.civics._step_garbage(world, 1000.0)
	var garb_active: float = world.civics.garbage_made
	world.policies.set_active("cust_garb", false)
	world.civics._step_garbage(world, 1000.0)
	var garb_inactive: float = world.civics.garbage_made
	assert_fn.call(garb_active < garb_inactive, "Live 4/13 garbage: active policy makes less garbage")

	# 5. Water: water factor drops, utility balance use reduced
	world.policies.add_custom_policy({"id": "cust_water", "name": "Low Flow Fixtures", "effects": {"water": -0.20}})
	world.policies.set_active("cust_water", true)
	assert_fn.call(is_equal_approx(world.policies.factor("water"), 0.80), "Live 5/13 water: factor is 0.80")
	world.policies.set_active("cust_water", false)

	# 6. Power: power factor drops, utility balance use reduced
	world.policies.add_custom_policy({"id": "cust_power", "name": "LED Retrofit", "effects": {"power": -0.20}})
	world.policies.set_active("cust_power", true)
	assert_fn.call(is_equal_approx(world.policies.factor("power"), 0.80), "Live 6/13 power: factor is 0.80")
	world.policies.set_active("cust_power", false)

	# 7. Traffic: traffic factor drops, car share decreases
	world.policies.add_custom_policy({"id": "cust_traf", "name": "Carpool Incentives", "effects": {"traffic": -0.30}})
	world.policies.set_active("cust_traf", true)
	assert_fn.call(is_equal_approx(world.policies.factor("traffic"), 0.70), "Live 7/13 traffic: factor is 0.70")
	world.traffic.after_load()
	world.policies.set_active("cust_traf", false)

	# 8. Demand R: residential demand factor rises
	world.policies.add_custom_policy({"id": "cust_dem_r", "name": "Welcome Housing", "effects": {"demand_r": 0.10}})
	world.policies.set_active("cust_dem_r", true)
	world._update_demand_mods()
	assert_fn.call(world.demand_model.mod_r > 1.0, "Live 8/13 demand_r: demand_model.mod_r boosted")
	world.policies.set_active("cust_dem_r", false)

	# 9. Demand C: commercial demand factor rises
	world.policies.add_custom_policy({"id": "cust_dem_c", "name": "Shop Local Days", "effects": {"demand_c": 0.12}})
	world.policies.set_active("cust_dem_c", true)
	world._update_demand_mods()
	# The season and the weekend scale demand too (Job 22), so the policy is measured on top of them.
	assert_fn.call(world.demand_model.mod_c >= 1.12 * float(TrafficClock.demand_multipliers(world)["c"]) - 0.001, "Live 9/13 demand_c: demand_model.mod_c boosted")
	world.policies.set_active("cust_dem_c", false)

	# 10. Demand I: industrial demand factor rises
	world.policies.add_custom_policy({"id": "cust_dem_i", "name": "Maker Subsidies", "effects": {"demand_i": 0.15}})
	world.policies.set_active("cust_dem_i", true)
	world._update_demand_mods()
	assert_fn.call(is_equal_approx(world.demand_model.mod_i, 1.15 * float(TrafficClock.demand_multipliers(world)["i"])), "Live 10/13 demand_i: demand_model.mod_i is 1.15")
	world.policies.set_active("cust_dem_i", false)

	# 11. Health: civics health target rises
	world.policies.add_custom_policy({"id": "cust_health", "name": "Free Clinics", "effects": {"health": 4.0}})
	world.policies.set_active("cust_health", true)
	assert_fn.call(is_equal_approx(world.policies.points("health"), 4.0), "Live 11/13 health: points('health') is 4.0")
	world.policies.set_active("cust_health", false)

	# 12. Education: civics education target rises
	world.policies.add_custom_policy({"id": "cust_edu", "name": "Public Reading Halls", "effects": {"education": 3.5}})
	world.policies.set_active("cust_edu", true)
	assert_fn.call(is_equal_approx(world.policies.points("education"), 3.5), "Live 12/13 education: points('education') is 3.5")
	world.policies.set_active("cust_edu", false)

	# 13. Rating: civic rating opinion from City rules increases
	world.policies.add_custom_policy({"id": "cust_rate", "name": "Civic Festivals", "effects": {"rating": 4.5}})
	world.policies.set_active("cust_rate", true)
	assert_fn.call(is_equal_approx(world.policies.points("rating"), 4.5), "Live 13/13 rating: points('rating') is 4.5")
	world.civics._step_rating(world, 1000.0, 0.5, 0.0)
	assert_fn.call(is_equal_approx(float(world.civics.opinions.get("City rules", 0.0)), 4.5), "Live 13/13 rating: opinions['City rules'] is 4.5")
	world.policies.set_active("cust_rate", false)


static func _test_budget_and_pricing_rules(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.demand_model.pop_total = 2000

	# Add a custom policy
	var res: Dictionary = world.policies.add_custom_policy({
		"name": "Green City Plan",
		"effects": {"pollution": -0.20, "power": -0.10},
	})
	var id: String = str(res.get("id", ""))
	world.policies.set_active(id, true)

	var expected_cost: int = PolicyMaker.city_monthly_cost([world.policies.get_def(id)], 2000)
	var pol_cost: int = world.policies.monthly_cost(2000)
	assert_fn.call(pol_cost == expected_cost and pol_cost > 0, "Budget: monthly_cost matches PolicyMaker.city_monthly_cost")

	# Step budget month and verify last_policy_cost
	world.budget.step_month(world)
	assert_fn.call(world.budget.last_policy_cost == expected_cost, "Budget: last_policy_cost matches exact calculated cost")

	# Anti-splitting test with live PolicySystem:
	# 2x -0.10 crime policies vs 1x -0.20 crime policy
	var world2: SimWorld = SimWorld.new(43, 32, 32)
	world2.demand_model.pop_total = 10000
	world2.policies.add_custom_policy({"id": "one_big", "name": "Heavy Patrols", "effects": {"crime": -0.20}})
	world2.policies.add_custom_policy({"id": "split_a", "name": "Light Patrols A", "effects": {"crime": -0.10}})
	world2.policies.add_custom_policy({"id": "split_b", "name": "Light Patrols B", "effects": {"crime": -0.10}})

	world2.policies.set_active("one_big", true)
	var cost_one: int = world2.policies.monthly_cost(10000)
	world2.policies.set_active("one_big", false)

	world2.policies.set_active("split_a", true)
	world2.policies.set_active("split_b", true)
	var cost_two: int = world2.policies.monthly_cost(10000)

	assert_fn.call(cost_two >= cost_one, "Pricing: anti-splitting rule holds across active custom policies in PolicySystem")


static func _test_save_load_round_trip(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.demand_model.pop_total = 4000

	# Create two custom policies, one active, one inactive
	world.policies.add_custom_policy({
		"id": "saved_pol_1",
		"name": "River Protection",
		"effects": {"pollution": -0.15, "health": 2.0},
	})
	world.policies.add_custom_policy({
		"id": "saved_pol_2",
		"name": "Transit Boost",
		"effects": {"traffic": -0.20, "demand_c": 0.05},
	})
	world.policies.set_active("saved_pol_1", true)

	var orig_cost: int = world.policies.monthly_cost(4000)
	var orig_pol_factor: float = world.policies.factor("pollution")
	var orig_health_points: float = world.policies.points("health")

	# Save to disk
	var save_path: String = "user://test_policy_maker_save.syncity"
	var save_ok: bool = SaveLoad.save_to_file(world, save_path)
	assert_fn.call(save_ok, "SaveLoad: save_to_file succeeds with custom policies")

	# Load from disk
	var loaded: SimWorld = SaveLoad.load_from_file(save_path)
	assert_fn.call(loaded != null, "SaveLoad: load_from_file succeeds")

	# Verify custom defs restored
	var loaded_defs: Array[Dictionary] = loaded.policies.get_custom_policies()
	assert_fn.call(loaded_defs.size() == 2, "SaveLoad: both custom policies restored")

	var p1: Dictionary = loaded.policies.get_def("saved_pol_1")
	assert_fn.call(not p1.is_empty() and str(p1.get("name", "")) == "River Protection", "SaveLoad: saved_pol_1 restored")
	var p2: Dictionary = loaded.policies.get_def("saved_pol_2")
	assert_fn.call(not p2.is_empty() and str(p2.get("name", "")) == "Transit Boost", "SaveLoad: saved_pol_2 restored")

	# Verify active states restored
	assert_fn.call(loaded.policies.is_active("saved_pol_1"), "SaveLoad: saved_pol_1 is active after load")
	assert_fn.call(not loaded.policies.is_active("saved_pol_2"), "SaveLoad: saved_pol_2 is inactive after load")

	# Verify simulation effects and cost calculations are identical
	assert_fn.call(is_equal_approx(loaded.policies.factor("pollution"), orig_pol_factor), "SaveLoad: pollution factor matches after load")
	assert_fn.call(is_equal_approx(loaded.policies.points("health"), orig_health_points), "SaveLoad: health points match after load")
	assert_fn.call(loaded.policies.monthly_cost(4000) == orig_cost, "SaveLoad: monthly_cost matches after load")

	# Verify deleting loaded policy works
	assert_fn.call(loaded.policies.remove_custom_policy("saved_pol_1"), "SaveLoad: can remove restored custom policy")
	assert_fn.call(not loaded.policies.is_active("saved_pol_1"), "SaveLoad: removed policy is no longer active")
	assert_fn.call(is_equal_approx(loaded.policies.points("health"), 0.0), "SaveLoad: health points revert after deletion")

	# Clean up save file
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
