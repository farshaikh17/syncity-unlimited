JOB POLICIES CONNECT — Worker 5 (NOT RUN)

Status: NOT RUN (Godot is not available in Worker 5; every class, method, property, and JSON key was checked statically against GitHub farshaikh17/syncity-unlimited branch claude/final. Never assume it runs until the connecting AI runs Godot tests.)

# 1. Files Delivered (Syncity queue / Results 2 / GAME_CODE / JOB POLICIES)
- policies.gd -> Project path: sim/policies.gd (replaces existing file; extends PolicySystem in place with zero duplicate classes).
- policies.json -> Project path: data/policies.json (replaces existing file; preserves all 59 existing IDs and 5 contiguous groups Safety, Environment, People, Money, Traffic; adds starter: true on 20 founding ordinances with population: 0, 4 symmetric hard-conflict pairs in conflicts_with, and 10 symmetric soft-clash pairs in clashes_with).
- test_policies_ordinances.gd -> Project path: tests/test_policies_ordinances.gd (new test suite matching tests/test_goose_policies.gd and tests/test_policy_maker_live.gd; auto-discovered by tests/test_runner.gd lines 47-53).

# 2. Exact Lines in Existing Files to Connect (branch claude/final)

## A. sim/sim_world.gd
- Lines 796-809 (_handle_set_policy):
- Replace line 800 (if on and demand_model.pop_total < int(def.get("population", 0)) and milestones.enforce_unlocks:) with:
if on and not policies.is_available(id, demand_model.pop_total, milestones.enforce_unlocks):
- Replace line 802 (if not policies.set_active(id, on): return false) with:
var replace_conflicts: bool = bool(payload.get("replace_conflicts", false))
if not policies.set_active(id, on, replace_conflicts):
    var conflict_err: String = policies.get_last_conflict_error()
    return _fail_action(conflict_err) if not conflict_err.is_empty() else false
- Lines 839-858 (get_policy_inspection):
- Update line 857 ("can_activate") to:
"can_activate": policies.is_available(id, pop, milestones.enforce_unlocks) and policies.active_conflicts_for(id).is_empty(),
- Add keys to the returned dictionary:
"starter": policies.is_starter(id),
"conflicts_with": policies.conflicts_for(id),
"active_conflicts": policies.active_conflicts_for(id),
"clashes_with": policies.clashes_for(id),
"active_clashes": policies.active_clashes(pop),

## B. sim/command_bus.gd
- Lines 91-92 (set_policy):
- Extend signature (backwards-compatible default false):
func set_policy(policy_id: String, on: bool, replace_conflicts: bool = false) -> bool:
    return dispatch(CommandType.SET_POLICY, {"id": policy_id, "on": on, "replace_conflicts": replace_conflicts})

## C. sim/city_options.gd & scripts/main.gd (Pre-Start Founding Ordinances)
- sim/city_options.gd lines 14-18 (DEFAULTS):
- Add "starting_policies": [] to DEFAULTS (or store player's pre-start picks on MainMenu.new_city_options["starting_policies"]).
- scripts/main.gd immediately after line 632 (CityOptions.apply(world, MainMenu.new_city_options)):
- Call:
var start_pols: Array = MainMenu.new_city_options.get("starting_policies", []) as Array
if not start_pols.is_empty():
    world.policies.apply_starting_policies(start_pols)
    world.road_graph.set_lights_mult(world.policies.factor("junction_capacity"))
    world._update_demand_mods()

## D. sim/budget.gd
- Line 167 (last_policy_cost = world.policies.monthly_cost(world.demand_model.pop_total) + world.wide.districts.monthly_policy_cost()):
- NO CHANGE REQUIRED. PolicySystem.monthly_cost() already includes clash_monthly_cost(population) (0 when no clashes are active).

## E. sim/save_load.gd
- Lines 11-15 (RUNTIME_SKIP):
- Recommended: add "_active_clashes" and "_last_conflict_error" to RUNTIME_SKIP so runtime caches are not serialized into save files. (Even without this edit, after_load() rebuilds both cleanly.)

## F. ui/budget_panel.gd (Optional UI surfacing)
- Line 343 (_rules_summary): when pol.active_clashes(pop).size() > 0, append clash count and UiTheme.money(pol.clash_monthly_cost(pop)).
- Line 391 (_refresh_rules): replace pop < unlock_pop with not pol.is_available(id, pop, _sim_world.milestones.enforce_unlocks).
- Line 393: use pol.preview_toggle(id, not pol.is_active(id), pop) to show conflicts, clash warnings, and net cost delta on each policy card.

## G. tests/test_runner.gd
- Lines 47-53 (_find_test_files): NO CHANGE REQUIRED. Every res://tests/test_*.gd file is auto-discovered and executed via script.call("run", _assert_true).

# 3. Summary of New Rules & Interactions
- 20 Starter / Founding Ordinances (starter: true, population: 0 across all 5 groups): neighbourhood_watch, smoke_alarms, street_lighting_upgrade, industrial_safety_board, recycling, water_meters, energy_saving, plant_trees, free_clinics, smoking_ban, school_meals, night_quiet, business_grants, move_here, industrial_export_rebates, artisan_market_charter, night_sign_dimming, car_sharing, off_peak_freight, cycle_lanes.
- 4 Hard-Conflict Pairs (mutually exclusive):
- night_quiet <-> off_peak_freight (both starter)
- street_lighting_upgrade <-> night_sign_dimming (both starter)
- curfew <-> tourism_ads
- car_free_streets <-> industrial_export_rebates
- 10 Soft-Clash Pairs (can both be on, but add friction cost + counteracting effects):
- tourist_tax <-> tourism_ads (+8/1000, -4% shop demand, -1.5 rating)
- clean_air <-> industrial_export_rebates (+12/1000, -5% industry demand, -1.0 rating)
- clean_smokestack_filters <-> industrial_export_rebates (+10/1000, -4% industry demand, -1.0 rating)
- paid_parking <-> small_business_grants (+6/1000, -4% shop demand, -1.0 rating)
- green_belt_ring <-> move_here (+10/1000, -5% home demand, -1.5 rating)
- heritage_protection <-> first_home_welcome_grant (+8/1000, -4% home demand, -1.0 rating)
- curfew <-> artisan_market_charter (+6/1000, -4% shop demand, -1.5 rating)
- fair_pay <-> business_grants (+6/1000, -2% shop demand, -2% industry demand)
- luxury_property_levy <-> move_here (+5/1000, -3% home demand, -1.0 rating)
- speed_cameras <-> tourism_ads (+4/1000, -2% shop demand, -1.0 rating)

# 4. What Is Saved With the City & Old Save Compatibility
- Saved in runtime["policies"] via SaveLoad._dump_object(world.policies) (sim/save_load.gd:362): active (Array[String]), stamp_duty_rate (int), stamp_duty_pending (int), custom_defs (Array[Dictionary]).
- defs is in SaveLoad.RUNTIME_SKIP and is always loaded fresh from res://data/policies.json.
- Old saved cities: SaveLoad._restore_object (sim/save_load.gd:467-478) only restores keys present in the save file, so missing new fields keep safe defaults. SaveLoad._restore_runtime calls world.policies.after_load() (line 405) and world.policies.refresh_totals() (line 444), which automatically recompute _totals and _active_clashes from the saved active IDs against the updated policies.json. Old saves never crash even if they previously had two now-conflicting rules enabled.

# 5. Verification Steps for the Connecting AI
- Copy the 3 files to their project paths and apply the sim/sim_world.gd, sim/command_bus.gd, and scripts/main.gd edits above.
- Run: godot --headless --path . --script res://tests/test_runner.gd
- Confirm TestGoosePolicies, TestGooseSavePolicies, TestPolicyMakerLive, TestNightContent, TestCityHall, TestTimedLights, and the new TestPoliciesOrdinances all pass.
