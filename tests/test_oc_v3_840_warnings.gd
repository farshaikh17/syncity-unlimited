class_name TestOcV3_840Warnings
extends RefCounted
## V3-840: every advisor message and warning appears in a city that has that problem.
## Tests that Notices.find_warnings reports each problem the city has, including
## the case where the city has no power plant or water tower at all (supply is
## exactly zero, which the warning code currently skips).


static func run(assert_fn: Callable) -> void:
	_test_debt_warning(assert_fn)
	_test_power_not_enough(assert_fn)
	_test_power_no_plant(assert_fn)
	_test_water_not_enough(assert_fn)
	_test_water_no_tower(assert_fn)


## "debt" appears when funds are negative.
static func _test_debt_warning(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 32, 32)
	world.funds = -1
	var ids: Array = Notices.find_warnings(world).map(func(n: Dictionary) -> String: return str(n["id"]))
	assert_fn.call(ids.has("debt"), "Debt warning should appear when funds are negative (warnings: %s)" % str(ids))


## "power" appears when use exceeds 90%% of supply (supply > 0).
static func _test_power_not_enough(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(2, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(34, 4), "street")
	world.command_bus.zone_area(Rect2i(2, 5, 32, 2), Zones.Type.RESIDENTIAL_LOW)
	var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2")  # power_use 3
	var spawned: int = 0
	for y: int in range(5, 7):
		for x: int in range(2, 34):
			var lot: Dictionary = world.lot_subdivider.get_lot_at(x, y)
			if lot and int(lot.get("building_id", -1)) < 0:
				world.spawn_building(int(lot["id"]), def)
				spawned += 1
	world.command_bus.place_service(Vector2i(2, 7), "wind_turbine")  # capacity 50
	world.utilities.recompute(world)
	var power: Dictionary = world.utilities.get_balance(world, "power_plant")
	assert_fn.call(spawned > 0, "Spawned at least one building (%d)" % spawned)
	assert_fn.call(int(power["use"]) > int(power["supply"]) * 9 / 10, "Power use exceeds 90%% of supply (%d > %d)" % [int(power["use"]), int(power["supply"])])
	var ids: Array = Notices.find_warnings(world).map(func(n: Dictionary) -> String: return str(n["id"]))
	assert_fn.call(ids.has("power"), "Power warning should appear when use exceeds 90%% of supply (warnings: %s)" % str(ids))


## "power" appears even when supply is exactly zero - no power plant at all.
static func _test_power_no_plant(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(3, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(20, 4), "street")
	world.command_bus.zone_area(Rect2i(2, 5, 4, 2), Zones.Type.RESIDENTIAL_LOW)
	var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2")  # power_use 3, density 1 (power not skipped)
	var spawned: int = 0
	for y: int in range(5, 7):
		for x: int in range(2, 6):
			var lot: Dictionary = world.lot_subdivider.get_lot_at(x, y)
			if lot and int(lot.get("building_id", -1)) < 0:
				world.spawn_building(int(lot["id"]), def)
				spawned += 1
	world.utilities.recompute(world)
	var power: Dictionary = world.utilities.get_balance(world, "power_plant")
	assert_fn.call(spawned > 0, "Spawned at least one building (%d)" % spawned)
	assert_fn.call(int(power["supply"]) == 0, "No power plant means zero supply (%d)" % int(power["supply"]))
	assert_fn.call(int(power["use"]) > 0, "Buildings need power (%d)" % int(power["use"]))
	var ids: Array = Notices.find_warnings(world).map(func(n: Dictionary) -> String: return str(n["id"]))
	assert_fn.call(ids.has("power"), "Power warning should appear when there is no power at all (warnings: %s)" % str(ids))


## "water" appears when use exceeds 90%% of supply (supply > 0).
static func _test_water_not_enough(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(4, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(34, 4), "street")
	world.command_bus.zone_area(Rect2i(2, 5, 32, 2), Zones.Type.RESIDENTIAL_LOW)
	var def: Dictionary = world.building_registry.get_def("res_m_t1_2x2")  # density 2, water_use 5
	var spawned: int = 0
	for y: int in range(5, 7):
		for x: int in range(2, 34):
			var lot: Dictionary = world.lot_subdivider.get_lot_at(x, y)
			if lot and int(lot.get("building_id", -1)) < 0:
				world.spawn_building(int(lot["id"]), def)
				spawned += 1
	world.command_bus.place_service(Vector2i(2, 7), "water_tower")  # capacity 100
	world.utilities.recompute(world)
	var water: Dictionary = world.utilities.get_balance(world, "water_source")
	assert_fn.call(spawned > 0, "Spawned at least one building (%d)" % spawned)
	assert_fn.call(int(water["use"]) > int(water["supply"]) * 9 / 10, "Water use exceeds 90%% of supply (%d > %d)" % [int(water["use"]), int(water["supply"])])
	var ids: Array = Notices.find_warnings(world).map(func(n: Dictionary) -> String: return str(n["id"]))
	assert_fn.call(ids.has("water"), "Water warning should appear when use exceeds 90%% of supply (warnings: %s)" % str(ids))


## "water" appears even when supply is exactly zero - no water tower at all.
static func _test_water_no_tower(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(20, 4), "street")
	world.command_bus.zone_area(Rect2i(2, 5, 4, 2), Zones.Type.RESIDENTIAL_LOW)
	var def: Dictionary = world.building_registry.get_def("res_m_t1_2x2")  # density 2, water_use 5 (water not skipped)
	var spawned: int = 0
	for y: int in range(5, 7):
		for x: int in range(2, 6):
			var lot: Dictionary = world.lot_subdivider.get_lot_at(x, y)
			if lot and int(lot.get("building_id", -1)) < 0:
				world.spawn_building(int(lot["id"]), def)
				spawned += 1
	world.utilities.recompute(world)
	var water: Dictionary = world.utilities.get_balance(world, "water_source")
	assert_fn.call(spawned > 0, "Spawned at least one building (%d)" % spawned)
	assert_fn.call(int(water["supply"]) == 0, "No water tower means zero supply (%d)" % int(water["supply"]))
	assert_fn.call(int(water["use"]) > 0, "Buildings need water (%d)" % int(water["use"]))
	var ids: Array = Notices.find_warnings(world).map(func(n: Dictionary) -> String: return str(n["id"]))
	assert_fn.call(ids.has("water"), "Water warning should appear when there is no water at all (warnings: %s)" % str(ids))
