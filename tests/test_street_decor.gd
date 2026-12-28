extends RefCounted
## Checks written by Gemini for sim/street_decor.gd.


static func run(assert_fn: Callable) -> void:
	var empty_f: PackedFloat32Array = PackedFloat32Array()
	var empty_c: Array = []
	assert_fn.call((StreetDecor.place_footpath_decor(1, "street", 0.0, 3.0, "homes", 1, 1, empty_f, empty_c, 42)["items"] as Array).is_empty(), "zero length")
	assert_fn.call((StreetDecor.place_footpath_decor(2, "street", -10.0, 3.0, "homes", 1, 1, empty_f, empty_c, 42)["items"] as Array).is_empty(), "negative length")
	assert_fn.call((StreetDecor.place_footpath_decor(3, "highway", 100.0, 4.0, "shops", 2, 2, empty_f, empty_c, 42)["items"] as Array).is_empty(), "highway empty")
	assert_fn.call(not bool(StreetDecor.place_footpath_decor(4, "dirt_track", 40.0, 3.0, "homes", 1, 1, empty_f, empty_c, 42)["valid"]), "unknown road invalid")
	assert_fn.call(not bool(StreetDecor.place_footpath_decor(5, "street", NAN, 3.0, "homes", 1, 1, empty_f, empty_c, 42)["valid"]), "NaN length invalid")
	assert_fn.call(not bool(StreetDecor.place_footpath_decor(6, "street", 40.0, INF, "homes", 1, 1, empty_f, empty_c, 42)["valid"]), "Inf width invalid")

	var trees: PackedFloat32Array = PackedFloat32Array([15.0, 35.0, 55.0])
	var res_t: Dictionary = StreetDecor.place_footpath_decor(10, "avenue", 80.0, 4.0, "park", 1, 2, empty_f, empty_c, 42, trees, "spring")
	var items_t: Array = res_t["items"]
	assert_fn.call(items_t.size() >= 4, "placed items around trees")
	var tree_ok: bool = true
	for it: Dictionary in items_t:
		var p: float = float(it["pos_m"])
		var hl: float = float(it["length_m"]) * 0.5
		for tp: float in trees:
			if not (p + hl <= tp - StreetDecor.TREE_CLEARANCE_M + 0.001 or p - hl >= tp + StreetDecor.TREE_CLEARANCE_M - 0.001):
				tree_ok = false
	assert_fn.call(tree_ok, "all items clear of tree row")
	assert_fn.call(int((res_t["counts"] as Dictionary).get("lamp", 0)) >= 2, "counts report lamps")
	assert_fn.call(float(res_t["walkable_remaining_min_m"]) >= StreetDecor.MIN_WALKABLE_CLEARANCE_M, "walkable >= 1.2m")
	assert_fn.call(float(res_t["lamp_spacing_used_m"]) > 0.0, "lamp spacing reported")
	assert_fn.call(String(res_t["season"]) == "spring", "season metadata preserved")

	var narrow: Dictionary = StreetDecor.place_footpath_decor(12, "street", 60.0, 1.6, "park", 1, 2, empty_f, empty_c, 42)
	assert_fn.call(int((narrow["counts"] as Dictionary).get("lamp", 0)) > 0, "narrow footpath keeps lamps")
	assert_fn.call(int((narrow["counts"] as Dictionary).get("bench", 0)) == 0, "narrow footpath blocks benches")

	var doors: PackedFloat32Array = PackedFloat32Array([12.0, 32.0, 52.0])
	var cross: Array = [[22.0, 26.0]]
	var dc: Dictionary = StreetDecor.place_footpath_decor(13, "avenue", 80.0, 3.8, "shops", 2, 2, doors, cross, 99)
	var dc_ok: bool = true
	for it2: Dictionary in (dc["items"] as Array):
		var p2: float = float(it2["pos_m"])
		var hl2: float = float(it2["length_m"]) * 0.5
		for d: float in doors:
			if not (p2 + hl2 <= d - StreetDecor.DOOR_CLEARANCE_M + 0.001 or p2 - hl2 >= d + StreetDecor.DOOR_CLEARANCE_M - 0.001):
				dc_ok = false
	assert_fn.call(dc_ok, "door clearance preserved")

	var a: Dictionary = StreetDecor.place_footpath_decor(99, "boulevard", 96.0, 4.2, "shops", 2, 2, PackedFloat32Array([12.0]), [[30.0, 34.0]], 777, PackedFloat32Array([48.0]), "autumn")
	var b: Dictionary = StreetDecor.place_footpath_decor(99, "boulevard", 96.0, 4.2, "shops", 2, 2, PackedFloat32Array([12.0]), [[30.0, 34.0]], 777, PackedFloat32Array([48.0]), "autumn")
	assert_fn.call(a == b, "deterministic output")

	var neg: Dictionary = StreetDecor.place_footpath_decor(-5, "street", 40.0, 3.0, "homes", -2, -3, PackedFloat32Array([-5.0]), [[-10.0, -2.0]], -99)
	assert_fn.call(not (neg["items"] as Array).is_empty(), "negative metadata safe")

	var huge: Dictionary = StreetDecor.place_footpath_decor(1000000000, "boulevard", 1e9, 1e6, "park", 999, 999, PackedFloat32Array([1e8]), [[2e8, 3e8]], 1000000000)
	var h_count: int = (huge["items"] as Array).size()
	assert_fn.call(h_count > 0 and h_count <= StreetDecor.MAX_ITEMS_PER_SEGMENT, "huge segment capped")
	assert_fn.call(bool(a["valid"]), "valid flag true")
	assert_fn.call(float(a["walkable_remaining_min_m"]) >= 1.2, "walkable preserved on boulevard")
