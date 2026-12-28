extends RefCounted
## Checks written by Gemini for sim/park_layout.gd.



static func run(assert_fn: Callable) -> void:
	var rect: Array[Vector2] = [Vector2(0, 0), Vector2(40, 0), Vector2(40, 32), Vector2(0, 32)]
	var e01: Array[int] = [0, 1]
	var a: Dictionary = ParkLayout.generate_park_layout(10, rect, e01, 2, 123)
	var b: Dictionary = ParkLayout.generate_park_layout(10, rect, e01, 2, 123)
	assert_fn.call(a == b, "layout must be deterministic")
	assert_fn.call(bool(a["valid"]), "rect park valid")
	assert_fn.call(a["hub_feature"] != null, "large wealthy park has hub feature")
	assert_fn.call((a["lamps"] as Array).size() > 0, "large park places lamps")
	assert_fn.call((a["benches"] as Array).size() > 0, "large park places benches")
	assert_fn.call((a["trees"] as Array).size() > 0, "large park places trees")
	assert_fn.call((a["entrances"] as Array).size() >= 2, "two street edges produce >= 2 entrances")
	assert_fn.call((a["paths"] as Array).size() >= 2, "paths generated")

	var u_poly: Array[Vector2] = [
		Vector2(0, 0), Vector2(44, 0), Vector2(44, 32), Vector2(30, 32),
		Vector2(30, 14), Vector2(14, 14), Vector2(14, 32), Vector2(0, 32),
	]
	var eu: Array[int] = [0, 3]
	var u_lay: Dictionary = ParkLayout.generate_park_layout(55, u_poly, eu, 1, 999)
	assert_fn.call(bool(u_lay["valid"]), "U-shape park valid")
	for path: Array in u_lay["paths"]:
		for i: int in range(path.size() - 1):
			var p1: Vector2 = path[i]
			var p2: Vector2 = path[i + 1]
			assert_fn.call(ParkLayout._segment_inside_poly(p1.x, p1.y, p2.x, p2.y, u_poly, 6), "U-shape path stays inside")

	if a["pond"] != null:
		for pt: Vector2 in a["pond"]["points"]:
			assert_fn.call(ParkLayout._point_in_poly(pt.x, pt.y, rect), "pond shoreline inside poly")

	var cw_rect: Array[Vector2] = [Vector2(0, 32), Vector2(40, 32), Vector2(40, 0), Vector2(0, 0)]
	var e0: Array[int] = [0]
	var lay_cw: Dictionary = ParkLayout.generate_park_layout(10, cw_rect, e0, 1, 55)
	assert_fn.call(bool(lay_cw["valid"]) and absf(float(lay_cw["area_sqm"]) - 1280.0) < 0.01, "CW polygon normalized")

	var empty_p: Array[Vector2] = []
	var empty_e: Array[int] = []
	assert_fn.call(not bool(ParkLayout.generate_park_layout(0, empty_p, empty_e, 0, 0)["valid"]), "empty polygon invalid")

	var tiny_p: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]
	assert_fn.call(not bool(ParkLayout.generate_park_layout(0, tiny_p, e0, 0, 0)["valid"]), "tiny polygon invalid")

	var neg_p: Array[Vector2] = [Vector2(-40, -40), Vector2(-10, -40), Vector2(-10, -10), Vector2(-40, -10)]
	var bad_e: Array[int] = [-1, 0, 99]
	var lay_neg: Dictionary = ParkLayout.generate_park_layout(-5, neg_p, bad_e, -2, -42)
	assert_fn.call(bool(lay_neg["valid"]), "negative coordinates handled safely")

	var huge_p: Array[Vector2] = [Vector2(0, 0), Vector2(50000, 0), Vector2(50000, 50000), Vector2(0, 50000)]
	var lay_huge: Dictionary = ParkLayout.generate_park_layout(999999, huge_p, e01, 99, 2147483647)
	assert_fn.call(bool(lay_huge["valid"]) and (lay_huge["trees"] as Array).size() <= ParkLayout.MAX_TREES_PER_PARK, "huge polygon clamped")
	assert_fn.call(float(lay_huge["area_sqm"]) > 0.0, "huge polygon positive area")
	assert_fn.call((lay_huge["benches"] as Array).size() <= ParkLayout.MAX_BENCHES_PER_PARK, "benches capped")
	assert_fn.call((lay_huge["lamps"] as Array).size() <= ParkLayout.MAX_LAMPS_PER_PARK, "lamps capped")
	assert_fn.call((lay_huge["flower_beds"] as Array).size() <= ParkLayout.MAX_FLOWER_BEDS_PER_PARK, "flower beds capped")
