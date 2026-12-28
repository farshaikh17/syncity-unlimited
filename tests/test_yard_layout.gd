extends RefCounted
## Checks written by Gemini for sim/yard_layout.gd.



static func run(assert_fn: Callable) -> void:
	var a: Dictionary = YardLayout.generate_yard_layout(1, 24.0, 24.0, 6.0, 5.0, 12.0, 10.0, "homes", 0, 2, 42)
	var b: Dictionary = YardLayout.generate_yard_layout(1, 24.0, 24.0, 6.0, 5.0, 12.0, 10.0, "homes", 0, 2, 42)
	assert_fn.call(a == b, "deterministic layout")
	assert_fn.call(bool(a["valid"]), "rich villa valid")
	assert_fn.call(int(a["parking_bays"]) == (a["parking_slots"] as Array).size(), "parking_bays == parking_slots.size()")
	assert_fn.call(float(a["yard_area_sqm"]) > 0.0, "yard_area_sqm positive")
	assert_fn.call(float(a["paved_ratio"]) >= 0.0 and float(a["paved_ratio"]) <= 1.0, "paved_ratio in [0,1]")
	assert_fn.call(float(a["green_ratio"]) >= 0.0 and float(a["green_ratio"]) <= 1.0, "green_ratio in [0,1]")

	var kinds: Array[String] = ["homes", "shops", "offices", "industry", "service"]
	for k_i: int in range(kinds.size()):
		var res: Dictionary = YardLayout.generate_yard_layout(10 + k_i, 24.0, 28.0, 6.0, 5.0, 11.0, 12.0, kinds[k_i], k_i % 3, (k_i + 1) % 3, 77 + k_i, "none")
		assert_fn.call(bool(res["valid"]), "valid " + kinds[k_i])
		var zs: Array = res["zones"]
		for i: int in range(zs.size()):
			var zi: Dictionary = zs[i]
			assert_fn.call(not YardLayout._rects_overlap(float(zi["x"]), float(zi["y"]), float(zi["w"]), float(zi["d"]), 6.0, 5.0, 11.0, 12.0), "zone clear of building")
			for j: int in range(i + 1, zs.size()):
				var zj: Dictionary = zs[j]
				assert_fn.call(not YardLayout._rects_overlap(float(zi["x"]), float(zi["y"]), float(zi["w"]), float(zi["d"]), float(zj["x"]), float(zj["y"]), float(zj["w"]), float(zj["d"])), "no zone overlap")

	var corner_shop: Dictionary = YardLayout.generate_yard_layout(200, 24.0, 24.0, 6.0, 4.0, 12.0, 12.0, "shops", 1, 2, 11, "left")
	var has_corner: bool = false
	for z: Dictionary in corner_shop["zones"]:
		if str(z["kind"]) == "corner_apron":
			has_corner = true
	assert_fn.call(has_corner, "corner shop has corner_apron")
	assert_fn.call(str(corner_shop["corner_road_side"]) == "left", "corner side stored")

	assert_fn.call(not bool(YardLayout.generate_yard_layout(0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, "homes", 0, 0, 0)["valid"]), "zero plot invalid")
	assert_fn.call(not bool(YardLayout.generate_yard_layout(-1, -10.0, -10.0, -2.0, -2.0, -5.0, -5.0, "homes", -1, -1, -1)["valid"]), "negative plot invalid")
	assert_fn.call(not bool(YardLayout.generate_yard_layout(1, 16.0, 16.0, 2.0, 2.0, 8.0, 8.0, "unknown_kind", 1, 1, 1)["valid"]), "unknown kind invalid")

	var huge: Dictionary = YardLayout.generate_yard_layout(999999, 5000.0, 5000.0, 20.0, 20.0, 40.0, 40.0, "offices", 99, 99, 2147483647, "bad_corner")
	assert_fn.call(bool(huge["valid"]), "huge plot valid")
	assert_fn.call((huge["parking_slots"] as Array).size() <= YardLayout.MAX_PARKING_SLOTS_PER_PLOT, "huge plot parking slots clamped")
	assert_fn.call(str(huge["corner_road_side"]) == "none", "invalid corner side defaults to none")
