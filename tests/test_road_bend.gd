extends RefCounted
## The bend geometry (sim/road_bend.gd), checks written by Gemini.


static func run(assert_fn: Callable) -> void:
	var r1: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(50.0, 0.0), Vector2(50.0, 50.0), "street")
	assert_fn.call(bool(r1["valid"]), "90 deg left street valid")
	assert_fn.call(absf(float(r1["radius"]) - 8.0) < 0.001, "street min radius 8m")
	assert_fn.call(int(r1["lanes"]) == 2, "street 2 lanes")
	assert_fn.call(int(r1["turn_sign"]) == 1, "left turn sign +1")

	var r2: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(50.0, 0.0), Vector2(50.0, -50.0), "street")
	assert_fn.call(bool(r2["valid"]) and int(r2["turn_sign"]) == -1, "90 deg right turn")

	var rh: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(200.0, 0.0), Vector2(200.0, 200.0), "highway")
	assert_fn.call(bool(rh["valid"]) and absf(float(rh["radius"]) - 32.0) < 0.001, "highway min radius 32m")
	assert_fn.call((rh["lane_edges"] as Array).size() == 6, "highway 6 lanes")

	var ra: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(100.0, 0.0), Vector2(100.0, 100.0), "avenue")
	assert_fn.call(bool(ra["valid"]) and absf(float(ra["radius"]) - 16.0) < 0.001, "avenue min radius 16m")

	var ral: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(50.0, 0.0), Vector2(50.0, 50.0), "alley")
	assert_fn.call(bool(ral["valid"]) and absf(float(ral["radius"]) - 6.0) < 0.001, "alley min radius 6m")

	var rrm: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(50.0, 0.0), Vector2(50.0, 50.0), "ramp")
	assert_fn.call(bool(rrm["valid"]) and absf(float(rrm["radius"]) - 12.0) < 0.001, "ramp min radius 12m")

	var rs: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(20.0, 0.0), Vector2(40.0, 0.0), "street")
	assert_fn.call(bool(rs["valid"]) and bool(rs["is_straight"]), "straight road valid")

	var rz: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(10.0, 0.0), "street")
	assert_fn.call(not bool(rz["valid"]), "zero-length segment rejected")

	var rn: Dictionary = RoadBend.compute_bend(Vector2(-100.0, -50.0), Vector2(-20.0, -50.0), Vector2(-20.0, -150.0), "avenue")
	assert_fn.call(bool(rn["valid"]), "negative coordinates valid")

	var rnr: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(50.0, 0.0), Vector2(50.0, 50.0), "street", -25.0)
	assert_fn.call(bool(rnr["valid"]) and absf(float(rnr["radius"]) - 8.0) < 0.001, "negative requested radius -> min_radius")

	var rhuge: Dictionary = RoadBend.compute_bend(Vector2(1000000.0, 1000000.0), Vector2(1000200.0, 1000000.0), Vector2(1000200.0, 1000200.0), "highway")
	assert_fn.call(bool(rhuge["valid"]), "huge coordinates valid")

	var rclamp: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(50.0, 0.0), Vector2(50.0, 50.0), "street", 1000000000.0)
	assert_fn.call(bool(rclamp["valid"]) and bool(rclamp["clamped_by_length"]), "huge requested radius clamped")

	var rhair: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(50.0, 0.0), Vector2(0.0, 0.0), "street")
	assert_fn.call(not bool(rhair["valid"]), "180 deg hairpin rejected")

	var rshort: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(5.0, 0.0), Vector2(5.0, 5.0), "street")
	assert_fn.call(not bool(rshort["valid"]), "short segment rejected")

	var runk: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(50.0, 0.0), Vector2(50.0, 50.0), "dirt_track")
	assert_fn.call(not bool(runk["valid"]), "unknown road type rejected")

	var rseg0: Dictionary = RoadBend.compute_bend(Vector2(0.0, 0.0), Vector2(50.0, 0.0), Vector2(50.0, 50.0), "street", 0.0, 0)
	assert_fn.call(bool(rseg0["valid"]) and (rseg0["centerline"] as PackedVector2Array).size() >= 3, "zero arc segments clamped")

	var le0: Dictionary = (r1["lane_edges"] as Array)[0]
	var le1: Dictionary = (r1["lane_edges"] as Array)[1]
	var mid: int = floori((le0["left"] as PackedVector2Array).size() / 2.0)
	var width_mid: float = ((le0["left"] as PackedVector2Array)[mid] - (le0["right"] as PackedVector2Array)[mid]).length()
	assert_fn.call(absf(width_mid - 3.2) < 0.01, "exact lane width on arc")
	var gap_mid: float = ((le0["right"] as PackedVector2Array)[mid] - (le1["left"] as PackedVector2Array)[mid]).length()
	assert_fn.call(gap_mid < 0.001, "adjacent lanes share exact boundary")

	var rd1: Dictionary = RoadBend.compute_bend(Vector2(12.0, -45.0), Vector2(88.0, 10.0), Vector2(120.0, 99.0), "avenue", 24.0, 20)
	var rd2: Dictionary = RoadBend.compute_bend(Vector2(12.0, -45.0), Vector2(88.0, 10.0), Vector2(120.0, 99.0), "avenue", 24.0, 20)
	assert_fn.call((rd1["centerline"] as PackedVector2Array) == (rd2["centerline"] as PackedVector2Array), "deterministic centerline")
