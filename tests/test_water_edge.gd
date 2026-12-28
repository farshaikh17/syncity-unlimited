extends RefCounted
## Checks written by Gemini for sim/water_edge.gd.


static func run(assert_fn: Callable) -> void:
	assert_fn.call(not bool(WaterEdge.generate_water_edge(1, 32.0, "lava", "park", 5.0, 2.0, 1, 1)["valid"]), "unknown water type")
	assert_fn.call(not bool(WaterEdge.generate_water_edge(1, 32.0, "sea", "castle", 5.0, 2.0, 1, 1)["valid"]), "unknown adjacent kind")
	assert_fn.call(not bool(WaterEdge.generate_water_edge(1, NAN, "sea", "park", 5.0, 2.0, 1, 1)["valid"]), "NaN length")
	assert_fn.call(not bool(WaterEdge.generate_water_edge(1, 32.0, "sea", "park", INF, 2.0, 1, 1)["valid"]), "Inf slope")

	var z: Dictionary = WaterEdge.generate_water_edge(2, 0.0, "sea", "park", 5.0, 1.5, 0, 1)
	var n: Dictionary = WaterEdge.generate_water_edge(3, -10.0, "sea", "park", 5.0, 1.5, 0, 1)
	assert_fn.call(bool(z["valid"]) and String(z["edge_type"]) == "none", "zero length -> none")
	assert_fn.call(bool(n["valid"]) and String(n["edge_type"]) == "none", "negative length -> none")

	var beach: Dictionary = WaterEdge.generate_water_edge(10, 64.0, "sea", "park", 5.0, 1.8, 0, 2, false, false, 42)
	var prom: Dictionary = WaterEdge.generate_water_edge(11, 64.0, "river", "shops", 12.0, 3.0, 1, 2, true, false, 42)
	var quay: Dictionary = WaterEdge.generate_water_edge(12, 64.0, "river", "offices", 18.0, 3.2, 2, 1, true, false, 42)
	var hwall: Dictionary = WaterEdge.generate_water_edge(13, 64.0, "sea", "port", 25.0, 8.0, 2, 1, true, false, 42)
	var reeds: Dictionary = WaterEdge.generate_water_edge(14, 64.0, "river", "none", 6.0, 1.2, 0, 0, false, true, 42)

	assert_fn.call(String(beach["edge_type"]) == "beach", "classifies beach")
	assert_fn.call(String(prom["edge_type"]) == "promenade", "classifies promenade")
	assert_fn.call(bool(prom["has_railing"]), "promenade has railing")
	assert_fn.call(String(quay["edge_type"]) == "quay", "classifies quay")
	assert_fn.call(String(hwall["edge_type"]) == "harbour_wall", "classifies harbour wall")
	assert_fn.call(String(reeds["edge_type"]) == "reeds", "classifies reeds")
	assert_fn.call(not bool(reeds["has_railing"]), "reeds has no railing")

	var a: Dictionary = WaterEdge.generate_water_edge(50, 48.0, "lake", "park", 7.0, 2.0, 1, 2, true, false, 99)
	var b: Dictionary = WaterEdge.generate_water_edge(50, 48.0, "lake", "park", 7.0, 2.0, 1, 2, true, false, 99)
	assert_fn.call(a == b, "deterministic")

	var neg_s: Dictionary = WaterEdge.generate_water_edge(-5, 32.0, "river", "none", -10.0, -5.0, -3, -3, false, true, -99)
	assert_fn.call(bool(neg_s["valid"]) and String(neg_s["edge_type"]) == "reeds", "negative slope/depth safe")

	var huge: Dictionary = WaterEdge.generate_water_edge(1000000000, 1e9, "sea", "port", 999.0, 999.0, 999, 999, true, false, 1000000000)
	assert_fn.call(bool(huge["valid"]) and (huge["props"] as Array).size() <= WaterEdge.MAX_PROPS_PER_SEGMENT, "huge props capped")
	assert_fn.call(float(beach["edge_width_m"]) > float(reeds["edge_width_m"]), "beach wider than reeds")
	assert_fn.call(not (prom["props"] as Array).is_empty(), "promenade populated")
	assert_fn.call(not (quay["props"] as Array).is_empty(), "quay populated")
	assert_fn.call(not (hwall["props"] as Array).is_empty(), "harbour wall populated")
