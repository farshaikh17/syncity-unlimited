extends RefCounted


static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(42, 32, 32)
	var a: AchievementSystem = w.wide.achievements
	w.funds = 2_000_000
	a.evaluate(w)
	check.call(a.is_unlocked("treasury_1m"), "Clean city earns a real trophy")
	check.call(a.award_scenario(w, "clean_test"), "A clean scenario completion awards its trophy")
	var earned: Array[String] = a.unlocked.duplicate()
	var panel: CheatPanel = CheatPanel.new()
	panel.setup(w, null, null)
	panel.toggle_visible()
	check.call(panel._eligibility.text.contains("permanently blocks new achievements") and not w.cheats.used, "Cheats explains effect before first use")
	var lasting: CheckBox = panel._checks["lasting"]
	lasting.button_pressed = true
	check.call(w.cheats.used and not w.options.resources_run_out and panel._eligibility.text.contains("permanently disabled"), "Unlimited deposits via the cheat menu permanently marks the city")
	lasting.button_pressed = false
	check.call(w.cheats.has_used() and w.options.resources_run_out, "Turning a cheat back off does not restore eligibility")
	a.evaluate(w)
	check.call(a.unlocked == earned and not a.award_scenario(w, "practice_test"), "Both normal and scenario trophies are blocked, earned trophies remain")
	var copy: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(copy.cheats.has_used() and copy.wide.achievements.unlocked == earned and not copy.wide.achievements.award_scenario(copy, "practice_after_load"), "Achievement lock and trophies survive reload")
	var legacy: Dictionary = SaveLoad.save_to_dict(SimWorld.new(42,32,32))
	legacy["runtime"]["cheats"]["unlimited_money"] = true
	legacy["runtime"]["cheats"].erase("used")
	copy = SaveLoad.load_from_dict(legacy)
	check.call(copy.cheats.used, "A legacy active cheat is not treated as a clean city")
	legacy["runtime"].erase("cheats")
	copy = SaveLoad.load_from_dict(legacy)
	check.call(not copy.cheats.has_used(), "Legacy clean cities remain eligible")
	var other: SimWorld = SimWorld.new(42,32,32)
	CityOptions.set_value(other,"unlimited_money",true)
	CityOptions.set_value(other,"unlimited_money",false)
	check.call(other.cheats.has_used() and not other.wide.achievements.award_scenario(other,"settings_test"), "Unlimited money through settings also permanently blocks trophies")
	panel.free()
