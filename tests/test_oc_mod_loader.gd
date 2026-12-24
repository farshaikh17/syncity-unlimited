class_name TestOCModLoader
extends RefCounted
## V3-833 the mod loader loads a mod: the mod loader reads the built-in data and reports the mods,
## scenarios, maps and themes it finds, applies no changes when no mod is enabled, and really loads
## a mod and checks what it changed.

func _load_json(path: String) -> Variant:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	var text: String = f.get_as_text()
	f.close()
	return JSON.parse_string(text)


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

	# Create and enable a test mod that changes a service cost, then check changed() applies it.
	var mod_dir: String = "user://mods/oc_mod_loader_test/"
	DirAccess.make_dir_recursive_absolute(mod_dir)
	var mod_f: FileAccess = FileAccess.open(mod_dir + "mod.json", FileAccess.WRITE)
	mod_f.store_string(JSON.stringify({"id": "oc_mod_loader_test", "name": "OC Mod Loader Test"}))
	mod_f.close()
	var chg_f: FileAccess = FileAccess.open(mod_dir + "changes.json", FileAccess.WRITE)
	chg_f.store_string(JSON.stringify({"services": {"police_station": {"cost": 999}}}))
	chg_f.close()
	ModLoader.choose("oc_mod_loader_test", true)
	ModLoader.read_again()
	var mods2: Array = ModLoader.list_mods()
	var found: bool = false
	for m_v: Variant in mods2:
		var m: Dictionary = m_v as Dictionary
		if str(m.get("id", "")) == "oc_mod_loader_test":
			found = true
			assert_fn.call(bool(m.get("enabled", false)), "Mod loader: test mod is enabled")
	assert_fn.call(found, "Mod loader: test mod is listed")

	var base_services: Variant = _load_json("res://services.json")
	var changed: Variant = ModLoader.changed("services", base_services.duplicate())
	var ps: Dictionary = (changed as Dictionary)["police_station"] as Dictionary
	assert_fn.call(int(ps.get("cost", -1)) == 999, "Mod loader: mod changes police_station cost to 999")

	# Clean up the test mod.
	ModLoader.choose("oc_mod_loader_test", false)
	ModLoader.read_again()
	var f: FileAccess = FileAccess.open(mod_dir + "changes.json", FileAccess.WRITE)
	f.close()
	var mf: FileAccess = FileAccess.open(mod_dir + "mod.json", FileAccess.WRITE)
	mf.close()
	DirAccess.remove_absolute(mod_dir + "changes.json")
	DirAccess.remove_absolute(mod_dir + "mod.json")
	DirAccess.remove_absolute(mod_dir)

	assert_fn.call(ModLoader.errors is Array, "Mod loader: errors is a list")
