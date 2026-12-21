class_name TestUtilities
extends RefCounted
## Unit tests for UtilitiesSystem flood-fill connectivity and distance-based capacity limits.


static func run(assert_fn: Callable) -> void:
	_test_connectivity_and_bridging(assert_fn)
	_test_over_capacity_drops_farthest(assert_fn)


static func _test_connectivity_and_bridging(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(14, 4), "street")
	world.command_bus.zone_area(Rect2i(2, 5, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(8, 5, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot_near: Dictionary = world.lot_subdivider.get_lot_at(2, 5)
	var lot_far: Dictionary = world.lot_subdivider.get_lot_at(8, 5)
	var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2")
	var bid_near: int = world.spawn_building(int(lot_near["id"]), def)
	var bid_far: int = world.spawn_building(int(lot_far["id"]), def)

	world.command_bus.place_service(Vector2i(2, 7), "wind_turbine")
	world.command_bus.place_service(Vector2i(3, 7), "water_tower")

	assert_fn.call(bool(world.buildings[bid_near]["has_power"]) and bool(world.buildings[bid_near]["has_water"]), "Adjacent connected building has power and water")
	assert_fn.call(not bool(world.buildings[bid_far]["has_power"]) and not bool(world.buildings[bid_far]["has_water"]), "Disconnected building across gap lacks power and water")

	for x: int in range(4, 8):
		world.command_bus.place_service(Vector2i(x, 5), "power_line")
		world.command_bus.place_service(Vector2i(x, 5), "water_pipe")
	assert_fn.call(bool(world.buildings[bid_far]["has_power"]) and bool(world.buildings[bid_far]["has_water"]), "Power lines and pipes bridge gap to restore service")


static func _test_over_capacity_drops_farthest(assert_fn: Callable) -> void:
	var def_heavy: Dictionary = BuildingRegistry.new().get_def("res_h_t1_2x2") # 20 power_use
	var w2: SimWorld = SimWorld.new(42, 32, 32)
	w2.terrain.heights.fill(2.0)
	w2.command_bus.place_road(Vector2i(2, 4), Vector2i(20, 4), "street")
	w2.command_bus.zone_area(Rect2i(2, 5, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	w2.command_bus.zone_area(Rect2i(6, 5, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	w2.command_bus.zone_area(Rect2i(10, 5, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var b1: int = w2.spawn_building(int(w2.lot_subdivider.get_lot_at(2, 5)["id"]), def_heavy) # 20 use
	var b2: int = w2.spawn_building(int(w2.lot_subdivider.get_lot_at(6, 5)["id"]), def_heavy) # 20 use
	var b3: int = w2.spawn_building(int(w2.lot_subdivider.get_lot_at(10, 5)["id"]), def_heavy) # 20 use
	for x: int in range(4, 10):
		w2.command_bus.place_service(Vector2i(x, 5), "power_line")
	w2.command_bus.place_service(Vector2i(2, 7), "wind_turbine") # capacity = 50 < 60 demand

	assert_fn.call(bool(w2.buildings[b1]["has_power"]), "Over-capacity keeps closest building powered (20/50)")
	assert_fn.call(bool(w2.buildings[b2]["has_power"]), "Over-capacity keeps second building powered (40/50)")
	assert_fn.call(not bool(w2.buildings[b3]["has_power"]), "Over-capacity drops farthest building first (60 > 50)")
