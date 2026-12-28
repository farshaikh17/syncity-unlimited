extends RefCounted
## Checks written by Gemini for sim/skyline_shape.gd.


static func run(assert_fn: Callable) -> void:
	var empty_nodes: Array[Dictionary] = []
	var inv: Dictionary = SkylineShape.compute_skyline_limit(0, 0, "airport", 2, 2, 0.0, 0.0, 20.0, 200000, empty_nodes, 1)
	assert_fn.call(float(inv["max_height_m"]) == 0.0, "invalid kind returns 0 height")
	assert_fn.call(String(inv["skyline_zone"]) == "invalid", "invalid kind zone label")

	var cbd: Dictionary = SkylineShape.compute_skyline_limit(0, 0, "offices", 2, 1, 2.0, 50.0, 50.0, 200000, empty_nodes, 42)
	var out: Dictionary = SkylineShape.compute_skyline_limit(100, 100, "offices", 2, 1, 100.0, 50.0, 50.0, 200000, empty_nodes, 42)
	assert_fn.call(float(cbd["max_height_m"]) > float(out["max_height_m"]) * 2.0, "CBD taller than outskirts")
	assert_fn.call(String(cbd["skyline_zone"]) == "cbd_peak", "CBD zone")
	assert_fn.call(String(out["skyline_zone"]) == "outer", "outer zone")

	var near_st: Dictionary = SkylineShape.compute_skyline_limit(80, 0, "offices", 2, 1, 80.0, 1.0, 50.0, 200000, empty_nodes, 42)
	var far_st: Dictionary = SkylineShape.compute_skyline_limit(80, 0, "offices", 2, 1, 80.0, 40.0, 50.0, 200000, empty_nodes, 42)
	assert_fn.call(float(near_st["max_height_m"]) > float(far_st["max_height_m"]) * 1.4, "station peak")
	assert_fn.call(bool(near_st["is_high_point"]), "station is high point")

	var nodes: Array[Dictionary] = [{"x": 90.0, "y": 40.0, "radius_tiles": 22.0, "strength": 0.9}]
	var at_node: Dictionary = SkylineShape.compute_skyline_limit(90, 40, "offices", 2, 1, 98.0, 50.0, 50.0, 200000, nodes, 42)
	var no_node: Dictionary = SkylineShape.compute_skyline_limit(90, 40, "offices", 2, 1, 98.0, 50.0, 50.0, 200000, empty_nodes, 42)
	assert_fn.call(float(at_node["max_height_m"]) > float(no_node["max_height_m"]) * 2.0, "secondary node high point")

	var shore: Dictionary = SkylineShape.compute_skyline_limit(10, 0, "offices", 2, 1, 10.0, 50.0, 0.5, 200000, empty_nodes, 7)
	var ridge: Dictionary = SkylineShape.compute_skyline_limit(10, 0, "offices", 2, 1, 10.0, 50.0, 9.0, 200000, empty_nodes, 7)
	var inland: Dictionary = SkylineShape.compute_skyline_limit(10, 0, "offices", 2, 1, 10.0, 50.0, 40.0, 200000, empty_nodes, 7)
	assert_fn.call(float(shore["max_height_m"]) < float(inland["max_height_m"]), "waterfront step-back")
	assert_fn.call(float(ridge["max_height_m"]) > float(inland["max_height_m"]), "harbour ridge boost")
	assert_fn.call(String(shore["skyline_zone"]) == "waterfront_step", "waterfront_step label")
	assert_fn.call(String(ridge["skyline_zone"]) == "water_ridge", "water_ridge label")

	var small_t: Dictionary = SkylineShape.compute_skyline_limit(0, 0, "offices", 2, 1, 0.0, 0.0, 50.0, 3000, empty_nodes, 5)
	var big_c: Dictionary = SkylineShape.compute_skyline_limit(0, 0, "offices", 2, 1, 0.0, 0.0, 50.0, 200000, empty_nodes, 5)
	assert_fn.call(float(big_c["max_height_m"]) > float(small_t["max_height_m"]) * 2.0, "population scales skyline")

	var poor_tower: Dictionary = SkylineShape.compute_skyline_limit(5, 5, "homes", 2, 0, 5.0, 2.0, 30.0, 200000, empty_nodes, 12)
	var rich_villa: Dictionary = SkylineShape.compute_skyline_limit(5, 5, "homes", 0, 2, 5.0, 2.0, 30.0, 200000, empty_nodes, 12)
	assert_fn.call(float(poor_tower["max_height_m"]) > 80.0, "poor tower tall")
	assert_fn.call(float(rich_villa["max_height_m"]) < 15.0, "rich villa low")

	var ind: Dictionary = SkylineShape.compute_skyline_limit(0, 0, "industry", 2, 1, 0.0, 0.0, 30.0, 200000, empty_nodes, 9)
	assert_fn.call(float(ind["max_height_m"]) < 50.0, "industry horizontal")

	var r1: Dictionary = SkylineShape.compute_skyline_limit(12, 34, "homes", 2, 1, 15.0, 6.0, 8.0, 150000, nodes, 777)
	var r2: Dictionary = SkylineShape.compute_skyline_limit(12, 34, "homes", 2, 1, 15.0, 6.0, 8.0, 150000, nodes, 777)
	assert_fn.call(r1 == r2, "deterministic")

	var z: Dictionary = SkylineShape.compute_skyline_limit(0, 0, "homes", 0, 0, 0.0, 0.0, 0.0, 0, empty_nodes, 0)
	assert_fn.call(float(z["max_height_m"]) >= SkylineShape.MIN_HEIGHT_M, "zero inputs safe")

	var bad_nodes: Array[Dictionary] = [{"x": -1.0, "y": -1.0, "radius_tiles": -5.0, "strength": -2.0}]
	var neg: Dictionary = SkylineShape.compute_skyline_limit(-50, -50, "offices", -5, -5, -10.0, -1.0, -1.0, -50000, bad_nodes, -99)
	assert_fn.call(float(neg["max_height_m"]) >= SkylineShape.MIN_HEIGHT_M, "negative inputs safe")

	var ni: Dictionary = SkylineShape.compute_skyline_limit(1, 2, "shops", 2, 1, NAN, INF, -INF, 200000, empty_nodes, 1)
	assert_fn.call(is_finite(float(ni["max_height_m"])), "NaN/Inf safe")

	var huge: Dictionary = SkylineShape.compute_skyline_limit(1000000000, 1000000000, "offices", 999, 999, 1e12, 1e12, 1e12, 1000000000, empty_nodes, 1000000000)
	assert_fn.call(float(huge["max_height_m"]) <= SkylineShape.ABSOLUTE_MAX_HEIGHT_M, "huge inputs bounded")
	assert_fn.call(float(cbd["target_height_m"]) <= float(cbd["max_height_m"]), "target <= max")
	assert_fn.call(int(cbd["max_floors"]) >= 1, "positive floors")
