# NOT RUN — Worker 5 (Syncity Unlimited, branch claude/final).
# Project path: tests/test_policies_ordinances.gd
# Checked against real files on branch claude/final; not executed in Godot.
class_name TestPoliciesOrdinances
extends RefCounted
## Tests for pre-start founding ordinances, hard conflicts (mutually exclusive rules),
## soft clashes (rules working against each other), toggle previews, noticeable effect summaries,
## and save/load backwards compatibility in sim/policies.gd + data/policies.json.


static func run(assert_fn: Callable) -> void:
	_test_world_integration(assert_fn)
	_test_starter_ordinances_before_start(assert_fn)
	_test_hard_conflicts(assert_fn)
	_test_soft_clashes_and_costs(assert_fn)
	_test_preview_and_effect_summary(assert_fn)
	_test_existing_cost_and_group_invariants(assert_fn)
	_test_save_load_and_old_save_compat(assert_fn)


static func _test_starter_ordinances_before_start(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var pol: PolicySystem = world.policies

	var starters: Array[Dictionary] = pol.starter_defs()
	assert_fn.call(starters.size() >= 15, "Policies: at least 15 founding starter ordinances exist")
	for d: Dictionary in starters:
		var id: String = str(d.get("id", ""))
		assert_fn.call(pol.is_starter(id), "Policies: starter_defs entry %s has is_starter == true" % id)
		assert_fn.call(pol.is_available(id, 0, true), "Policies: starter %s is available at 0 population" % id)

	# Apply pre-start policies before the game unpauses, including a conflicting pair and an unknown id.
	var res: Dictionary = pol.apply_starting_policies([
		"neighbourhood_watch",
		"night_quiet",
		"off_peak_freight",
		"does_not_exist",
	])
	var applied: Array = res.get("applied", []) as Array
	var skipped_unknown: Array = res.get("skipped_unknown", []) as Array
	var skipped_conflicts: Array = res.get("skipped_conflicts", []) as Array
	assert_fn.call(applied.has("neighbourhood_watch") and applied.has("night_quiet"), "Policies: valid pre-start ordinances applied")
	assert_fn.call(not applied.has("off_peak_freight"), "Policies: conflicting pre-start ordinance skipped")
	assert_fn.call(skipped_unknown.has("does_not_exist"), "Policies: unknown pre-start ordinance recorded")
	assert_fn.call(skipped_conflicts.size() == 1, "Policies: conflicting pre-start ordinance reported")
	assert_fn.call(pol.is_active("night_quiet") and not pol.is_active("off_peak_freight"), "Policies: first choice kept when pre-start pair conflicts")


static func _test_hard_conflicts(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(43, 32, 32)
	var pol: PolicySystem = world.policies

	# Symmetry check on defined hard conflicts.
	assert_fn.call(pol.conflicts_for("night_quiet").has("off_peak_freight"), "Policies: night_quiet conflicts with off_peak_freight")
	assert_fn.call(pol.conflicts_for("off_peak_freight").has("night_quiet"), "Policies: off_peak_freight conflicts with night_quiet")
	assert_fn.call(pol.conflicts_for("street_lighting_upgrade").has("night_sign_dimming"), "Policies: street_lighting_upgrade conflicts with night_sign_dimming")
	assert_fn.call(pol.conflicts_for("curfew").has("tourism_ads"), "Policies: curfew conflicts with tourism_ads")
	assert_fn.call(pol.conflicts_for("car_free_streets").has("industrial_export_rebates"), "Policies: car_free_streets conflicts with industrial_export_rebates")

	# Default set_active refuses conflicting activation and reports a clear error.
	assert_fn.call(pol.set_active("street_lighting_upgrade", true), "Policies: street_lighting_upgrade turns on")
	assert_fn.call(pol.active_conflicts_for("night_sign_dimming").has("street_lighting_upgrade"), "Policies: active_conflicts_for finds active opponent")
	assert_fn.call(not pol.set_active("night_sign_dimming", true), "Policies: conflicting night_sign_dimming refused by default")
	assert_fn.call(not pol.get_last_conflict_error().is_empty(), "Policies: refusal sets human-readable last_conflict_error")
	assert_fn.call(pol.is_active("street_lighting_upgrade") and not pol.is_active("night_sign_dimming"), "Policies: active set unchanged after refusal")

	# Replacing conflicts switches the opponent off and activates the new rule.
	var replaced: Array[String] = pol.set_active_replacing_conflicts("night_sign_dimming")
	assert_fn.call(replaced.size() == 1 and replaced[0] == "street_lighting_upgrade", "Policies: set_active_replacing_conflicts returns replaced rule")
	assert_fn.call(pol.is_active("night_sign_dimming") and not pol.is_active("street_lighting_upgrade"), "Policies: replacement swapped active rules cleanly")


static func _test_soft_clashes_and_costs(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(44, 32, 32)
	world.milestones.enforce_unlocks = false
	var pol: PolicySystem = world.policies

	# Single rule active: zero clash cost and pure base effects.
	assert_fn.call(pol.set_active("tourist_tax", true), "Policies: tourist_tax turns on")
	assert_fn.call(pol.active_clashes(1000).is_empty(), "Policies: no clashes with only one side active")
	assert_fn.call(pol.clash_monthly_cost(1000) == 0, "Policies: clash_monthly_cost is 0 with one side active")
	var base_cost_tax: int = PolicySystem.monthly_cost_of(pol.get_def("tourist_tax"), 1000)
	var base_cost_ads: int = PolicySystem.monthly_cost_of(pol.get_def("tourism_ads"), 1000)

	# Turning on opposing rule triggers soft clash (both stay active, friction cost + net effect drag).
	assert_fn.call(pol.set_active("tourism_ads", true), "Policies: tourism_ads turns on alongside tourist_tax")
	var clashes: Array[Dictionary] = pol.active_clashes(1000)
	assert_fn.call(clashes.size() == 1, "Policies: tourist_tax + tourism_ads records exactly 1 deduplicated clash")
	var clash_cost: int = pol.clash_monthly_cost(1000)
	assert_fn.call(clash_cost == 32, "Policies: clash friction cost is 8 * 1 * 4 = 32 at 1,000 pop")
	assert_fn.call(pol.monthly_cost(1000) == base_cost_tax + base_cost_ads + clash_cost, "Policies: monthly_cost adds clash friction cost")

	# Net effects reflect both rules plus clash penalty:
	# demand_c: -0.05 (tourist_tax) + 0.10 (tourism_ads) - 0.04 (clash) = +0.01
	# rating: +1.5 (tourist_tax) - 1.5 (clash) = 0.0
	assert_fn.call(is_equal_approx(pol.points("demand_c"), 0.01), "Policies: soft clash reduces net demand_c to +0.01")
	assert_fn.call(is_equal_approx(pol.points("rating"), 0.0), "Policies: soft clash cancels tourist_tax rating bonus")

	# Live simulation reads the clashed demand_c and monthly budget cost.
	world.demand_model.pop_total = 1000
	world._update_demand_mods()
	var expected_c: float = (1.01 + world.services.sum_bonus("demand_c")) * float(TrafficClock.demand_multipliers(world)["c"])
	assert_fn.call(is_equal_approx(world.demand_model.mod_c, expected_c), "Policies: SimWorld demand_model.mod_c reflects clashed policy factor and current time of day")
	world.budget.step_month(world)
	assert_fn.call(world.budget.last_policy_cost == pol.monthly_cost(1000), "Policies: BudgetSystem bills total policy cost including clash friction")

	# Switching one side off removes the clash cleanly.
	pol.set_active("tourism_ads", false)
	assert_fn.call(pol.active_clashes(1000).is_empty(), "Policies: clash clears when one side turns off")
	assert_fn.call(pol.clash_monthly_cost(1000) == 0, "Policies: clash cost returns to 0")
	assert_fn.call(is_equal_approx(pol.points("rating"), 1.5), "Policies: rating bonus returns to +1.5")


static func _test_preview_and_effect_summary(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(45, 32, 32)
	var pol: PolicySystem = world.policies
	pol.set_active("move_here", true)

	# Preview enabling a soft-clashing rule does not mutate active state.
	var prev_clash: Dictionary = pol.preview_toggle("luxury_property_levy", true, 1000)
	assert_fn.call(bool(prev_clash.get("ok", false)), "Policies: preview_toggle allows soft-clashing rule")
	assert_fn.call((prev_clash.get("new_clashes", []) as Array).size() == 1, "Policies: preview_toggle predicts 1 new clash")
	assert_fn.call(int(prev_clash.get("cost_delta", 0)) > PolicySystem.monthly_cost_of(pol.get_def("luxury_property_levy"), 1000), "Policies: preview_toggle cost_delta includes clash friction")
	assert_fn.call(not pol.is_active("luxury_property_levy"), "Policies: preview_toggle does not mutate active rules")

	# Preview enabling a hard-conflicting rule flags ok == false and lists the conflict.
	pol.set_active("night_quiet", true)
	var prev_conf: Dictionary = pol.preview_toggle("off_peak_freight", true, 1000)
	assert_fn.call(not bool(prev_conf.get("ok", true)), "Policies: preview_toggle flags hard conflict with ok == false")
	assert_fn.call((prev_conf.get("conflicts", []) as Array).has("night_quiet"), "Policies: preview_toggle lists active hard conflict")

	# Effect summary provides plain-English noticeable lines including active clashes.
	pol.set_active("luxury_property_levy", true)
	var summary: Dictionary = pol.effect_summary(1000)
	assert_fn.call(int(summary.get("active_count", 0)) == 3, "Policies: effect_summary reports active_count == 3")
	assert_fn.call(int(summary.get("clash_cost", 0)) > 0, "Policies: effect_summary reports positive clash_cost")
	var noticeable: Array = summary.get("noticeable", []) as Array
	assert_fn.call(not noticeable.is_empty(), "Policies: effect_summary produces noticeable effect lines")
	var saw_clash_line: bool = false
	for line_v: Variant in noticeable:
		if str(line_v).begins_with("Clash:"):
			saw_clash_line = true
	assert_fn.call(saw_clash_line, "Policies: effect_summary includes plain-English clash warning")


static func _test_existing_cost_and_group_invariants(assert_fn: Callable) -> void:
	var pol: PolicySystem = PolicySystem.new()
	var groups_seen: Array[String] = []
	for d: Dictionary in pol.defs:
		if groups_seen.is_empty() or groups_seen.back() != str(d["group"]):
			groups_seen.append(str(d["group"]))
	assert_fn.call(pol.defs.size() >= 59, "Policies: all 59+ rules still present")
	assert_fn.call(groups_seen.size() == 5, "Policies: all 5 groups remain contiguous")

	# Existing TestGoosePolicies cost pair stays untouched.
	pol.set_active("neighbourhood_watch", true)
	pol.set_active("speed_cameras", true)
	assert_fn.call(pol.monthly_cost(1000) == 20, "Policies: neighbourhood_watch + speed_cameras monthly_cost remains 20")


static func _test_save_load_and_old_save_compat(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(46, 32, 32)
	world.milestones.enforce_unlocks = false
	world.policies.set_active("tourist_tax", true)
	world.policies.set_active("tourism_ads", true)

	var save_dict: Dictionary = SaveLoad.save_to_dict(world)
	var loaded: SimWorld = SaveLoad.load_from_dict(save_dict)
	assert_fn.call(loaded != null, "Policies: save_to_dict/load_from_dict succeeds")
	assert_fn.call(loaded.policies.active_clashes(1000).size() == 1, "Policies: loaded world restores active clashes")
	assert_fn.call(loaded.policies.monthly_cost(1000) == world.policies.monthly_cost(1000), "Policies: loaded world matches monthly_cost")
	assert_fn.call(loaded.state_hash() == world.state_hash(), "Policies: loaded world keeps identical state_hash")

	# Simulate an old save created before Worker 5 (missing _active_clashes and _last_conflict_error).
	var old_save: Dictionary = save_dict.duplicate(true)
	var rt: Dictionary = old_save.get("runtime", {}) as Dictionary
	var pol_data: Dictionary = rt.get("policies", {}) as Dictionary
	pol_data.erase("_active_clashes")
	pol_data.erase("_last_conflict_error")
	var loaded_old: SimWorld = SaveLoad.load_from_dict(old_save)
	assert_fn.call(loaded_old != null, "Policies: old save without new policy fields loads cleanly")
	assert_fn.call(loaded_old.policies.active_clashes(1000).size() == 1, "Policies: old save rebuilds active clashes on after_load")
	assert_fn.call(is_equal_approx(loaded_old.policies.points("demand_c"), 0.01), "Policies: old save rebuilds clashed totals on after_load")


static func _test_world_integration(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	CityOptions.apply(world, {"starting_policies": ["night_quiet", "off_peak_freight"]})
	assert_fn.call(world.policies.is_active("night_quiet"), "Starting options activate founding ordinance")
	assert_fn.call(not world.policies.is_active("off_peak_freight"), "Starting options reject conflicting ordinance")
	var inspection: Dictionary = world.get_policy_inspection("off_peak_freight")
	assert_fn.call(not inspection.get("can_activate", true) and inspection.get("active_conflicts", []).has("night_quiet"), "Inspection exposes conflict")
	assert_fn.call(not world.command_bus.set_policy("off_peak_freight", true), "Command refuses conflict without confirmation")
	assert_fn.call(world.command_bus.set_policy("off_peak_freight", true, true), "Explicit command replaces conflict")
	assert_fn.call(world.policies.is_active("off_peak_freight") and not world.policies.is_active("night_quiet"), "Replacement updates actual active rules")
