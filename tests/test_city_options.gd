class_name TestCityOptions
extends RefCounted
## The switches of a city: what they change, and that they are saved.


static func run(assert_fn: Callable) -> void:
	_deposits(assert_fn)
	_small_streets(assert_fn)
	_all_options(assert_fn)
	_future(assert_fn)
	_test_growth_waits_for_power(assert_fn)
	_test_big_city(assert_fn)
	_test_huge_map(assert_fn)


static func _deposits(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(9, 64, 64)
	w.terrain.heights.fill(2.0)
	w.funds = 500000
	w.milestones.unlock_all()
	w.command_bus.place_road(Vector2i(5, 20), Vector2i(50, 20), "road")
	w.deposits.paint("coal", Vector2i(20, 24), 8, 150.0)
	assert_fn.call(w.command_bus.place_service(Vector2i(20, 21), "coal_mine"), "Options: a mine stands on coal")
	var start: int = w.deposits.total("coal")
	w.options.resources_run_out = false
	w.tick(w.ticks_per_month * 4)
	assert_fn.call(w.deposits.total("coal") == start and int(w.deposits.made_last["coal"]) > 0, "Options: with running out off, the mine works and the ground stays full")
	var copy: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	assert_fn.call(not copy.options.resources_run_out, "Options: the switch is saved")
	w.options.resources_run_out = true
	w.deposits.set_sell_mode("coal", "all")
	w.tick(w.ticks_per_month * 4)
	var used: int = w.deposits.total("coal")
	assert_fn.call(used < start, "Options: with running out on, the ground empties (%d of %d)" % [used, start])
	var fresh: SimWorld = SimWorld.new(9, 64, 64)
	fresh.terrain.heights.fill(2.0)
	var natural: int = fresh.deposits.total("oil")
	w.deposits.paint("oil", Vector2i(32, 32), 60, -255.0)
	w.deposits.refill()
	assert_fn.call(w.deposits.total("oil") == natural and w.deposits.total("coal") >= used, "Options: refilling brings back what the ground held (%d)" % natural)
	assert_fn.call(not ResourceSystem.runs_out(w, "farmland"), "Options: fields never run out")


static func _small_streets(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(9, 64, 64)
	w.terrain.heights.fill(2.0)
	w.funds = 500000
	assert_fn.call(w.options.small_streets, "Options: small streets are on in a new city")
	# Painted before any road came, then the player switched the streets off.
	w.command_bus.zone_area(Rect2i(10, 21, 20, 12), Zones.Type.RESIDENTIAL_LOW, true)
	w.options.small_streets = false
	w.command_bus.place_road(Vector2i(5, 20), Vector2i(50, 20), "road")
	var edges: int = w.road_graph.edges.size()
	assert_fn.call(w.road_graph.edges.size() == 1 and w.wide.waiting_zones.size() == 1, "Options: a waiting zone gets no streets while they are off")
	w.options.small_streets = true
	w.command_bus.place_road(Vector2i(5, 40), Vector2i(8, 40), "road")
	assert_fn.call(w.road_graph.edges.size() > edges + 1 and w.wide.waiting_zones.is_empty(), "Options: and gets them after switching on again")


static func _all_options(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(9, 64, 64)
	assert_fn.call(CityOptions.read(w) == CityOptions.DEFAULTS, "Options: a new city has exactly the values the first page shows")
	var other: Dictionary = {"growth": 2, "future": "never", "computer_towns": true, "disasters": 2, "weather": false, "resources_run_out": false, "dam_failures": false, "starting_policies": [], "small_streets": false, "homelessness": false, "slums": false, "road_wear": false, "parking": true, "beginner": false, "can_resign": false, "unlimited_money": true, "casinos": true, "smoke": false, "fires": false}
	assert_fn.call(other.keys() == CityOptions.DEFAULTS.keys(), "Options: this test covers every option")
	CityOptions.apply(w, other)
	assert_fn.call(CityOptions.read(w) == other, "Options: every option can be changed")
	var back: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	assert_fn.call(CityOptions.read(back) == other, "Options: and every one is saved")
	assert_fn.call(not back.wide.weather.enabled and back.wide.weather.state == WeatherSystem.State.CLEAR, "Options: weather off means clear")
	var sizes: Array[int] = []
	w.terrain.heights.fill(2.0)
	w.command_bus.place_road(Vector2i(5, 20), Vector2i(50, 20), "road")
	w.command_bus.zone_area(Rect2i(5, 21, 40, 2), Zones.Type.RESIDENTIAL_LOW, false)
	for speed: int in range(3):
		w.options.growth = speed
		sizes.append(GrowthSystem.pick_lots(w).size())
	assert_fn.call(sizes[0] > 0 and sizes[0] < sizes[1] and sizes[2] > sizes[1], "Options: slow tries fewer plots a month, fast more (%s)" % str(sizes))


static func _future(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(9, 64, 64)
	for item: Dictionary in BottomToolbar.ITEMS["future"] as Array:
		assert_fn.call(CityOptions.FUTURE_KEYS.has(str(item.get("service", item.get("transit", "")))), "Options: %s counts as futuristic" % str(item["label"]))
	assert_fn.call(w.milestones.is_unlocked("fusion_plant"), "Options: futuristic buildings are open from the start")
	CityOptions.set_value(w, "future", "now")
	assert_fn.call(w.milestones.is_unlocked("fusion_plant") and w.milestones.is_unlocked("nuclear_plant"), "Options: open from the start, like everything else")
	CityOptions.set_value(w, "future", "never")
	w.milestones.evaluate(100000)
	assert_fn.call(not w.milestones.is_unlocked("skyspire") and w.milestones.is_unlocked("nuclear_plant"), "Options: never means never, however big the city")
	w.cheats.unlock_everything(w)
	assert_fn.call(w.milestones.is_unlocked("skyspire"), "Options: the cheat that unlocks everything wins")


## A first town with one small plant: it stops growing when the power is used up, instead of filling with empty houses.
static func _test_growth_waits_for_power(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(5, 96, 96)
	w.terrain.heights.fill(2.0)
	w.funds = 50000
	w.command_bus.place_road(Vector2i(0, 40), Vector2i(95, 40), "road")
	w.command_bus.place_service(Vector2i(44, 39), "wind_turbine")
	w.command_bus.zone_area(Rect2i(26, 41, 18, 18), Zones.Type.RESIDENTIAL_LOW, true)
	w.command_bus.zone_area(Rect2i(46, 41, 10, 8), Zones.Type.COMMERCIAL_LOW, true)
	w.command_bus.zone_area(Rect2i(60, 41, 14, 12), Zones.Type.INDUSTRIAL_LOW, true)
	var dark: int = 0
	for m: int in range(12):
		w.tick(w.ticks_per_month)
		for b: Dictionary in w.buildings.values():
			if bool(b["abandoned"]) or not bool(b["has_power"]):
				dark += 1
	assert_fn.call(w.demand_model.pop_total > 0 and dark == 0, "A town with one turbine never has a dark or abandoned building in its first year (%d people, %d)" % [w.demand_model.pop_total, dark])
	assert_fn.call(w.utilities.growth_waits.has("power"), "It knows that new buildings wait for power")
	var ids: Array = Notices.find_warnings(w).map(func(n: Dictionary) -> String: return str(n["id"]))
	assert_fn.call(ids.has("power"), "And the player is told so")
	var before: int = w.buildings.size()
	w.cheats.set_flag(w, "unlimited_power", true)
	for m: int in range(3):
		w.tick(w.ticks_per_month)
	assert_fn.call(w.buildings.size() > before and w.utilities.growth_waits.is_empty(), "With more power it grows on (%d to %d buildings)" % [before, w.buildings.size()])


## In a metropolis people accept flats and towers in ordinary streets, and the game says why it can't grow on.
static func _test_big_city(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(5, 64, 64)
	var cfg: Dictionary = w.tuning["desirability"] as Dictionary
	w.demand_model.pop_total = 2000
	assert_fn.call(GrowthSystem.crowding(w) == 0.0, "Big city: a town is not crowded")
	var town: float = GrowthSystem._required_desirability(3, 1, cfg, GrowthSystem.crowding(w))
	w.demand_model.pop_total = 100000
	var city: float = GrowthSystem._required_desirability(3, 1, cfg, GrowthSystem.crowding(w))
	assert_fn.call(city < town * 0.7 and city > GrowthSystem._required_desirability(1, 1, cfg), "Big city: towers accept a plainer street, but still a better one than a cottage (%.0f, in a town %.0f)" % [city, town])
	assert_fn.call(GrowthSystem._required_desirability(1, 1, cfg, 1.0) == GrowthSystem._required_desirability(1, 1, cfg), "Big city: nothing changes for low streets")
	w.demand_model.bar_i = 0.5
	w.demand_model.empty_plots = {Zones.Category.INDUSTRIAL: 0}
	assert_fn.call(Notices.nowhere_to_build(w) == "industry", "Big city: the game says that no industry plot is left")
	w.demand_model.empty_plots = {Zones.Category.INDUSTRIAL: 3}
	assert_fn.call(Notices.nowhere_to_build(w) == "", "Big city: and not while there are empty ones")
	w.civics.education = 80.0
	w.demand_model.demand_by_kind["high_tech"] = 500.0
	w.pollution_air_layer.set_value(9, 9, 100.0)
	assert_fn.call(not GrowthSystem._industry_fits(w, "high_tech", Vector2i(9, 9), 3) and w.utilities.growth_waits.has("clean_air"), "Big city: laboratories stay away from smoke, and the city knows it")
	var ids: Array = Notices.find_warnings(w).map(func(n: Dictionary) -> String: return str(n["id"]))
	assert_fn.call(ids.has("clean_air"), "Big city: the player is told that laboratories want clean air")
	w.terrain.heights.fill(2.0)
	w.milestones.unlock_all()
	w.funds = 100000
	w.command_bus.place_road(Vector2i(5, 20), Vector2i(40, 20), "road")
	assert_fn.call(w.command_bus.place_service(Vector2i(10, 21), "deep_wells") and int(w.utilities.get_balance(w, "water_source")["supply"]) == 1200, "Big city: deep wells give much water far from a shore")


## The largest map on the New City page plays, saves and loads, also in its far corner.
static func _test_huge_map(assert_fn: Callable) -> void:
	var tiles: int = int(MainMenu.MAP_SIZES.keys().max())
	var w: SimWorld = SimWorld.new(3, tiles, tiles)
	w.terrain.heights.fill(2.0)
	var y: int = tiles - 12
	w.command_bus.place_road(Vector2i(tiles - 40, y), Vector2i(tiles - 1, y), "road")
	w.command_bus.place_service(Vector2i(tiles - 20, y - 1), "wind_turbine")
	w.command_bus.zone_area(Rect2i(tiles - 40, y + 1, 18, 4), Zones.Type.RESIDENTIAL_LOW, false)
	w.tick(w.ticks_per_month * 3)
	assert_fn.call(tiles >= 512 and w.demand_model.pop_total > 0, "Huge map: people settle in the far corner (%d)" % w.demand_model.pop_total)
	assert_fn.call(w.neighbours.roads_out == 1, "Huge map: a road over its edge counts")
	var back: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	assert_fn.call(back.width == tiles and back.demand_model.pop_total == w.demand_model.pop_total, "Huge map: it comes back from a save")
