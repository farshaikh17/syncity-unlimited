class_name TestCityLayers
extends RefCounted
## Unit tests for PollutionSystem, LandValueSystem, CrimeSystem, and DesirabilitySystem (§4-7).


static func run(assert_fn: Callable) -> void:
	_test_coal_plant_pollution_and_land_value(assert_fn)
	_test_water_bonus_and_police_crime(assert_fn)
	_test_empty_plot_sensitivity(assert_fn)


static func _test_coal_plant_pollution_and_land_value(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.water_bonus_layer.fill(0.0)
	world.command_bus.place_service(Vector2i(8, 8), "coal_plant")
	world.tick(60) # 2 months

	var pol_near: float = world.pollution_air_layer.get_value(8, 8)
	var pol_adj: float = world.pollution_air_layer.get_value(11, 8)
	var pol_far: float = world.pollution_air_layer.get_value(28, 28)
	assert_fn.call(pol_near > 20.0 and pol_adj > pol_far, "Coal plant raises nearby air pollution (near=%.1f, adj=%.1f, far=%.1f)" % [pol_near, pol_adj, pol_far])

	var lv_near: float = world.land_value_layer.get_value(8, 8)
	var lv_far: float = world.land_value_layer.get_value(28, 28)
	assert_fn.call(lv_near < lv_far, "Coal plant pollution lowers nearby land value (%.1f < %.1f)" % [lv_near, lv_far])


static func _test_water_bonus_and_police_crime(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.terrain.set_corner_height(5, 5, -5.0)
	world.terrain.set_corner_height(6, 5, -5.0)
	world.terrain.set_corner_height(5, 6, -5.0)
	world.terrain.set_corner_height(6, 6, -5.0)
	world.water_bonus_layer = LandValueSystem.build_water_bonus_layer(world.terrain, 40.0, 4)
	world.command_bus.place_road(Vector2i(18, 20), Vector2i(24, 20), "street")
	world.command_bus.place_service(Vector2i(19, 18), "police_station")
	world.tick(30)

	assert_fn.call(world.land_value_layer.get_value(7, 5) > world.land_value_layer.get_value(25, 25), "Water adjacency raises land value")
	assert_fn.call(world.coverage_police_layer.get_value(1, 1) == 0.0 and world.crime_layer.get_value(20, 20) < world.crime_layer.get_value(1, 1), "Police coverage reduces crime")


static func _test_empty_plot_sensitivity(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(8, 8), Vector2i(20, 8), "street")
	world.command_bus.zone_area(Rect2i(8, 9, 12, 2), Zones.Type.RESIDENTIAL_LOW)
	world.tick(60) # 2 months: pollution and land value are worked out

	# Find an empty zoned plot (zoned but no building yet).
	var any_empty: bool = false
	var lv_empty: float = 0.0
	for y: int in range(9, 11):
		for x: int in range(8, 20):
			var bid: int = world.tile_to_building[y * 32 + x]
			if bid < 0 and int(world.zone_layer.get_value(x, y)) != Zones.Type.NONE:
				any_empty = true
				lv_empty = world.land_value_layer.get_value(x, y)
				break
		if any_empty:
			break
	assert_fn.call(any_empty, "Empty plot: zoned plots exist without buildings")
	assert_fn.call(lv_empty >= 0.0 and lv_empty <= 255.0, "Empty plot: land value is in range (%.1f)" % [lv_empty])
