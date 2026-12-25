class_name TestOcHuntPowerWater
extends RefCounted
## Hunting faults a new player would hit: power and water shortages and their warnings (§3).
##
## Fault found by reading the code:
##   ui/notices.gd `find_warnings` only emits a "Not enough power" / "Not enough
##   water" warning when `supply > 0`. When a city has no power plant or water
##   tower at all, the supply is exactly 0, so the guard fails and NO warning is
##   shown - even though the city's zoned land and buildings have no power or
##   water. A new player who zones homes before building a plant is left guessing
##   why everything stays dark and dry.
##
## These tests assert the correct behaviour (a utility that is entirely missing
## should still be warned about) and therefore fail on the present code.


static func run(assert_fn: Callable) -> void:
	_test_power_warning_missing_when_no_plant(assert_fn)
	_test_water_warning_missing_when_no_tower(assert_fn)


## A home that needs power stands in a city with no power plant. The supply is 0,
## yet no power warning is raised.
static func _test_power_warning_missing_when_no_plant(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 64, 64)
	world.terrain.heights.fill(2.0)  # dry flat land above sea level
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(20, 4), "street")
	world.command_bus.zone_area(Rect2i(2, 5, 6, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(2, 5)
	var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2")
	world.spawn_building(int(lot["id"]), def)
	world.utilities.recompute(world)
	var supply: int = int(world.utilities.get_balance(world, "power_plant")["supply"])
	assert_fn.call(supply == 0, "No power plant means the city has no power supply (%d)" % supply)
	var ids: Array = Notices.find_warnings(world).map(func(n: Dictionary) -> String: return str(n["id"]))
	assert_fn.call(ids.has("power"), "A city with no power at all should warn the player (warnings: %s)" % str(ids))


## A home that needs water stands in a city with no water tower. The supply is 0,
## yet no water warning is raised.
static func _test_water_warning_missing_when_no_tower(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(2, 64, 64)
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(20, 4), "street")
	world.command_bus.zone_area(Rect2i(2, 5, 6, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(2, 5)
	var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2")
	world.spawn_building(int(lot["id"]), def)
	world.utilities.recompute(world)
	var supply: int = int(world.utilities.get_balance(world, "water_source")["supply"])
	assert_fn.call(supply == 0, "No water tower means the city has no water supply (%d)" % supply)
	var ids: Array = Notices.find_warnings(world).map(func(n: Dictionary) -> String: return str(n["id"]))
	assert_fn.call(ids.has("water"), "A city with no water at all should warn the player (warnings: %s)" % str(ids))
