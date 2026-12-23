extends RefCounted
## V3-220 Outside mods: off until switched on, data only, and a broken or nasty mod changes nothing.

const DIR: String = "user://mods/zz_test_mod"
const CHOICE: String = "user://test_mods_choice.json"


static func run(assert_fn: Callable) -> void:
	ModLoader.active_ids = []
	ModLoader.read_again()
	_off_by_default(assert_fn)
	_choice(assert_fn)
	_changes(assert_fn)
	_broken(assert_fn)
	_nothing_is_loaded(assert_fn)
	_city_without_its_mod(assert_fn)
	_failed_start(assert_fn)
	_page(assert_fn)
	_use({}, false)
	for file_name: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file_name))
	DirAccess.remove_absolute(DIR)
	DirAccess.remove_absolute(CHOICE)


## Writes a mod with these files and switches it on.
static func _use(files: Dictionary, on: bool = true) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for file_name: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file_name))
	files["mod.json"] = files.get("mod.json", {"id": "zz_test", "name": "Test"})
	for file_name: String in files:
		var f: FileAccess = FileAccess.open(DIR.path_join(file_name), FileAccess.WRITE)
		f.store_string(files[file_name] if files[file_name] is String else JSON.stringify(files[file_name]))
		f.close()
	var ids: Array[String] = []
	if on:
		ids.append("zz_test")
	ModLoader.active_ids = ids
	ModLoader.read_again()


static func _off_by_default(assert_fn: Callable) -> void:
	var on: int = 0
	for mod: Dictionary in ModLoader.list_mods():
		on += 1 if bool(mod["enabled"]) else 0
	assert_fn.call(not ModLoader.list_mods().is_empty() and on == 0, "Mods: every mod is off until the player switches it on")
	assert_fn.call(not BuildingRegistry.new().definitions.has("mod_corner_bakery"), "Mods: a mod that is off adds nothing")


static func _choice(assert_fn: Callable) -> void:
	ModLoader.choose("example_mod", true, CHOICE)
	assert_fn.call(ModLoader.read_choice(CHOICE) == (["example_mod"] as Array[String]), "Mods: the choice is remembered")
	assert_fn.call(ModLoader.needs_restart(CHOICE), "Mods: a new choice asks for a restart")
	ModLoader.choose("example_mod", false, CHOICE)
	assert_fn.call(ModLoader.read_choice(CHOICE).is_empty() and not ModLoader.needs_restart(CHOICE), "Mods: and can be taken back")


static func _changes(assert_fn: Callable) -> void:
	var cost: int = int(ServicesSystem.new(16, 16).get_def("police_station")["cost"])
	_use({"changes.json": {
		"services": {"police_station": {"cost": cost / 2, "name": "Police Post", "size": [6, 6], "radius_tiles": 5000}, "death_star": {"cost": 1}},
		"tuning": {"economy": {"starting_funds": 80000, "default_tax_rate": "free"}, "time": {"ticks_per_month": 0}, "traffic": {"cars_per_trips": 0.6}},
		"buildings": {"zz_none": {"jobs": 5}}, "secrets": {"a": 1},
	}})
	var services: ServicesSystem = ServicesSystem.new(16, 16)
	var def: Dictionary = services.get_def("police_station")
	assert_fn.call(int(def["cost"]) == cost / 2 and str(def["name"]) == "Police Post", "Mods: prices and names can change")
	assert_fn.call((def["size"] as Array).size() == 2 and int((def["size"] as Array)[0]) == 2 and int(def["radius_tiles"]) == 24, "Mods: sizes stay, and a wild number is refused")
	assert_fn.call(not services.has_def("death_star"), "Mods: changes can't add things that don't exist")
	var tuning: Dictionary = Tuning.load_from_file()
	assert_fn.call(int((tuning["economy"] as Dictionary)["starting_funds"]) == 80000, "Mods: the starting money can change")
	assert_fn.call(int((tuning["time"] as Dictionary)["ticks_per_month"]) == 30 and int((tuning["traffic"] as Dictionary)["cars_per_trips"]) == 6 and int((tuning["economy"] as Dictionary)["default_tax_rate"]) == 9, "Mods: numbers that would break the game are refused")
	BuildingRegistry.new()
	assert_fn.call(ModLoader.errors.size() >= 6, "Mods: every refused change is listed (%d)" % ModLoader.errors.size())
	var world: SimWorld = SimWorld.new(3, 64, 64)
	world.tick(60)
	assert_fn.call(world.month_count == 2, "Mods: a city runs with changed numbers")
	_use({}, false)
	assert_fn.call(int(ServicesSystem.new(16, 16).get_def("police_station")["cost"]) == cost, "Mods: switched off, the old price is back")


static func _broken(assert_fn: Callable) -> void:
	_use({
		"buildings.json": [5, null, {"id": "a"}, {"id": "zz_b", "name": "B", "zone": "commercial", "size": ["x", {}]}, {"id": "zz_c", "name": "C", "zone": "commercial", "size": [1, 1], "jobs": 1e30}, {"id": "zz_ok", "name": "OK", "zone": "commercial", "size": [1, 1], "jobs": 5}],
		"policies.json": {"not": "a list"}, "changes.json": "[1, 2", "styles.json": {"palettes": {"brick": "red", "stone": ["#zzz", "#aabbcc"]}},
		"themes.json": [{"id": "zz_t", "name": "T", "palettes": 7}], "achievements.json": [{"id": "x"}],
		"scenarios.json": [{"id": "zz_s", "name": "S", "goals": [{"stat": "population"}]}, {"id": "zz_s2", "name": "S", "map_size": 99999, "goals": [{"stat": "population", "op": ">=", "value": 5, "label": "L"}]}],
	})
	var defs: Dictionary = BuildingRegistry.new().definitions
	assert_fn.call(defs.has("zz_ok") and not defs.has("zz_b") and not defs.has("zz_c"), "Mods: the good building loads, the bad ones don't")
	assert_fn.call(ModLoader.scenarios().is_empty() and ModLoader.achievements().is_empty() and ModLoader.themes().is_empty(), "Mods: broken scenarios, trophies and themes are skipped")
	assert_fn.call((ModLoader.palettes().get("stone", []) as Array) == ["#aabbcc"] and not ModLoader.palettes().has("brick"), "Mods: only real colours are used")
	assert_fn.call(PolicySystem.new().defs.size() > 10 and SimWorld.new(3, 32, 32).funds > 0, "Mods: the game's own content is untouched")
	_use({"mod.json": "[]"})
	assert_fn.call(ModLoader.list_mods().filter(func(m: Dictionary) -> bool: return str(m["dir"]) == DIR).is_empty(), "Mods: a folder with a broken mod.json is not a mod")


## A Godot scene or resource can hold a script, so a path from a mod must never reach load().
static func _nothing_is_loaded(assert_fn: Callable) -> void:
	for path: String in ["user://mods/zz_test_mod/evil.tscn", "res://assets/../../evil.tres", "res://assets/models/com_low.glb"]:
		var def: Dictionary = {"id": "zz_e", "name": "E", "zone": "commercial", "size": [1, 1], "model_path": path}
		assert_fn.call(not ModLoader.check_building(def, {}).is_empty(), "Mods: a building with the path %s is refused" % path)
	_use({"changes.json": {"buildings": {"r_low_1": {"model_path": "user://evil.tscn"}}}})
	for def: Dictionary in BuildingRegistry.new().ordered_defs:
		if str(def.get("model_path", "")).begins_with("user"):
			assert_fn.call(false, "Mods: changes.json can't set a path")
	var source: String = FileAccess.get_file_as_string("res://sim/mod_loader.gd")
	var code: String = "\n".join(Array(source.split("\n")).filter(func(l: String) -> bool: return not l.strip_edges().begins_with("#")))
	assert_fn.call(not code.contains("ResourceLoader") and not code.contains(" load(") and not code.contains("GDScript") and not code.contains("load_resource_pack") and not code.contains("str_to_var"), "Mods: the mod loader never loads a resource")


static func _city_without_its_mod(assert_fn: Callable) -> void:
	_use({
		"buildings.json": [{"id": "zz_shop", "name": "Test Shop", "zone": "commercial", "size": [1, 1], "jobs": 5}],
		"policies.json": [{"id": "zz_rule", "name": "Rule", "cost_per_1000": 10, "text": "x", "effects": {"pollution": -0.1}}],
	})
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(40, 10), "road")
	world.command_bus.zone_area(Rect2i(4, 11, 10, 3), Zones.Type.COMMERCIAL_LOW)
	var lot: int = int(world.lot_subdivider.lots.keys()[0])
	var id: int = world.spawn_building(lot, world.building_registry.get_def("zz_shop"))
	assert_fn.call(id >= 0 and world.command_bus.set_policy("zz_rule", true), "Mods: a mod's building and rule work in a city")
	var path: String = "user://test_mod_city.city"
	SaveLoad.save_to_file(world, path)
	_use({}, false)
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null and str((loaded.buildings.get(id, {}) as Dictionary).get("name", "")) == "Test Shop", "Mods: the city opens without the mod, and the building still stands")
	if loaded != null:
		loaded.tick(65)
		assert_fn.call(loaded.month_count == 2, "Mods: and the city goes on")
	DirAccess.remove_absolute(path)


static func _failed_start(assert_fn: Callable) -> void:
	var before: String = FileAccess.get_file_as_string(ModLoader.CHOICE_PATH) if FileAccess.file_exists(ModLoader.CHOICE_PATH) else ""
	ModLoader.choose("example_mod", true)
	ModLoader.start()
	assert_fn.call(ModLoader.active_ids.has("example_mod") and not ModLoader.skipped_after_crash, "Mods: a chosen mod is on after a restart")
	ModLoader.start() # as if the first start never reached the menu
	assert_fn.call(ModLoader.active_ids.is_empty() and ModLoader.skipped_after_crash, "Mods: after a failed start all mods stay off")
	ModLoader.started()
	ModLoader.choose("example_mod", false)
	ModLoader.start()
	if before.is_empty():
		DirAccess.remove_absolute(ModLoader.CHOICE_PATH)
	else:
		var f: FileAccess = FileAccess.open(ModLoader.CHOICE_PATH, FileAccess.WRITE)
		f.store_string(before)


static func _page(assert_fn: Callable) -> void:
	_use({}, false)
	var page: ModsPage = ModsPage.new()
	var switches: int = 0
	for c: Node in page.get_children():
		switches += 1 if c is CheckButton and not (c as CheckButton).button_pressed else 0
	assert_fn.call(switches == ModLoader.list_mods().size(), "Mods: the page has a switch for every mod, all off")
	page.free()
