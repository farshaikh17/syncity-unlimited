extends RefCounted
## Checks written by Gemini for sim/tree_rows.gd.


static func run(assert_fn: Callable) -> void:
	assert_fn.call(not bool(TreeRows.generate_tree_row(1, 1, "dirt_track", 3.0, 40.0, "homes", 1, "summer")["valid"]), "unknown road")
	assert_fn.call(not bool(TreeRows.generate_tree_row(1, 1, "local", 3.0, 40.0, "homes", 1, "monsoon")["valid"]), "unknown season")
	assert_fn.call(not bool(TreeRows.generate_tree_row(1, 1, "local", NAN, 40.0, "homes", 1, "summer")["valid"]), "NaN width")
	assert_fn.call(not bool(TreeRows.generate_tree_row(1, 1, "local", 3.0, INF, "homes", 1, "summer")["valid"]), "Inf length")

	var hw: Dictionary = TreeRows.generate_tree_row(2, 2, "highway", 4.0, 80.0, "homes", 2, "summer")
	var narrow: Dictionary = TreeRows.generate_tree_row(3, 3, "local", 1.8, 80.0, "homes", 2, "summer")
	var short_s: Dictionary = TreeRows.generate_tree_row(4, 4, "local", 3.0, 5.0, "homes", 2, "summer")
	var zero_s: Dictionary = TreeRows.generate_tree_row(5, 5, "local", 0.0, 0.0, "homes", 0, "summer")
	assert_fn.call(bool(hw["valid"]) and (hw["trees"] as Array).is_empty(), "highway 0 trees")
	assert_fn.call(bool(narrow["valid"]) and (narrow["trees"] as Array).is_empty(), "narrow 0 trees")
	assert_fn.call(bool(short_s["valid"]) and (short_s["trees"] as Array).is_empty(), "short 0 trees")
	assert_fn.call(bool(zero_s["valid"]) and (zero_s["trees"] as Array).is_empty(), "zero dims 0 trees")

	var doors: PackedFloat32Array = PackedFloat32Array([12.0, 24.0, 36.0, 48.0])
	var lamps: PackedFloat32Array = PackedFloat32Array([18.0, 38.0, 58.0])
	var crossings: PackedFloat32Array = PackedFloat32Array([30.0])
	var row: Dictionary = TreeRows.generate_tree_row(10, 10, "avenue", 3.5, 72.0, "shops", 2, "autumn", doors, lamps, crossings, 42)
	var trees: Array = row["trees"]
	assert_fn.call(trees.size() >= 3, "placed trees around gaps")

	var gaps_ok: bool = true
	for t: Dictionary in trees:
		var pm: float = float(t["pos_m"])
		for d: float in doors:
			if absf(pm - d) < TreeRows.DOOR_CLEARANCE_M:
				gaps_ok = false
		for lp: float in lamps:
			if absf(pm - lp) < TreeRows.LAMP_CLEARANCE_M:
				gaps_ok = false
		for cr: float in crossings:
			if absf(pm - cr) < TreeRows.CROSSING_CLEARANCE_M:
				gaps_ok = false
	assert_fn.call(gaps_ok, "all door/lamp/crossing clearances respected")

	var s1: Dictionary = TreeRows.generate_tree_row(20, 99, "boulevard", 3.8, 60.0, "offices", 2, "summer", PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), 7)
	var s2: Dictionary = TreeRows.generate_tree_row(21, 99, "boulevard", 3.8, 60.0, "offices", 2, "summer", PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), 7)
	assert_fn.call(String(s1["species"]) == String(s2["species"]) and String(s1["species"]) != "none", "street cohesion species")

	var sp_spr: Dictionary = TreeRows.generate_tree_row(30, 50, "boulevard", 3.8, 50.0, "park", 2, "spring", PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), 5)
	var sp_aut: Dictionary = TreeRows.generate_tree_row(30, 50, "boulevard", 3.8, 50.0, "park", 2, "autumn", PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), 5)
	var sp_win: Dictionary = TreeRows.generate_tree_row(30, 50, "boulevard", 3.8, 50.0, "park", 2, "winter", PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), 5)
	assert_fn.call(String(sp_spr["colour_hex"]) != String(sp_aut["colour_hex"]), "spring != autumn colour")
	assert_fn.call(float(sp_win["foliage_density_01"]) < 0.25, "deciduous winter bare")

	var wf: Dictionary = TreeRows.generate_tree_row(31, 1, "waterfront", 3.2, 50.0, "waterfront", 2, "winter", PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), 2)
	assert_fn.call(String(wf["species"]) == "coastal_pine" or String(wf["species"]) == "silver_birch", "waterfront species")

	var a: Dictionary = TreeRows.generate_tree_row(40, 40, "local", 3.0, 48.0, "homes", 1, "spring", PackedFloat32Array([15.0]), PackedFloat32Array([22.0]), PackedFloat32Array(), 123)
	var b: Dictionary = TreeRows.generate_tree_row(40, 40, "local", 3.0, 48.0, "homes", 1, "spring", PackedFloat32Array([15.0]), PackedFloat32Array([22.0]), PackedFloat32Array(), 123)
	assert_fn.call(a == b, "deterministic tree row")

	var neg: Dictionary = TreeRows.generate_tree_row(-5, -5, "local", -2.0, -40.0, "homes", -3, "winter", PackedFloat32Array([-5.0]), PackedFloat32Array(), PackedFloat32Array(), -99)
	assert_fn.call(bool(neg["valid"]) and (neg["trees"] as Array).is_empty(), "negative dims safe")

	var huge: Dictionary = TreeRows.generate_tree_row(1000000000, 1000000000, "boulevard", 999.0, 1e9, "park", 999, "summer", PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), 1000000000)
	assert_fn.call(bool(huge["valid"]) and (huge["trees"] as Array).size() <= TreeRows.MAX_TREES_PER_SEGMENT, "huge segment capped")
	assert_fn.call(String(row["season"]) == "autumn", "season preserved")
	assert_fn.call(not String(row["colour_hex"]).is_empty(), "colour hex present")
	assert_fn.call(float(sp_spr["foliage_density_01"]) > 0.5, "spring foliage present")
