class_name TestWideWorld
extends RefCounted
## Tests for districts, terrain tools, weather, disasters, scenarios, achievements, region and mods.


static func _town(seed_value: int = 42, size: int = 64) -> SimWorld:
	var world: SimWorld = SimWorld.new(seed_value, size, size)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(50, 10), "road")
	world.command_bus.place_service(Vector2i(4, 14), "coal_plant")
	world.command_bus.place_service(Vector2i(8, 14), "water_tower")
	world.command_bus.zone_area(Rect2i(4, 11, 40, 3), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(4, 7, 40, 3), Zones.Type.COMMERCIAL_LOW)
	world.funds = 500000
	world.tick(240)
	return world


static func run(assert_fn: Callable) -> void:
	_terrain_tools(assert_fn)
	_districts(assert_fn)
	_weather(assert_fn)
	_weather_disabled_in_winter(assert_fn)
	_disasters(assert_fn)
	_unfinished_disaster_repairs(assert_fn)
	_scenarios_and_achievements(assert_fn)
	_region(assert_fn)
	_region_utility_stub(assert_fn)
	_mods(assert_fn)
	_saving(assert_fn)


static func _terrain_tools(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000
	assert_fn.call(not TerrainTools.is_founded(world), "Terrain: a new map is not founded yet")
	var h0: float = world.terrain.get_corner_height(20, 20)
	var r: Dictionary = TerrainTools.apply(world, TerrainTools.Tool.RAISE, Vector2i(20, 20), 3)
	assert_fn.call(bool(r["ok"]) and int(r["cost"]) == 0 and world.funds == 1000, "Terrain: raising land before founding is free")
	assert_fn.call(world.terrain.get_corner_height(20, 20) > h0, "Terrain: raise makes the land higher")
	TerrainTools.apply(world, TerrainTools.Tool.LOWER, Vector2i(20, 20), 3)
	TerrainTools.apply(world, TerrainTools.Tool.LEVEL, Vector2i(20, 20), 3)
	assert_fn.call(is_equal_approx(world.terrain.get_corner_height(19, 19), world.terrain.get_corner_height(21, 21)), "Terrain: level makes corners equal")
	TerrainTools.apply(world, TerrainTools.Tool.RAISE, Vector2i(30, 30), 1)
	var rough: float = absf(world.terrain.get_corner_height(30, 30) - world.terrain.get_corner_height(34, 30))
	TerrainTools.apply(world, TerrainTools.Tool.SMOOTH, Vector2i(32, 30), 3)
	assert_fn.call(absf(world.terrain.get_corner_height(30, 30) - world.terrain.get_corner_height(34, 30)) <= rough, "Terrain: smooth does not make it rougher")
	var lake: Dictionary = TerrainTools.apply(world, TerrainTools.Tool.LAKE, Vector2i(10, 10), 3)
	assert_fn.call(bool(lake["ok"]) and world.terrain.is_water_tile(10, 10), "Terrain: lake brush makes water")
	var river: Dictionary = TerrainTools.apply(world, TerrainTools.Tool.RIVER, Vector2i(40, 5), 2, Vector2i(5, 40))
	assert_fn.call(bool(river["ok"]) and world.terrain.is_water_tile(22, 23), "Terrain: river brush digs a line of water")
	TerrainTools.apply(world, TerrainTools.Tool.RAISE, Vector2i(35, 20), 2)
	var slope: Dictionary = TerrainTools.apply(world, TerrainTools.Tool.SLOPE, Vector2i(45, 20), 2, Vector2i(35, 20))
	assert_fn.call(bool(slope["ok"]), "Terrain: slope tool works between two points")
	var forest: Dictionary = TerrainTools.apply(world, TerrainTools.Tool.FOREST, Vector2i(25, 40), 3)
	assert_fn.call(bool(forest["ok"]) and world.wide.forest_count > 10, "Terrain: forest brush plants trees")
	# After founding it costs money, and built-up land stays as it is.
	var town: SimWorld = _town()
	var before: float = town.terrain.get_corner_height(20, 10)
	TerrainTools.apply(town, TerrainTools.Tool.RAISE, Vector2i(20, 10), 2)
	assert_fn.call(is_equal_approx(town.terrain.get_corner_height(20, 10), before) and is_equal_approx(town.terrain.get_corner_height(21, 11), 2.0), "Terrain: land with roads on it can't be reshaped")
	var funds: int = town.funds
	var paid: Dictionary = TerrainTools.apply(town, TerrainTools.Tool.RAISE, Vector2i(30, 45), 2)
	assert_fn.call(bool(paid["ok"]) and int(paid["cost"]) > 0 and town.funds == funds - int(paid["cost"]), "Terrain: after founding the city it costs money")
	town.funds = 5
	var poor: Dictionary = TerrainTools.apply(town, TerrainTools.Tool.RAISE, Vector2i(30, 45), 2)
	assert_fn.call(not bool(poor["ok"]), "Terrain: it needs enough money")
	var zoned: SimWorld = SimWorld.new(5, 48, 48)
	zoned.terrain.heights.fill(2.0)
	zoned.zone_layer.set_value(12, 12, float(Zones.Type.RESIDENTIAL_LOW))
	TerrainTools.apply(zoned, TerrainTools.Tool.LAKE, Vector2i(12, 12), 2)
	assert_fn.call(int(zoned.zone_layer.get_value(12, 12)) == Zones.Type.NONE, "Terrain: zones under new water are removed")


static func _districts(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var d: DistrictsSystem = world.wide.districts
	var id: int = d.create("Old Town")
	assert_fn.call(id > 0 and str((d.districts[id] as Dictionary)["name"]) == "Old Town", "Districts: create and name a district")
	assert_fn.call(d.paint(Rect2i(4, 7, 20, 7), id) == 140, "Districts: painting covers the rectangle")
	assert_fn.call(d.district_at(Vector2i(5, 8)) == id and d.district_at(Vector2i(40, 8)) == 0, "Districts: tiles know their district")
	assert_fn.call(d.rename(id, "Harbour") and str((d.districts[id] as Dictionary)["name"]) == "Harbour", "Districts: rename")
	assert_fn.call(d.label_tile(id).x > 0, "Districts: a label position exists")
	d.set_max_density(id, 1)
	assert_fn.call(d.cap_density(Vector2i(5, 8), 3) == 1 and d.cap_density(Vector2i(40, 8), 3) == 3, "Districts: density limit applies only inside")
	var income_before: int = 0
	world.budget.step_month(world)
	income_before = world.budget.last_tax_income
	d.set_tax_mod(id, 5.0)
	world.budget.step_month(world)
	assert_fn.call(world.budget.last_tax_income > income_before, "Districts: a higher district tax earns more")
	d.set_tax_mod(id, 0.0)
	assert_fn.call(d.set_style(id, "classic") and not d.set_style(id, "nonsense"), "Districts: set building style")
	var styled: int = 0
	for b_v: Variant in world.buildings.values():
		if str((b_v as Dictionary).get("district_style", "")) == "classic":
			styled += 1
	assert_fn.call(styled > 0, "Districts: existing buildings take the district look")
	assert_fn.call(d.toggle_policy(id, "extra_patrols") and d.has_policy(id, "extra_patrols"), "Districts: switch a district policy on")
	assert_fn.call(world.budget.last_policy_cost >= 0 and d.monthly_policy_cost() > 0, "Districts: policy has a cost")
	var crime_before: float = world.crime_layer.get_value(10, 8)
	d.apply_policies(world)
	assert_fn.call(world.crime_layer.get_value(10, 8) <= crime_before, "Districts: patrol policy lowers crime inside")
	d.remove(id)
	assert_fn.call(d.district_at(Vector2i(5, 8)) == 0, "Districts: removing frees the tiles")


static func _weather(assert_fn: Callable) -> void:
	var a: SimWorld = SimWorld.new(9, 32, 32)
	var b: SimWorld = SimWorld.new(9, 32, 32)
	var kinds: Dictionary = {}
	var snowed: bool = false
	for _i: int in range(720):
		a.tick(1)
		b.tick(1)
		kinds[a.wide.weather.state] = true
		snowed = snowed or a.wide.weather.snow_cover > 0.1
	assert_fn.call(a.wide.weather.to_dict() == b.wide.weather.to_dict(), "Weather: the same seed gives the same weather")
	assert_fn.call(kinds.size() >= 4, "Weather: a 2 year run shows at least 4 kinds of weather")
	assert_fn.call(snowed, "Weather: snow settles in winter")
	assert_fn.call(WeatherSystem.season_for_month(0) == WeatherSystem.Season.WINTER and WeatherSystem.season_for_month(6) == WeatherSystem.Season.SUMMER, "Weather: seasons follow the months")
	assert_fn.call(WeatherSystem.autumn_amount(9, 15) == 1.0 and WeatherSystem.autumn_amount(4, 1) == 0.0, "Weather: leaves turn in autumn")
	assert_fn.call(WeatherView.dry_amount(7, 10, 0.0) == 1.0 and WeatherView.dry_amount(7, 10, 1.0) == 0.0 and WeatherView.dry_amount(1, 10, 0.0) == 0.0, "Weather: grass parches in a dry summer only")
	assert_fn.call(WeatherSystem.bare_amount(0, 10) == 1.0 and WeatherSystem.bare_amount(6, 10) == 0.0 and WeatherSystem.bare_amount(10, 15) > 0.0, "Weather: broad-leaved trees are bare in winter")
	a.wide.weather.state = WeatherSystem.State.RAIN
	assert_fn.call(a.wide.weather.precipitation() > 0.0 and a.wide.weather.traffic_factor() <= 1.0, "Weather: rain gives precipitation")


static func _disasters(assert_fn: Callable) -> void:
	for kind: String in DisasterSystem.KINDS:
		var world: SimWorld = _town(7)
		world.wide.disasters.enabled = true
		world.wide.disasters.frequency = 1
		world.wide.disasters.min_population = 0
		var seen: Dictionary = {"warn": false, "start": false, "end": false}
		world.wide.disasters.disaster_warning.connect(func(_k: String, _d: int, _t: String) -> void: seen["warn"] = true)
		world.wide.disasters.disaster_started.connect(func(_k: String, _t: Vector2i) -> void: seen["start"] = true)
		world.wide.disasters.disaster_ended.connect(func(_k: String, _r: Dictionary) -> void: seen["end"] = true)
		var before: int = world.buildings.size()
		var target: Vector2i = (world.buildings[world.buildings.keys()[world.buildings.size() / 2]] as Dictionary)["origin"] as Vector2i
		assert_fn.call(world.wide.disasters.schedule(world, kind, target), "Disasters: %s can be scheduled" % kind)
		if int(DisasterSystem.WARNING_DAYS[kind]) > 0:
			assert_fn.call(bool(seen["warn"]), "Disasters: %s gives a warning first" % kind)
			assert_fn.call(world.buildings.size() == before, "Disasters: %s does no harm during the warning" % kind)
		world.tick(40)
		assert_fn.call(bool(seen["start"]), "Disasters: %s starts" % kind)
		assert_fn.call(world.wide.disasters.events.is_empty() or kind == "fire", "Disasters: %s ends" % kind)
		if kind != "fire":
			assert_fn.call(bool(seen["end"]), "Disasters: %s reports when it is over" % kind)
		if kind == "meteor" or kind == "tornado" or kind == "earthquake":
			var hit: int = before - world.buildings.size()
			var damaged: int = 0
			for b_v: Variant in world.buildings.values():
				damaged += 1 if bool((b_v as Dictionary).get("abandoned", false)) else 0
			assert_fn.call(hit > 0 or damaged > 0, "Disasters: %s hurts the city (lost %d, damaged %d)" % [kind, hit, damaged])
	var calm: SimWorld = _town(3)
	calm.wide.disasters.enabled = false
	calm.wide.disasters.min_population = 0
	for _m: int in range(60):
		calm.tick(30)
	assert_fn.call(calm.wide.disasters.history.is_empty() and calm.wide.disasters.events.is_empty(), "Disasters: switched off means none")
	var wild: SimWorld = _town(3)
	wild.wide.disasters.frequency = 3
	wild.wide.disasters.min_population = 0
	for _m: int in range(60):
		wild.tick(30)
	assert_fn.call(not wild.wide.disasters.history.is_empty() or not wild.wide.disasters.events.is_empty(), "Disasters: 'often' brings some in 5 years")
	var rebuilt: SimWorld = _town(7)
	var count_before: int = rebuilt.buildings.size()
	rebuilt.wide.disasters.schedule(rebuilt, "meteor", (rebuilt.buildings[rebuilt.buildings.keys()[3]] as Dictionary)["origin"] as Vector2i)
	rebuilt.tick(10)
	var after_hit: int = rebuilt.buildings.size()
	rebuilt.tick(300)
	assert_fn.call(rebuilt.buildings.size() > after_hit or after_hit >= count_before, "Disasters: the city rebuilds after the strike")


static func _scenarios_and_achievements(assert_fn: Callable) -> void:
	var all: Array[Dictionary] = ScenarioSystem.load_all()
	assert_fn.call(all.size() >= 6, "Scenarios: at least 6 scenarios exist (%d)" % all.size())
	var bad: int = 0
	for s: Dictionary in all:
		if (s["goals"] as Array).is_empty() or int(s.get("time_limit_months", 0)) <= 0:
			bad += 1
	assert_fn.call(bad == 0, "Scenarios: each has goals and a time limit")
	var world: SimWorld = SimWorld.new(1, 32, 32)
	var def: Dictionary = {"id": "t", "name": "T", "start_funds": 777, "disasters": 0, "goals": [{"stat": "funds", "op": ">=", "value": 5000, "label": "Funds"}], "time_limit_months": 3}
	world.wide.scenario.begin(world, def)
	assert_fn.call(world.funds == 777 and world.wide.scenario.status == "playing", "Scenarios: starting sets the money")
	world.tick(90)
	assert_fn.call(world.wide.scenario.status == "lost", "Scenarios: running out of time loses")
	var win: SimWorld = SimWorld.new(1, 32, 32)
	win.wide.scenario.begin(win, {"id": "w", "name": "W", "start_funds": 100, "goals": [{"stat": "funds", "op": ">=", "value": 50, "label": "x"}], "time_limit_months": 10})
	win.tick(35)
	assert_fn.call(win.wide.scenario.status == "won", "Scenarios: reaching the goals wins")
	var ach: SimWorld = _town(2)
	ach.wide.achievements.evaluate(ach)
	assert_fn.call(AchievementSystem.new().defs.size() >= 20, "Achievements: at least 20 exist")
	ach.wide.districts.create("a")
	ach.wide.districts.create("b")
	ach.wide.districts.create("c")
	ach.wide.achievements.evaluate(ach)
	assert_fn.call(ach.wide.achievements.is_unlocked("districts"), "Achievements: unlock when the condition is met")


static func _region(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(77)
	assert_fn.call(region.plots.size() >= 16, "Region: at least 16 city plots (%d)" % region.plots.size())
	var sizes: Dictionary = {}
	var covered: int = 0
	for p: Dictionary in region.plots:
		sizes[int(p["class"])] = true
		covered += (p["rect"] as Rect2i).get_area()
	assert_fn.call(sizes.size() >= 3, "Region: plots come in 3 sizes")
	assert_fn.call(covered == RegionMap.COLS * RegionMap.ROWS, "Region: the plots fill one continuous landscape without gaps")
	var again: RegionMap = RegionMap.new()
	again.generate(77)
	assert_fn.call(again.to_dict() == region.to_dict(), "Region: same seed, same region")
	assert_fn.call(not region.neighbours_of(5).is_empty(), "Region: plots have neighbours")
	var world: SimWorld = _town(1)
	var sky: PackedFloat32Array = RegionMap.skyline_from_world(world)
	var tall: float = 0.0
	for v: float in sky:
		tall = maxf(tall, v)
	assert_fn.call(sky.size() == RegionMap.SKYLINE_BINS and tall > 0.0, "Region: a real skyline comes from the city's buildings")
	region.record_city(3, "Mine", 1234, sky, "user://x.city")
	assert_fn.call(region.player_cities() == 1 and int(region.plots[3]["pop"]) == 1234, "Region: a built city is recorded")
	region.record_city(5, "Mine", 1234, sky, "user://x.city")
	assert_fn.call(region.player_cities() == 1, "Region: one city never fills two plots")
	region.record_city(3, "Mine", 1234, sky, "user://x.city")
	var before_pop: int = 0
	for p: Dictionary in region.plots:
		before_pop += int(p["pop"])
	for _i: int in range(12):
		region.step_month()
	var after_pop: int = 0
	for p: Dictionary in region.plots:
		after_pop += int(p["pop"])
	assert_fn.call(after_pop > before_pop, "Region: other towns grow")
	assert_fn.call(RegionMap.new().plots.is_empty() and RegionMap.skyline_for_population(5000, 1).size() == RegionMap.SKYLINE_BINS, "Region: made-up skylines exist")
	# Neighbour trade: commuters need a connection.
	var trade: SimWorld = _town(4)
	assert_fn.call(not trade.wide.set_commuters(trade, 2, 0), "Neighbours: commuter contracts need a road to a neighbour")
	trade.command_bus.place_road(Vector2i(50, 10), Vector2i(63, 10), "road")
	trade.neighbours.refresh_connections(trade)
	assert_fn.call(trade.wide.set_commuters(trade, 2, 1), "Neighbours: a connected city can have commuter contracts")
	var funds: int = trade.funds
	trade.tick(60)
	assert_fn.call(trade.funds != funds, "Neighbours: contracts change the money each month")


static func _mods(assert_fn: Callable) -> void:
	ModLoader.read_again()
	ModLoader.active_ids = ["example_mod"]
	var mods: Array[Dictionary] = ModLoader.list_mods()
	assert_fn.call(not mods.is_empty() and str(mods[0]["id"]) == "example_mod", "Mods: the example mod is found")
	var reg: BuildingRegistry = BuildingRegistry.new()
	assert_fn.call(reg.definitions.has("mod_corner_bakery"), "Mods: the example mod's building is in the game")
	assert_fn.call(PolicySystem.new().get_def("mod_bike_lanes").size() > 0, "Mods: the example mod's rule is in the game")
	assert_fn.call(ModLoader.scenarios().size() >= 1 and ModLoader.maps().size() >= 1, "Mods: scenarios and maps load")
	assert_fn.call((ModLoader.palettes().get("brick", []) as Array).size() >= 2, "Mods: new colours load")
	assert_fn.call(not ModLoader.check_building({"id": "x"}, {}).is_empty(), "Mods: a building with missing fields is refused")
	assert_fn.call(not ModLoader.check_building({"id": "a", "name": "A", "zone": "sky", "size": [1, 1]}, {}).is_empty(), "Mods: a bad zone is refused")
	assert_fn.call(ModLoader.check_building({"id": "a", "name": "A", "zone": "commercial", "size": [1, 1]}, {}).is_empty(), "Mods: a good building is accepted")
	# The mod building can really be built.
	var world: SimWorld = SimWorld.new(1, 32, 32)
	world.milestones.unlock_all()
	var def: Dictionary = world.building_registry.get_def("mod_corner_bakery")
	var found: Dictionary = world.building_registry.find_best_match(Zones.Category.COMMERCIAL, 1, 1, Vector2i(1, 1), null)
	assert_fn.call(not def.is_empty() and not found.is_empty(), "Mods: the game can pick the mod building for a lot")
	ModLoader.active_ids = []
	ModLoader.read_again()


static func _saving(assert_fn: Callable) -> void:
	var world: SimWorld = _town(11)
	var id: int = world.wide.districts.create("Saved")
	world.wide.districts.paint(Rect2i(5, 5, 10, 10), id)
	TerrainTools.apply(world, TerrainTools.Tool.FOREST, Vector2i(40, 40), 2)
	TerrainTools.apply(world, TerrainTools.Tool.RAISE, Vector2i(30, 40), 2)
	world.wide.disasters.schedule(world, "tornado", Vector2i(40, 20))
	world.wide.scenario.begin(world, ScenarioSystem.find("first_steps", ScenarioSystem.load_all()))
	world.tick(45)
	var path: String = "user://test_wide_save.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "Saving: a city with world data saves")
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null and loaded.state_hash() == world.state_hash(), "Saving: world data keeps the exact state")
	if loaded != null:
		assert_fn.call(loaded.wide.districts.district_at(Vector2i(6, 6)) == id and loaded.wide.forest_count == world.wide.forest_count, "Saving: districts and forest come back")
		assert_fn.call(loaded.wide.scenario.active_id == "first_steps" and loaded.wide.disasters.events.size() == world.wide.disasters.events.size(), "Saving: scenario and disaster come back")
		world.tick(60)
		loaded.tick(60)
		assert_fn.call(loaded.state_hash() == world.state_hash(), "Saving: after loading the city carries on exactly the same")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _weather_disabled_in_winter(check: Callable) -> void:
	var world := SimWorld.new(42, 16, 16)
	var weather: WeatherSystem = world.wide.weather
	world.month_count = 0
	weather.step_day(world)
	weather.state = WeatherSystem.State.SNOW
	weather.snow_cover = 1.0
	weather.wetness = 1.0
	weather.set_enabled(false)
	for day: int in range(21):
		world.tick_count = day
		weather.step_day(world)
	check.call(weather.state == WeatherSystem.State.CLEAR and is_zero_approx(weather.snow_cover) and is_zero_approx(weather.wetness), "Switching weather off dries and clears existing winter snow")
	world.month_count = 6
	weather.step_day(world)
	check.call(weather.season == weather.season_for_month(6) and weather.season != weather.season_for_month(0), "Disabled weather still follows the calendar seasons")


static func _unfinished_disaster_repairs(check: Callable) -> void:
	var world := SimWorld.new(42, 16, 16)
	var crews := RepairCrews.new()
	var utility: Dictionary = {"id": 1, "def_id": "wind_turbine", "origin": Vector2i(2, 2), "unfinished": true}
	var station: Dictionary = {"id": 2, "def_id": "fire_station", "category": "fire", "origin": Vector2i(4, 4), "unfinished": true}
	world.utilities.utility_buildings[1] = utility
	world.utilities.tile_to_utility[2 * world.width + 2] = 1
	world.services.service_buildings[2] = station
	world.services.tile_to_service[4 * world.width + 4] = 2
	check.call(not crews.break_building(world, Vector2i(2, 2), 3, 0.4) and not crews.break_building(world, Vector2i(4, 4), 3, 0.4), "Disasters cannot bill completed-building repairs for unfinished sites")
	check.call(crews.jobs.is_empty() and not utility.has("broken") and not station.has("broken"), "Unfinished sites remain free of bogus repair jobs")
	utility.erase("unfinished")
	station.erase("unfinished")
	check.call(crews.break_building(world, Vector2i(2, 2), 3, 0.4) and crews.break_building(world, Vector2i(4, 4), 3, 0.4), "Completed utility and service can still be damaged")
	check.call(crews.jobs.size() == 2 and utility.has("broken") and station.has("broken"), "Real damage still schedules both repairs")


class TestUtilityPortRegion extends RegionMap:
	func ports_into(_plot_id: int) -> Dictionary:
		return {"road": [], "power": [Vector2i(0, 2)], "water": [Vector2i(0, 4)]}


static func _region_utility_stub(check: Callable) -> void:
	var world := SimWorld.new(42, 16, 16)
	world.terrain.heights.fill(12.0)
	world.funds = 0
	world.utilities.power_lines.set_value(0, 2, 1.0)
	var region := TestUtilityPortRegion.new()
	check.call(region.apply_ports(world, 0) == 2, "Both utility crossings are completed, even with an existing endpoint")
	var contiguous: bool = true
	for x: int in range(3):
		contiguous = contiguous and world.utilities.power_lines.get_value(x, 2) == 1.0 and world.utilities.water_pipes.get_value(x, 4) == 1.0
	check.call(contiguous, "Each gifted utility has all three tiles connected")
	check.call(world.funds == 0 and region.apply_ports(world, 0) == 0, "Gifted utility stubs are free and not repeated")
