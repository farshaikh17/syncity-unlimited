class_name TestAbandonmentRecovery
extends RefCounted
## Verification tests for T-023: abandonment recovery, unemployment grace period, and stat exclusion.


static func run(assert_fn: Callable) -> void:
	_test_grace_period_and_delayed_industry(assert_fn)
	_test_recovery_after_two_ok_months(assert_fn)
	_test_abandoned_excluded_from_pop_jobs_and_taxes(assert_fn)


static func _test_grace_period_and_delayed_industry(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(36, 10), "street")
	world.command_bus.place_road(Vector2i(4, 16), Vector2i(36, 16), "street")
	world.command_bus.place_road(Vector2i(10, 10), Vector2i(10, 16), "street")
	world.command_bus.place_road(Vector2i(26, 10), Vector2i(26, 16), "street")
	world.command_bus.place_service(Vector2i(2, 10), "wind_turbine")
	world.command_bus.place_service(Vector2i(2, 12), "wind_turbine")
	for px: int in range(3, 37):
		world.command_bus.place_service(Vector2i(px, 10), "power_line")
		world.command_bus.place_service(Vector2i(px, 16), "power_line")
	for py: int in range(10, 18):
		world.command_bus.place_service(Vector2i(4, py), "power_line")
	world.command_bus.place_service(Vector2i(3, 12), "power_line")
	world.command_bus.zone_area(Rect2i(6, 11, 20, 4), Zones.Type.RESIDENTIAL_LOW)

	world.tick(120) # 4 months with R only (grace period active)
	var r_total_m4: int = 0
	var r_aband_m4: int = 0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b["zone_cat"]) == Zones.Category.RESIDENTIAL:
			r_total_m4 += 1
			if bool(b.get("abandoned", false)):
				r_aband_m4 += 1
	assert_fn.call(r_total_m4 > 0, "R grows houses during first 4 months (%d)" % r_total_m4)
	assert_fn.call(r_aband_m4 == 0, "Grace period prevents unemployment abandonment before M6 without powered C/I (%d abandoned)" % r_aband_m4)

	# Zone industrial 4 months later and run to month 12.
	world.command_bus.zone_area(Rect2i(6, 17, 28, 4), Zones.Type.INDUSTRIAL_LOW)
	for px: int in range(4, 34):
		world.command_bus.place_service(Vector2i(px, 17), "power_line")
	world.tick(240) # Months 5..12

	var r_total_m12: int = 0
	var r_occupied_m12: int = 0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b["zone_cat"]) == Zones.Category.RESIDENTIAL:
			r_total_m12 += 1
			if not bool(b.get("abandoned", false)):
				r_occupied_m12 += 1
	assert_fn.call(r_total_m12 > 0 and r_occupied_m12 * 2 > r_total_m12, "After 12 months most houses are occupied (%d/%d)" % [r_occupied_m12, r_total_m12])
	assert_fn.call(world.demand_model.jobs_i > 0, "Industrial jobs grew after month 4 (%d)" % world.demand_model.jobs_i)


static func _test_recovery_after_two_ok_months(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(30, 10), "street")
	world.command_bus.place_service(Vector2i(2, 10), "wind_turbine")
	for px: int in range(3, 31):
		world.command_bus.place_service(Vector2i(px, 10), "power_line")
	world.command_bus.zone_area(Rect2i(6, 11, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(24, 11, 4, 2), Zones.Type.INDUSTRIAL_LOW)
	var bid_r: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(6, 11)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	world.spawn_building(int(world.lot_subdivider.get_lot_at(24, 11)["id"]), world.building_registry.get_def("ind_l_t1_2x2"), false)
	world.utilities.recompute(world)

	# Simulate previously abandoned house whose conditions and jobs are now OK.
	var b: Dictionary = world.buildings[bid_r] as Dictionary
	b["abandoned"] = true
	b["unemployed_ratio"] = 1.0
	b["unemployed_months"] = 4
	world.demand_model.recompute(world.buildings, world.tuning)
	assert_fn.call(world.demand_model.pop_total == 0, "Abandoned house excluded from pop_total before recovery")

	world.tick(30) # 1 OK month (still abandoned)
	assert_fn.call(bool(world.buildings[bid_r]["abandoned"]), "Abandoned house waits 2 OK months before recovery (month 1)")
	world.tick(30) # 2 OK months -> recovers
	assert_fn.call(not bool(world.buildings[bid_r]["abandoned"]), "Abandoned house recovers after 2 consecutive OK months")
	assert_fn.call(world.demand_model.pop_total == int(world.building_registry.get_def("res_l_t1_2x2")["residents"]), "Recovered house restores population (%d)" % world.demand_model.pop_total)


static func _test_abandoned_excluded_from_pop_jobs_and_taxes(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(20, 10), "street")
	world.command_bus.zone_area(Rect2i(6, 11, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(10, 11, 2, 2), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.zone_area(Rect2i(14, 11, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var bid_r: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(6, 11)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	var bid_c: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(10, 11)["id"]), world.building_registry.get_def("com_l_t1_2x2"), false)
	var bid_i: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(14, 11)["id"]), world.building_registry.get_def("ind_l_t1_2x2"), false)

	world.buildings[bid_r]["abandoned"] = true
	world.buildings[bid_c]["abandoned"] = true
	world.buildings[bid_i]["abandoned"] = true
	world.demand_model.recompute(world.buildings, world.tuning)
	var b_res: Dictionary = world.budget.step_month(world)
	assert_fn.call(world.demand_model.pop_total == 0, "Abandoned R excluded from pop_total")
	assert_fn.call(world.demand_model.jobs_c == 0, "Abandoned C excluded from jobs_c")
	assert_fn.call(world.demand_model.jobs_i == 0, "Abandoned I excluded from jobs_i")
	assert_fn.call(int(b_res["income"]) == 0, "Abandoned buildings produce 0 tax income")
