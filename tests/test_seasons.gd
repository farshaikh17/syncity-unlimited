class_name TestSeasons
extends RefCounted
## Seasons by region (V3-704): climate shifts temperature and weather chances, and climate-driven
## demand swings power and water use modestly, with a warning two months ahead.

static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	return world


static func _add_power_building(world: SimWorld, use: int) -> void:
	world.buildings[1] = {
		"id": 1,
		"origin": Vector2i(5, 5),
		"size": Vector2i(1, 1),
		"power_use": use,
		"water_use": 0,
		"zone_cat": 2,
		"tier": 1,
		"jobs": 0,
		"residents": 0,
		"has_power": false,
		"has_water": false,
	}
	world.tile_to_building[5 * world.width + 5] = 1


static func run(assert_fn: Callable) -> void:
	_multiplier(assert_fn)
	_balance(assert_fn)
	_warning(assert_fn)
	_save(assert_fn)


static func _multiplier(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var w: WeatherSystem = world.wide.weather
	assert_fn.call(w.climate == "temperate", "Seasons: default climate is temperate")
	# Cold January needs heating: power multiplier at the cap.
	w.set_climate("cold")
	world.month_count = 0
	var cold_power: float = w.demand_multiplier(0, "power")
	assert_fn.call(cold_power >= 1.19 and cold_power <= 1.21, "Seasons: cold winter raises power demand (%.2f)" % cold_power)
	# Hot summer needs cooling and water.
	w.set_climate("hot")
	world.month_count = 6
	var hot_power: float = w.demand_multiplier(6, "power")
	var hot_water: float = w.demand_multiplier(6, "water")
	assert_fn.call(hot_power > 1.0 and hot_water > 1.0, "Seasons: hot summer raises power and water demand (%.2f %.2f)" % [hot_power, hot_water])
	# Temperate May is comfortable: no swing.
	w.set_climate("temperate")
	world.month_count = 4
	var mild: float = w.demand_multiplier(4, "power")
	assert_fn.call(mild == 1.0, "Seasons: comfortable temperate month has no swing (%.2f)" % mild)
	# Swing never exceeds 20%.
	assert_fn.call(cold_power <= 1.2001 and hot_power <= 1.2001 and hot_water <= 1.2001, "Seasons: swing stays at or below 20%%")


static func _balance(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.wide.weather.set_climate("cold")
	world.month_count = 0
	_add_power_building(world, 100)
	# Big town: the swing applies.
	world.demand_model.pop_total = 1000
	var big: Dictionary = world.utilities.get_balance(world, "power_plant")
	assert_fn.call(int(big["use"]) == 120, "Seasons: big town power use swings in cold winter (%d)" % int(big["use"]))
	# Small town: exempt, no swing.
	world.demand_model.pop_total = 100
	var small: Dictionary = world.utilities.get_balance(world, "power_plant")
	assert_fn.call(int(small["use"]) == 100, "Seasons: small town is exempt from the swing (%d)" % int(small["use"]))


static func _warning(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.wide.weather.set_climate("cold")
	world.month_count = 0
	world.demand_model.pop_total = 1000
	_add_power_building(world, 10000)  # far more demand than supply
	world.command_bus.place_service(Vector2i(10, 10), "coal_plant")  # small supply
	world.wide.step_month(world)
	var warn: String = world.wide.season_warning
	assert_fn.call(not warn.is_empty() and warn.contains("power"), "Seasons: warning two months ahead of a power shortage ('%s')" % warn)
	# No buildings: no demand, no warning.
	var empty: SimWorld = _world()
	empty.wide.weather.set_climate("cold")
	empty.month_count = 0
	empty.demand_model.pop_total = 1000
	empty.wide.step_month(empty)
	assert_fn.call(empty.wide.season_warning == "", "Seasons: no demand means no warning")


static func _save(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.wide.set_climate("wet")
	world.wide.season_warning = "Shortage of power coming: build more power plants."
	var path: String = "user://test_seasons.city"
	SaveLoad.save_to_file(world, path)
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	assert_fn.call(loaded.wide.climate == "wet", "Seasons: climate comes back after saving")
	assert_fn.call(loaded.wide.season_warning.contains("power"), "Seasons: warning comes back after saving")
	var fresh: SimWorld = _world()
	assert_fn.call(fresh.wide.climate == "temperate" and fresh.wide.season_warning == "", "Seasons: a fresh city is temperate with no warning")
