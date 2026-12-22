class_name TestServices
extends RefCounted
## Unit tests for road-network service coverage decay, road-only reachability, and capacity scaling (§10).


static func run(assert_fn: Callable) -> void:
	_test_road_coverage_falloff_and_disconnect(assert_fn)
	_test_service_capacity_scaling(assert_fn)


static func _test_road_coverage_falloff_and_disconnect(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(35, 5), "street")
	# Disconnected road just 3 tiles away vertically (no road link).
	world.command_bus.place_road(Vector2i(4, 8), Vector2i(10, 8), "street")
	world.command_bus.place_service(Vector2i(2, 3), "police_station") # radius 24

	var cov_near: float = world.coverage_police_layer.get_value(4, 5)
	var cov_mid: float = world.coverage_police_layer.get_value(14, 5)
	var cov_out: float = world.coverage_police_layer.get_value(32, 5)
	var cov_disconnected: float = world.coverage_police_layer.get_value(5, 8)

	assert_fn.call(cov_near > cov_mid and cov_mid > 0.0, "Police coverage decreases linearly along road (%.1f > %.1f)" % [cov_near, cov_mid])
	assert_fn.call(is_equal_approx(cov_out, 0.0), "Police coverage stops beyond radius")
	assert_fn.call(is_equal_approx(cov_disconnected, 0.0), "Disconnected road receives zero coverage despite short straight-line distance")
	assert_fn.call(world.get_service_upkeep() == 80, "Police station contributes 80 monthly service upkeep")


static func _test_service_capacity_scaling(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(24, 5), "street")
	world.command_bus.zone_area(Rect2i(6, 6, 6, 2), Zones.Type.RESIDENTIAL_LOW)
	var def_big: Dictionary = world.building_registry.get_def("res_h_t3_4x4") # 1100 residents (exceeds school cap 800)
	for x: int in [6, 10]:
		var lot: Dictionary = world.lot_subdivider.get_lot_at(x, 6)
		if not lot.is_empty():
			world.spawn_building(int(lot["id"]), def_big, false)
	world.command_bus.place_service(Vector2i(2, 3), "elementary_school") # capacity 800

	var cov_at_start: float = world.coverage_education_layer.get_value(4, 5)
	assert_fn.call(cov_at_start > 0.0 and cov_at_start < 200.0, "Over-capacity scales down service coverage (%.1f)" % cov_at_start)
