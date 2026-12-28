extends RefCounted
## Checks written by Gemini for sim/fire_and_rescue.gd.


static func run(assert_fn: Callable) -> void:
	var r0: Dictionary = FireAndRescue.simulate_incident([], [], 0.0, 30)
	assert_fn.call(int(r0["total_ignited"]) == 0 and int(r0["burned_down_count"]) == 0, "empty incident safe")

	var b_list: Array = [
		{"id": "b1", "tile_x": 0, "tile_y": 0, "flammability": 1.2, "has_water": true, "arrival_minutes": 18.0, "fire_power": 1.0},
		{"id": "b2", "tile_x": 1, "tile_y": 0, "flammability": 1.2, "has_water": true, "arrival_minutes": 18.0, "fire_power": 1.0},
	]
	var a: Dictionary = FireAndRescue.simulate_incident(b_list, ["b1"], 0.5, 45)
	var b: Dictionary = FireAndRescue.simulate_incident(b_list, ["b1"], 0.5, 45)
	assert_fn.call(a == b, "identical incident inputs produce identical outputs")

	var fast: Dictionary = FireAndRescue.simulate_building_fire(2.0, 1.0, true, 1.0)
	assert_fn.call(not bool(fast["burned_down"]) and float(fast["damage_pct"]) < 15.0, "2-min arrival causes low damage")

	var med: Dictionary = FireAndRescue.simulate_building_fire(8.0, 1.0, true, 1.0)
	assert_fn.call(not bool(med["burned_down"]) and float(med["damage_pct"]) > float(fast["damage_pct"]), "8-min arrival causes more damage than 2-min")

	var slow: Dictionary = FireAndRescue.simulate_building_fire(25.0, 1.0, true, 1.0)
	assert_fn.call(bool(slow["burned_down"]) and float(slow["damage_pct"]) == 100.0, "25-min arrival burns building down")

	var zero_arr: Dictionary = FireAndRescue.simulate_building_fire(0.0, 1.0, true, 1.0)
	assert_fn.call(not bool(zero_arr["burned_down"]) and float(zero_arr["damage_pct"]) < 5.0, "zero arrival extinguishes immediately")

	var neg_arr: Dictionary = FireAndRescue.simulate_building_fire(-10.0, -5.0, true, -2.0)
	assert_fn.call(float(neg_arr["arrival_minutes"]) == 0.0 and float(neg_arr["damage_pct"]) >= 0.0, "negative inputs clamped cleanly")

	var huge_arr: Dictionary = FireAndRescue.simulate_building_fire(99999.0, 99.0, false, 0.0)
	assert_fn.call(bool(huge_arr["burned_down"]) and float(huge_arr["damage_pct"]) == 100.0, "huge arrival burns down cleanly")

	var dry: Dictionary = FireAndRescue.simulate_building_fire(8.0, 1.0, false, 1.0)
	assert_fn.call(float(dry["damage_pct"]) > float(med["damage_pct"]), "missing water increases fire damage")

	var strong: Dictionary = FireAndRescue.simulate_building_fire(10.0, 1.0, false, 3.0)
	var weak: Dictionary = FireAndRescue.simulate_building_fire(10.0, 1.0, false, 0.5)
	assert_fn.call(float(strong["damage_pct"]) < float(weak["damage_pct"]), "higher fire_power reduces damage")

	var t_near: float = FireAndRescue.compute_arrival_minutes(10.0, 1.0, 1)
	var t_far: float = FireAndRescue.compute_arrival_minutes(100.0, 1.0, 1)
	assert_fn.call(t_far > t_near * 9.0, "farther tile distance increases arrival time")

	var t_jam: float = FireAndRescue.compute_arrival_minutes(100.0, 0.3, 1)
	assert_fn.call(t_jam > t_far * 3.0, "heavy traffic slows fire arrival")

	var t_upg: float = FireAndRescue.compute_arrival_minutes(100.0, 1.0, 5)
	assert_fn.call(t_upg < t_far, "upgraded fire station arrives faster")

	assert_fn.call(FireAndRescue.compute_arrival_minutes(0.0) == 0.0, "zero distance gives 0 arrival")
	assert_fn.call(FireAndRescue.compute_arrival_minutes(-20.0) == 0.0, "negative distance clamped to 0 arrival")

	var r_res: float = FireAndRescue.compute_ignition_risk("residential", 10.0, 1.0, 0.5, false)
	var r_ind: float = FireAndRescue.compute_ignition_risk("industrial", 10.0, 1.0, 0.5, false)
	var r_ab: float = FireAndRescue.compute_ignition_risk("residential", 10.0, 1.0, 0.5, true)
	var r_old: float = FireAndRescue.compute_ignition_risk("residential", 80.0, 1.0, 0.5, false)
	var r_cov: float = FireAndRescue.compute_ignition_risk("residential", 10.0, 1.0, 1.0, false)
	assert_fn.call(r_ind > r_res, "industrial has higher ignition risk than residential")
	assert_fn.call(r_ab > r_res, "abandoned building has higher ignition risk")
	assert_fn.call(r_old > r_res, "older building has higher ignition risk")
	assert_fn.call(r_cov < r_res, "full station coverage reduces ignition risk")

	var r_neg: float = FireAndRescue.compute_ignition_risk("unknown", -50.0, -2.0, -1.0, false)
	var r_big: float = FireAndRescue.compute_ignition_risk("industrial", 9999.0, 99.0, 0.0, true)
	assert_fn.call(r_neg >= 0.0 and r_neg <= FireAndRescue.MAX_IGNITION_PROB and r_big <= FireAndRescue.MAX_IGNITION_PROB, "ignition risk bounded")

	assert_fn.call(int(a["spread_count"]) >= 1, "fire spreads to adjacent building 8m away when arrival is slow")

	var far_list: Array = [
		{"id": "f1", "tile_x": 0, "tile_y": 0, "flammability": 1.5, "has_water": false, "arrival_minutes": 40.0, "fire_power": 1.0},
		{"id": "f2", "tile_x": 5, "tile_y": 0, "flammability": 1.5, "has_water": false, "arrival_minutes": 40.0, "fire_power": 1.0},
	]
	var far_res: Dictionary = FireAndRescue.simulate_incident(far_list, ["f1"], 1.0, 45)
	assert_fn.call(int(far_res["spread_count"]) == 0, "fire does not jump past 24m spread radius")

	var fast_block: Array = [
		{"id": "s1", "tile_x": 0, "tile_y": 0, "flammability": 1.0, "has_water": true, "arrival_minutes": 2.0, "fire_power": 1.2},
		{"id": "s2", "tile_x": 1, "tile_y": 0, "flammability": 1.0, "has_water": true, "arrival_minutes": 2.0, "fire_power": 1.2},
	]
	var fast_res: Dictionary = FireAndRescue.simulate_incident(fast_block, ["s1"], 0.0, 30)
	assert_fn.call(int(fast_res["spread_count"]) == 0 and int(fast_res["burned_down_count"]) == 0, "fast arrival stops spread and burn-down")

	var calm_block: Array = [
		{"id": "w1", "tile_x": 0, "tile_y": 0, "flammability": 1.0, "has_water": true, "arrival_minutes": 25.0, "fire_power": 1.0},
		{"id": "w2", "tile_x": 2, "tile_y": 0, "flammability": 1.0, "has_water": true, "arrival_minutes": 25.0, "fire_power": 1.0},
	]
	var r_calm: Dictionary = FireAndRescue.simulate_incident(calm_block, ["w1"], 0.0, 30)
	var r_wind: Dictionary = FireAndRescue.simulate_incident(calm_block, ["w1"], 1.8, 30)
	assert_fn.call(int(r_wind["total_ignited"]) >= int(r_calm["total_ignited"]), "wind increases or matches fire spread")

	var m_b: Array = []
	for i: int in range(500):
		m_b.append({"id": "m_" + str(i), "building_type": "industrial", "age_years": 40.0, "flammability": 1.4, "station_coverage": 0.1, "abandoned": true})
	var ig1: Array[String] = FireAndRescue.check_monthly_ignitions(m_b, 5, 123)
	var ig2: Array[String] = FireAndRescue.check_monthly_ignitions(m_b, 5, 123)
	assert_fn.call(ig1 == ig2 and ig1.size() > 0, "deterministic monthly ignitions trigger on high-risk stock")

	assert_fn.call(str(far_res["buildings"][0]["status"]) == "burned_down", "unattended fire burns building down to rubble")
