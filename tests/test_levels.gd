class_name TestLevels
extends RefCounted
## Upgrade levels of police, fire, health and school buildings: no last level, price, effect, saving and old saves.

const AT: Vector2i = Vector2i(10, 7)


static func run(check: Callable) -> void:
	_test_families(check)
	_test_step(check)
	_test_no_last_level(check)
	_test_save(check)


static func _city(id: String) -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 100000000
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(35, 10), "street")
	var size: Array = world.services.get_def(id).get("size", [1, 1]) as Array
	world.command_bus.place_service(Vector2i(AT.x, 10 - int(size[1])), id)
	return world


static func _tile(world: SimWorld, id: String) -> Vector2i:
	return Vector2i(AT.x, 10 - int((world.services.get_def(id)["size"] as Array)[1]))


static func _test_families(check: Callable) -> void:
	for id: String in ["police_station", "police_hq", "fire_station", "fire_hq", "health_clinic", "hospital", "med_spire",
			"elementary_school", "high_school", "college", "university", "learning_spire"]:
		var found: int = 0
		for def: Dictionary in Extensions.options_for(id):
			found += 1 if Extensions.is_level(def) else 0
		check.call(found == 1, "Levels: %s has exactly one level upgrade" % id)


static func _test_step(check: Callable) -> void:
	var world: SimWorld = _city("police_station")
	var at: Vector2i = _tile(world, "police_station")
	var b: Dictionary = Extensions.building_at(world, at)
	var places: int = int(b["capacity"])
	var reach: int = int(b["radius_tiles"])
	var upkeep: int = world.get_service_upkeep()
	var funds: int = world.funds
	check.call(Extensions.level_of(b) == 0, "Levels: a new station is at level 0")
	check.call(world.command_bus.extend(at, "police_level"), "Levels: the station goes up a level")
	check.call(Extensions.level_of(b) == 1 and funds - world.funds == 312, "Levels: level 1 costs $312 (%d)" % (funds - world.funds))
	check.call(int(b["capacity"]) == places + 120 and int(b["radius_tiles"]) == reach + 4, "Levels: 120 more places and 4 tiles further")
	check.call(world.get_service_upkeep() == upkeep + 18, "Levels: $18 more a month (%d)" % (world.get_service_upkeep() - upkeep))
	funds = world.funds
	world.command_bus.extend(at, "police_level")
	check.call(funds - world.funds == 374 and int(b["capacity"]) == places + 264, "Levels: level 2 is 20%% bigger and dearer")
	world.funds = 5
	check.call(not world.command_bus.extend(at, "police_level") and world.funds == 5, "Levels: nothing without money")


static func _test_no_last_level(check: Callable) -> void:
	var world: SimWorld = _city("hospital")
	var at: Vector2i = _tile(world, "hospital")
	var b: Dictionary = Extensions.building_at(world, at)
	var places: int = world.services.count_places(world.budget)["hospital_places"] as int
	var built: int = 0
	for n: int in range(100):
		world.funds = 1 << 50
		built += 1 if world.command_bus.extend(at, "health_level") else 0
	check.call(built == 100 and Extensions.level_of(b) == 100, "Levels: a hundred levels and no limit (%d)" % built)
	check.call(int(b["capacity"]) > 1000000 and (world.services.count_places(world.budget)["hospital_places"] as int) > places, "Levels: far more patients")
	check.call(Extensions.find_spot(world, b).x >= 0, "Levels: they take no land")
	check.call(world.command_bus.extend(at, "ward"), "Levels: the old extensions still fit")
	world.command_bus.bulldoze(Rect2i(at, Vector2i.ONE))
	check.call(Extensions.building_at(world, at).is_empty(), "Levels: they go with the building")
	var view: ExtensionView = ExtensionView.new()
	var shown: SimWorld = _city("fire_station")
	shown.command_bus.extend(_tile(shown, "fire_station"), "fire_level")
	view.setup(shown, null)
	check.call(view.get_level_count() == 1 and view.get_count() == 0, "Levels: the new part is drawn")
	view.free()
	check.call(LevelParts.height(8) > LevelParts.height(1) and LevelParts.mesh("fire", 100) == LevelParts.mesh("fire", 20), "Levels: the part grows, then stops")


static func _test_save(check: Callable) -> void:
	var world: SimWorld = _city("elementary_school")
	var at: Vector2i = _tile(world, "elementary_school")
	var old: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	check.call(Extensions.level_of(Extensions.building_at(old, at)) == 0, "Levels: a city saved without levels loads at level 0")
	for n: int in range(3):
		world.command_bus.extend(at, "school_level")
	var before: Dictionary = Extensions.building_at(world, at)
	var back: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	var after: Dictionary = Extensions.building_at(back, at)
	check.call(Extensions.level_of(after) == 3 and int(after["capacity"]) == int(before["capacity"]) and int(after["radius_tiles"]) == int(before["radius_tiles"]), "Levels: they come back after loading")
