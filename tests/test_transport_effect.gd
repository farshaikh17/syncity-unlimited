extends RefCounted
## Checks written by Gemini for sim/transport_effect.gd.



static func run(assert_fn: Callable) -> void:
	var base_stop: Dictionary = {"id": "s1", "mode": "bus", "x": 10.0, "y": 10.0, "wait_time_min": 5.0, "ticket_price": 2.0, "capacity_riders": 500.0, "existing_riders": 50.0}
	var base_groups: Array = [
		{"id": "g1", "x": 15.0, "y": 10.0, "car_commuters": 300, "wealth": "middle", "car_occupancy": 1.25, "route_road_ids": ["r_main", "r_bridge"]},
		{"id": "g2", "x": 20.0, "y": 10.0, "car_commuters": 200, "wealth": "poor", "car_occupancy": 1.5, "route_road_ids": ["r_main"]},
	]
	var r1: Dictionary = TransportEffect.evaluate_transport_effect_improved(base_stop, base_groups, {"r_main": 600.0})
	assert_fn.call(int(r1["total_people_switched"]) > 0, "positive switch")
	assert_fn.call(int(r1["total_cars_removed"]) <= int(r1["total_people_switched"]), "cars <= people")
	assert_fn.call(int(r1["estimated_monthly_fare_income"]) > 0, "fare income > 0")
	assert_fn.call(str((r1["cars_removed_by_road"] as Array)[0]["road_id"]) == "r_main", "top road r_main")
	assert_fn.call(float((r1["cars_removed_by_road"] as Array)[0]["relief_pct"]) > 0.0, "relief pct > 0")

	var r_str: Dictionary = TransportEffect.evaluate_transport_effect_improved(base_stop, base_groups, {}, false)
	assert_fn.call(int(r_str["total_people_switched"]) >= int(r1["total_people_switched"]), "grid detour <= straight")

	var gn: Array = [{"id": "gd", "x": 15.0, "y": 10.0, "car_commuters": 300, "dest_walk_m": 50.0, "route_road_ids": ["r1"]}]
	var gf: Array = [{"id": "gd", "x": 15.0, "y": 10.0, "car_commuters": 300, "dest_walk_m": 350.0, "route_road_ids": ["r1"]}]
	var gfar: Array = [{"id": "gd", "x": 15.0, "y": 10.0, "car_commuters": 300, "dest_walk_m": 500.0, "route_road_ids": ["r1"]}]
	assert_fn.call(int(TransportEffect.evaluate_transport_effect_improved(base_stop, gn)["total_people_switched"]) > int(TransportEffect.evaluate_transport_effect_improved(base_stop, gf)["total_people_switched"]), "near dest > far dest")
	assert_fn.call(int(TransportEffect.evaluate_transport_effect_improved(base_stop, gfar)["total_people_switched"]) == 0, "dest beyond max = 0")

	var g_clr: Array = [{"id": "gc", "x": 15.0, "y": 10.0, "car_commuters": 400, "road_congestion_ratio": 0.5, "route_road_ids": ["r1"]}]
	var g_jam: Array = [{"id": "gc", "x": 15.0, "y": 10.0, "car_commuters": 400, "road_congestion_ratio": 1.8, "route_road_ids": ["r1"]}]
	assert_fn.call(int(TransportEffect.evaluate_transport_effect_improved(base_stop, g_jam)["total_people_switched"]) > int(TransportEffect.evaluate_transport_effect_improved(base_stop, g_clr)["total_people_switched"]), "jam pushes to transit")

	var tiny: Dictionary = base_stop.duplicate()
	tiny["capacity_riders"] = 40.0
	tiny["existing_riders"] = 30.0
	var r_cr: Dictionary = TransportEffect.evaluate_transport_effect_improved(tiny, base_groups)
	assert_fn.call(int(r_cr["turned_away_commuters"]) > 0, "turned away > 0")
	assert_fn.call(bool(r_cr["needs_capacity_upgrade"]) == true, "needs upgrade")
	assert_fn.call(float(r_cr["final_crowding_ratio"]) <= TransportEffect.MAX_CRUSH_LOAD_RATIO + 0.02, "crush cap")

	var fast_s: Dictionary = base_stop.duplicate()
	fast_s["wait_time_min"] = 2.0
	var slow_s: Dictionary = base_stop.duplicate()
	slow_s["wait_time_min"] = 25.0
	assert_fn.call(int(TransportEffect.evaluate_transport_effect_improved(fast_s, base_groups)["total_people_switched"]) > int(TransportEffect.evaluate_transport_effect_improved(slow_s, base_groups)["total_people_switched"]), "fast > slow")

	var free_s: Dictionary = base_stop.duplicate()
	free_s["ticket_price"] = 0.0
	var hi_s: Dictionary = base_stop.duplicate()
	hi_s["ticket_price"] = 15.0
	var r_free: Dictionary = TransportEffect.evaluate_transport_effect_improved(free_s, base_groups)
	assert_fn.call(int(r_free["total_people_switched"]) > int(TransportEffect.evaluate_transport_effect_improved(hi_s, base_groups)["total_people_switched"]), "free > pricey")
	assert_fn.call(int(r_free["estimated_monthly_fare_income"]) == 0, "free income 0")

	var zc: Dictionary = base_stop.duplicate()
	zc["capacity_riders"] = 0.0
	var r_zc: Dictionary = TransportEffect.evaluate_transport_effect_improved(zc, base_groups)
	assert_fn.call(int(r_zc["total_people_switched"]) == 0, "zero cap 0 switched")
	assert_fn.call(bool(r_zc["needs_capacity_upgrade"]) == true, "zero cap needs upgrade")

	var r_nan: Dictionary = TransportEffect.evaluate_transport_effect_improved(
		{"id": "sn", "mode": "bad", "x": NAN, "y": INF, "wait_time_min": -5.0, "ticket_price": NAN, "capacity_riders": 500.0},
		[{"id": "gn", "x": 1.0, "y": 1.0, "car_commuters": 100, "car_occupancy": -2.0, "route_road_ids": ["r1"]}]
	)
	assert_fn.call(str(r_nan["mode"]) == "bus", "unknown mode -> bus")
	assert_fn.call(int(r_nan["total_people_switched"]) >= 0, "NaN safe")

	var r_huge: Dictionary = TransportEffect.evaluate_transport_effect_improved(base_stop, [{"id": "gh", "x": 12.0, "y": 10.0, "car_commuters": 100000000.0, "route_road_ids": ["r1"]}])
	assert_fn.call(float(r_huge["final_crowding_ratio"]) <= TransportEffect.MAX_CRUSH_LOAD_RATIO + 0.02, "huge capped")

	var d1: Dictionary = TransportEffect.evaluate_transport_effect_improved(base_stop, base_groups)
	var d2: Dictionary = TransportEffect.evaluate_transport_effect_improved(base_stop, base_groups)
	assert_fn.call(int(d1["total_people_switched"]) == int(d2["total_people_switched"]), "deterministic")
