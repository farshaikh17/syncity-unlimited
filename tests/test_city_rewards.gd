class_name TestCityRewards
extends RefCounted
## Tests for extended sim/achievements.gd and sim/wide_world.gd:
## reward recording, no building locks/unlocks, cheat lock, save/load, and legacy saves.

static func run(assert_fn: Callable) -> void:
	_test_reward_grant_and_no_building_lock(assert_fn)
	_test_cheat_city_gets_no_rewards(assert_fn)
	_test_save_load_and_legacy_migration(assert_fn)


static func _test_reward_grant_and_no_building_lock(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var start_funds: int = world.funds
	var start_milestone_keys: Dictionary = world.milestones.unlocked_keys.duplicate()
	var start_unlocked_milestones: Array[String] = world.milestones.unlocked_milestones.duplicate()

	world.demand_model.pop_total = 120
	world.month_count = 3
	world.wide.achievements.evaluate(world)

	assert_fn.call(world.wide.achievements.is_unlocked("first_town"), "Job23: first_town unlocks at 120 population")
	assert_fn.call(int(world.wide.achievements.unlock_months.get("first_town", -1)) == 3, "Job23: unlock month recorded as month 3")
	assert_fn.call(world.wide.achievements.has_claimed_reward("first_town"), "Job23: first_town reward marked claimed")
	assert_fn.call(world.wide.achievements.total_grants_earned > 0, "Job23: cash grant recorded in total_grants_earned")
	assert_fn.call(world.funds == start_funds + world.wide.achievements.total_grants_earned, "Job23: cash grant added to world.funds")
	assert_fn.call(world.wide.achievements.recent_unlocks.size() >= 1, "Job23: recent_unlocks captures newly earned achievement")

	# Achievements and rewards must NEVER lock or unlock any building.
	assert_fn.call(AchievementSystem.LOCKS_BUILDINGS == false, "Job23: LOCKS_BUILDINGS constant is false")
	assert_fn.call(world.milestones.unlocked_keys == start_milestone_keys, "Job23: milestone building unlocks unchanged")
	assert_fn.call(world.milestones.unlocked_milestones == start_unlocked_milestones, "Job23: unlocked_milestones unchanged")

	# Re-evaluating must not double-pay the grant.
	var funds_after_first: int = world.funds
	world.wide.achievements.evaluate(world)
	assert_fn.call(world.funds == funds_after_first, "Job23: second evaluate does not double-pay grant")

	# Summary and secret hiding check.
	var sum: Dictionary = world.wide.achievements.summary(world)
	assert_fn.call(int(sum["unlocked_count"]) >= 1, "Job23: summary unlocked_count reflects earned achievement")
	assert_fn.call(bool(sum["locks_buildings"]) == false, "Job23: summary reports locks_buildings == false")
	var secret_prog: Dictionary = world.wide.achievements.progress_for(world, "secret_pigeon_parliament")
	assert_fn.call(str(secret_prog.get("name", "")) == "Secret Achievement", "Job23: unearned secret achievement hides its real name")


static func _test_cheat_city_gets_no_rewards(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(99, 32, 32)
	world.cheats.used = true
	var start_funds: int = world.funds
	world.demand_model.pop_total = 500
	world.wide.achievements.evaluate(world)
	assert_fn.call(not world.wide.achievements.is_unlocked("first_town"), "Job23: cheat city earns no achievements")
	assert_fn.call(world.funds == start_funds, "Job23: cheat city receives no grant funds")


static func _test_save_load_and_legacy_migration(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(77, 32, 32)
	world.demand_model.pop_total = 150
	world.month_count = 5
	world.wide.achievements.evaluate(world)

	var saved: Dictionary = SaveLoad.save_to_dict(world)
	var loaded: SimWorld = SaveLoad.load_from_dict(saved)
	assert_fn.call(loaded.wide.achievements.is_unlocked("first_town"), "Job23: unlocked achievement survives save/load")
	assert_fn.call(int(loaded.wide.achievements.unlock_months.get("first_town", -1)) == 5, "Job23: unlock month survives save/load")
	assert_fn.call(loaded.wide.achievements.has_claimed_reward("first_town"), "Job23: claimed reward survives save/load")
	assert_fn.call(loaded.wide.achievements.total_grants_earned == world.wide.achievements.total_grants_earned, "Job23: total_grants_earned survives save/load")

	# Legacy save (has wide["achievements"] array but no wide["achievement_records"]).
	var legacy_saved: Dictionary = saved.duplicate(true)
	var wide_dict: Dictionary = legacy_saved["runtime"]["wide"] as Dictionary
	wide_dict.erase("achievement_records")
	wide_dict["achievements"] = ["first_town", "small_town"]
	legacy_saved["runtime"]["wide"] = wide_dict

	var old_city: SimWorld = SaveLoad.load_from_dict(legacy_saved)
	assert_fn.call(old_city.wide.achievements.is_unlocked("first_town"), "Job23: legacy save preserves unlocked first_town")
	assert_fn.call(old_city.wide.achievements.is_unlocked("small_town"), "Job23: legacy save preserves unlocked small_town")
	assert_fn.call(int(old_city.wide.achievements.unlock_months.get("first_town", 0)) == -1, "Job23: legacy unlock gets month -1")
	assert_fn.call(old_city.wide.achievements.has_claimed_reward("first_town"), "Job23: legacy unlock marked claimed to avoid retroactive cash")
