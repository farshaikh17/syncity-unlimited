extends RefCounted
## Checks written by Gemini for sim/re_route.gd.


static func run(assert_fn: Callable) -> void:
	var adj: Dictionary = {
		0: [[1, 10.0], [2, 12.0]],
		1: [[0, 10.0], [3, 10.0]],
		2: [[0, 12.0], [3, 12.0]],
		3: [[1, 10.0], [2, 12.0], [4, 8.0]],
		4: [[3, 8.0]],
	}
	var c_ok: Array[Dictionary] = [{"id": 1, "prev_node": 0, "next_node": 2, "path": PackedInt32Array([2, 3]), "goal": 3, "stuck_time_s": 0.0, "status": "driving"}]
	var r1: Dictionary = ReRoute.reroute_cars(adj, [Vector2i(1, 3)], c_ok, 1.0)
	assert_fn.call(int(r1["unaffected"]) == 1 and int(r1["rerouted"]) == 0, "unaffected untouched")
	var c_det: Array[Dictionary] = [{"id": 2, "prev_node": 0, "next_node": 0, "path": PackedInt32Array([0, 1, 3]), "goal": 3, "stuck_time_s": 0.0, "status": "driving"}]
	var r2: Dictionary = ReRoute.reroute_cars(adj, [Vector2i(1, 3)], c_det, 1.0)
	assert_fn.call(int(r2["rerouted"]) == 1, "detour rerouted")
	assert_fn.call(((r2["cars"] as Array)[0] as Dictionary)["path"] == PackedInt32Array([0, 2, 3]), "detour path exact")
	assert_fn.call(absf(float(((r2["cars"] as Array)[0] as Dictionary)["route_cost"]) - 24.0) < 0.01, "route_cost tracked")
	var c_ut: Array[Dictionary] = [{"id": 3, "prev_node": 1, "next_node": 3, "path": PackedInt32Array([3]), "goal": 3, "stuck_time_s": 0.0, "status": "driving"}]
	var r3: Dictionary = ReRoute.reroute_cars(adj, [Vector2i(1, 3)], c_ut, 1.0)
	assert_fn.call(int(r3["turned_around"]) == 1, "broken edge triggers U-turn")
	assert_fn.call(((r3["cars"] as Array)[0] as Dictionary)["path"] == PackedInt32Array([1, 0, 2, 3]), "U-turn route exact")
	var adj_ut: Dictionary = {0: [[1, 5.0], [3, 5.0]], 1: [[2, 100.0], [4, 5.0]], 2: [[3, 100.0]], 3: [], 4: [[3, 5.0]]}
	var c_cut: Array[Dictionary] = [{"id": 9, "prev_node": 0, "next_node": 1, "path": PackedInt32Array([1, 4, 3]), "goal": 3, "stuck_time_s": 0.0, "status": "driving"}]
	var r_cut: Dictionary = ReRoute.reroute_cars(adj_ut, [Vector2i(1, 4)], c_cut, 1.0, false, true)
	assert_fn.call(int(r_cut["turned_around"]) == 1 and ((r_cut["cars"] as Array)[0] as Dictionary)["path"] == PackedInt32Array([0, 3]), "cost-based U-turn chosen")
	var adj_ow: Dictionary = {0: [[1, 10.0], [2, 10.0]], 1: [[3, 10.0]], 2: [[3, 10.0]], 3: []}
	var c_ow: Array[Dictionary] = [{"id": 10, "prev_node": 1, "next_node": 3, "path": PackedInt32Array([3]), "goal": 3, "stuck_time_s": 0.0, "status": "driving"}]
	var r_ow: Dictionary = ReRoute.reroute_cars(adj_ow, [Vector2i(1, 3)], c_ow, 10.0, false)
	assert_fn.call(int(r_ow["stuck"]) == 1 and int(r_ow["turned_around"]) == 0, "one-way blocks reverse U-turn")
	var c_st: Array[Dictionary] = [{"id": 4, "prev_node": 4, "next_node": 3, "path": PackedInt32Array([3, 1, 0]), "goal": 0, "stuck_time_s": 0.0, "status": "driving"}]
	var r4: Dictionary = ReRoute.reroute_cars(adj, [Vector2i(3, 4)], c_st, 10.0)
	assert_fn.call(int(r4["stuck"]) == 1 and int(r4["despawned"]) == 0, "stuck at 10s")
	var r5: Dictionary = ReRoute.reroute_cars(adj, [Vector2i(3, 4)], r4["cars"] as Array[Dictionary], 20.0)
	assert_fn.call(int(r5["despawned"]) == 1, "despawned at 30s")
	var r6: Dictionary = ReRoute.reroute_cars(adj, [Vector2i(3, 4)], r5["cars"] as Array[Dictionary], 10.0)
	assert_fn.call(int(r6["despawned"]) == 0 and int(r6["stuck"]) == 0, "no double count")
	var r_rec: Dictionary = ReRoute.reroute_cars(adj, [], r4["cars"] as Array[Dictionary], 1.0)
	assert_fn.call(int(r_rec["rerouted"]) == 1, "recovers on repair")
	var r0: Dictionary = ReRoute.reroute_cars({}, [], [], 0.0)
	assert_fn.call(int(r0["unaffected"]) == 0 and int(r0["rerouted"]) == 0, "empty safe")
	var r_neg: Dictionary = ReRoute.reroute_cars(adj, [Vector2i(3, 4)], c_st, -50.0)
	assert_fn.call(float(((r_neg["cars"] as Array)[0] as Dictionary)["stuck_time_s"]) == 0.0, "negative dt clamped")
	var r_huge: Dictionary = ReRoute.reroute_cars(adj, [Vector2i(3, 4)], c_st, 1000000000.0)
	assert_fn.call(int(r_huge["despawned"]) == 1, "huge dt despawns")
	assert_fn.call(int(ReRoute.reroute_cars(adj, [Vector2i(3, 4)], c_st, NAN)["stuck"]) == 1, "NaN dt safe")
	assert_fn.call(((ReRoute.reroute_cars(adj, [Vector2i(1, 3)], c_det, 2.0)["cars"] as Array)[0] as Dictionary)["path"] == PackedInt32Array([0, 2, 3]), "deterministic")
	assert_fn.call(int(r2["unique_goals_solved"]) == 1, "1 unique goal solved")
	assert_fn.call(int(r1["unique_goals_solved"]) == 0, "0 goals solved when unaffected")
	assert_fn.call(str(((r5["cars"] as Array)[0] as Dictionary)["status"]) == "despawned", "despawned status exact")
