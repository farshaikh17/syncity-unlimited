extends RefCounted
## Checks written by Gemini for sim/jam_finder.gd.



static func run(assert_fn: Callable) -> void:
	var r0: Dictionary = JamFinder.find_worst_jams_improved([])
	assert_fn.call(int(r0["total_jammed_roads"]) == 0, "empty jammed count")
	assert_fn.call((r0["top_jams"] as Array).is_empty(), "empty top jams")

	var r_ok: Dictionary = JamFinder.find_worst_jams_improved([{"id": "r1", "cars": 10, "lanes": 2, "length_tiles": 4}])
	assert_fn.call(int(r_ok["total_jammed_roads"]) == 0, "free flowing")

	var r_sig: Dictionary = JamFinder.find_worst_jams_improved([{
		"id": "r_sig", "cars": 210, "lanes": 2, "max_lanes": 4, "length_tiles": 4,
		"has_traffic_lights": true, "signal_delay_ratio": 0.62, "transit_stops_nearby": 1,
	}])
	var j_sig: Dictionary = (r_sig["top_jams"] as Array)[0]
	assert_fn.call(str(j_sig["cause_code"]) == "bad_lights", "bad_lights primary")
	assert_fn.call(str(j_sig["secondary_cause"]) == "too_few_lanes", "secondary cause")
	assert_fn.call(str(j_sig["cheapest_repair_action"]) == "retime_lights", "cheapest retime")
	assert_fn.call(bool(j_sig["clears_jam"]) == false, "severe not cleared by retime")
	assert_fn.call(str(j_sig["full_relief_action"]) == "widen_road", "stronger relief widen")

	var r_mild: Dictionary = JamFinder.find_worst_jams_improved([{
		"id": "r_mild", "cars": 32, "lanes": 2, "length_tiles": 4,
		"has_traffic_lights": true, "signal_delay_ratio": 0.50, "transit_stops_nearby": 1,
	}])
	assert_fn.call(bool((r_mild["top_jams"] as Array)[0]["clears_jam"]) == true, "mild cleared")

	var r_rail: Dictionary = JamFinder.find_worst_jams_improved([{
		"id": "r_rail", "cars": 360, "lanes": 4, "max_lanes": 4, "length_tiles": 10,
		"transit_stops_nearby": 0, "commuter_share": 0.85,
	}])
	var j_rail: Dictionary = (r_rail["top_jams"] as Array)[0]
	assert_fn.call(str(j_rail["cause_code"]) == "no_public_transport", "no transit")
	assert_fn.call(str(j_rail["cheapest_repair_action"]) == "add_bus_stop", "bus cheapest")
	assert_fn.call(str(j_rail["full_relief_action"]) == "add_train_station", "rail full relief")
	assert_fn.call(float(j_rail["value_score_per_1k"]) > 0.0, "value score positive")

	var r_br: Dictionary = JamFinder.find_worst_jams_improved([{
		"id": "r_br", "cars": 240, "lanes": 2, "length_tiles": 10,
		"is_bridge": true, "parallel_bridges": 1, "transit_stops_nearby": 1,
	}])
	assert_fn.call(str((r_br["top_jams"] as Array)[0]["cause_code"]) == "one_bridge", "one bridge")
	assert_fn.call(str((r_br["top_jams"] as Array)[0]["cheapest_repair_action"]) == "add_parallel_bridge", "parallel bridge")

	var r_ln: Dictionary = JamFinder.find_worst_jams_improved([{
		"id": "r_ln", "cars": 110, "lanes": 1, "max_lanes": 4, "length_tiles": 5, "transit_stops_nearby": 2,
	}])
	assert_fn.call(str((r_ln["top_jams"] as Array)[0]["cause_code"]) == "too_few_lanes", "too few lanes")
	assert_fn.call(str((r_ln["top_jams"] as Array)[0]["cheapest_repair_action"]) == "widen_road", "widen road")

	var r_edge: Dictionary = JamFinder.find_worst_jams_improved([
		{"id": "nan_r", "cars": NAN, "lanes": 2, "length_tiles": INF},
		{"id": "neg_r", "cars": -50, "lanes": -2, "length_tiles": -5},
		{"id": "huge_r", "cars": 1000000000.0, "lanes": 2, "length_tiles": 4, "transit_stops_nearby": 1},
		{"id": "", "cars": 500},
	])
	assert_fn.call(int(r_edge["total_roads_checked"]) == 3, "blank id skipped")
	assert_fn.call(int(r_edge["total_jammed_roads"]) == 1, "only huge jammed")
	assert_fn.call(float((r_edge["top_jams"] as Array)[0]["load_ratio"]) == JamFinder.MAX_LOAD_RATIO_CAP, "huge capped")

	var many: Array = []
	for i in range(8):
		many.append({"id": "m_%d" % i, "cars": 100 + i * 25, "lanes": 2, "length_tiles": 4})
	var r_many: Dictionary = JamFinder.find_worst_jams_improved(many)
	assert_fn.call((r_many["top_jams"] as Array).size() == 5, "top 5 cap")
	assert_fn.call(int(r_many["total_excess_cars"]) > 0, "city excess cars")
