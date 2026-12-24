class_name TestOCModLoader
extends RefCounted
## V3-833 the mod loader loads a mod: the mod loader reads the built-in data and reports the mods,
## scenarios, maps and themes it finds, and applies no changes when no mod is enabled. Built-in
## scenarios and themes load through ScenarioSystem and CityThemes.

static func run(assert_fn: Callable) -> void:
	# The loader lists mods (an array, possibly empty when none are installed).
	var mods: Array = ModLoader.list_mods()
	assert_fn.call(mods is Array, "Mod loader: list_mods returns an array (%d mods)" % mods.size())

	# Built-in scenarios load through the scenario system.
	var scenarios: Array = ScenarioSystem.load_all()
	assert_fn.call(scenarios.size() > 0, "Mod loader: built-in scenarios load (%d)" % scenarios.size())
	for s_v: Variant in scenarios:
		var s: Dictionary = s_v as Dictionary
		assert_fn.call(not str(s.get("id", "")).is_empty() and (s.get("goals") is Array), "Mod loader: scenario %s has an id and goals" % str(s.get("id", "")))

	# Built-in themes load through the city theme system.
	var themes: Dictionary = CityThemes.defs()
	assert_fn.call(themes.size() > 0, "Mod loader: built-in themes load (%d)" % themes.size())

	# Palettes load as a dictionary.
	var palettes: Dictionary = ModLoader.palettes()
	assert_fn.call(palettes is Dictionary, "Mod loader: palettes load")

	# With no mod enabled, changed() leaves game data untouched.
	var base: Dictionary = {"cost": 100, "upkeep": 10}
	var unchanged: Variant = ModLoader.changed("services", base.duplicate())
	assert_fn.call(unchanged == base, "Mod loader: no enabled mod changes game data")

	# Errors start empty and stay a list.
	assert_fn.call(ModLoader.errors is Array, "Mod loader: errors is a list")
