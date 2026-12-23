extends RefCounted
## V3-403, V3-405: the city's timeline and the newer trophies.


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42)
	world.history.record(world)
	world.demand_model.pop_total = 600
	world.month_count = 14
	world.history.record(world)
	world.history.record(world)
	var texts: Array = world.history.events.map(func(e: Dictionary) -> String: return str(e["text"]))
	check.call(texts.count("500 people live here") == 1 and texts.has("100 people live here"), "Timeline: a people mark is noted once")
	var rows: Array[Dictionary] = GraphPanel.timeline_rows(world)
	check.call(not rows.is_empty() and str(rows[0]["title"]).begins_with("Year 2") and (rows[0]["lines"] as Array).size() >= 2, "Timeline: a year shows its events")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	loaded.history.record(loaded)
	check.call(loaded.history.events.size() == world.history.events.size(), "Timeline: saved with the city, nothing noted twice")
	var old: CityHistory = CityHistory.new()
	old.record(world)
	old.record(world)
	old.watching = false
	old.events.clear()
	old.seen.clear()
	old.record(world)
	check.call(old.events.is_empty(), "Timeline: an older city gets no old news dated today")
	world.specialisations.amounts["tourism"] = 1200.0
	world.wide.achievements.evaluate(world)
	check.call(world.wide.achievements.is_unlocked("sights") and not world.wide.achievements.is_unlocked("world_famous"), "Trophies: 1,000 tourists unlocks")
	for d: Dictionary in world.wide.achievements.defs:
		world.wide.stat(world, str(d["stat"]))
	check.call(world.wide.achievements.defs.size() >= 38, "Trophies: the new ones are loaded")
