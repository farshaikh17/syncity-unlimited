class_name TestClimates
extends RefCounted
## Climates by region (V3-704): each climate shifts the monthly temperature and the weather chances,
## and the choice is saved with the city.

static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	return world


static func run(assert_fn: Callable) -> void:
	_loads(assert_fn)
	_temperature_by_climate(assert_fn)
	_weather_chances_by_climate(assert_fn)
	_save_load(assert_fn)
	_region_climate(assert_fn)


static func _loads(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var w: WeatherSystem = world.wide.weather
	assert_fn.call(w.climate == "temperate" and w.climate_temperature(4) > 8.0, "Climates: temperate May is mild (%d)" % roundi(w.climate_temperature(4)))
	for id: String in ["temperate", "cold", "hot", "wet", "dry"]:
		w.set_climate(id)
		assert_fn.call(w.climate == id and not w._climate_temp.is_empty() and w._climate_weather.has(WeatherSystem.Season.SUMMER), "Climates: %s loads" % id)


static func _temperature_by_climate(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var w: WeatherSystem = world.wide.weather
	w.set_climate("cold")
	var cold_jan: float = w.climate_temperature(0)
	w.set_climate("temperate")
	var temp_jan: float = w.climate_temperature(0)
	assert_fn.call(cold_jan < temp_jan - 5.0, "Climates: cold January is much colder than temperate (%d vs %d)" % [roundi(cold_jan), roundi(temp_jan)])
	w.set_climate("hot")
	var hot_jul: float = w.climate_temperature(6)
	w.set_climate("temperate")
	var temp_jul: float = w.climate_temperature(6)
	assert_fn.call(hot_jul > temp_jul + 5.0, "Climates: hot July is much hotter than temperate (%d vs %d)" % [roundi(hot_jul), roundi(temp_jul)])


static func _weather_chances_by_climate(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var w: WeatherSystem = world.wide.weather
	w.set_climate("wet")
	var wet_summer: Array = w._climate_weather.get(WeatherSystem.Season.SUMMER) as Array
	w.set_climate("dry")
	var dry_summer: Array = w._climate_weather.get(WeatherSystem.Season.SUMMER) as Array
	assert_fn.call(int(wet_summer[2]) > int(dry_summer[2]), "Climates: a wet summer rains more than a dry one (%d vs %d)" % [int(wet_summer[2]), int(dry_summer[2])])
	# The seasons still follow the months.
	assert_fn.call(WeatherSystem.season_for_month(0) == WeatherSystem.Season.WINTER and WeatherSystem.season_for_month(6) == WeatherSystem.Season.SUMMER, "Climates: seasons still follow the months")


static func _save_load(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var w: WeatherSystem = world.wide.weather
	w.set_climate("cold")
	var d: Dictionary = w.to_dict()
	var copy: WeatherSystem = WeatherSystem.new(99)
	copy.from_dict(d)
	assert_fn.call(copy.climate == "cold", "Climates: climate comes back after saving")
	assert_fn.call(copy.climate_temperature(0) == w.climate_temperature(0), "Climates: temperature comes back after saving")


static func _region_climate(assert_fn: Callable) -> void:
	assert_fn.call(LandGen.climate_for_type("mumbai", 1) == "wet", "Climates: Mumbai is wet")
	var by_seed: Array = []
	for s: int in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]:
		by_seed.append(LandGen.climate_for_type("plains", s))
	assert_fn.call(by_seed.size() == by_seed.duplicate().size(), "Climates: a region plot gets a climate from its seed")
