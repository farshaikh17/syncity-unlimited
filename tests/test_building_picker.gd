extends RefCounted
## Checks written by Gemini for sim/building_picker.gd.


static func _sample_cat() -> Array[Dictionary]:
	var cat: Array[Dictionary] = []
	var cols: Array[String] = ["red_brick", "brown_brick", "warm_cream", "sandstone", "slate_grey", "cool_glass"]
	for v: int in range(6):
		cat.append({"id": "home_m_m_%d" % v, "kind": "homes", "density": 1, "wealth": 1, "width_tiles": 2, "depth_tiles": 2, "height_m": 18.0 + float(v) * 2.5, "colour": cols[v]})
	cat.append({"id": "poor_tower_0", "kind": "homes", "density": 2, "wealth": 0, "width_tiles": 3, "depth_tiles": 3, "height_m": 54.0, "colour": "slate_grey"})
	cat.append({"id": "rich_villa_0", "kind": "homes", "density": 0, "wealth": 2, "width_tiles": 3, "depth_tiles": 3, "height_m": 10.0, "colour": "warm_cream"})
	cat.append({"id": "office_h_r_0", "kind": "offices", "density": 2, "wealth": 2, "width_tiles": 3, "depth_tiles": 3, "height_m": 90.0, "colour": "cool_glass"})
	return cat

static func run(assert_fn: Callable) -> void:
	var empty_cat: Array[Dictionary] = []
	var empty_nb: Array[Dictionary] = []
	var cat: Array[Dictionary] = _sample_cat()

	assert_fn.call(not bool(BuildingPicker.pick_building_for_plot(1, 1, "homes", 1, 1, 2, 2, 30.0, empty_cat, empty_nb, 1)["found"]), "empty catalog")
	assert_fn.call(not bool(BuildingPicker.pick_building_for_plot(2, 1, "homes", 1, 1, 0, 2, 30.0, cat, empty_nb, 1)["found"]), "zero width")
	assert_fn.call(not bool(BuildingPicker.pick_building_for_plot(3, 1, "homes", 1, 1, -2, 2, 30.0, cat, empty_nb, 1)["found"]), "negative width")
	assert_fn.call(not bool(BuildingPicker.pick_building_for_plot(4, 1, "homes", 1, 1, 2, 0, 30.0, cat, empty_nb, 1)["found"]), "zero depth")
	assert_fn.call(not bool(BuildingPicker.pick_building_for_plot(5, 1, "homes", 1, 1, 2, 2, 0.0, cat, empty_nb, 1)["found"]), "zero height")
	assert_fn.call(not bool(BuildingPicker.pick_building_for_plot(6, 1, "homes", 1, 1, 2, 2, -10.0, cat, empty_nb, 1)["found"]), "negative height")
	assert_fn.call(not bool(BuildingPicker.pick_building_for_plot(7, 1, "homes", 1, 1, 2, 2, NAN, cat, empty_nb, 1)["found"]), "NaN height")
	assert_fn.call(not bool(BuildingPicker.pick_building_for_plot(8, 1, "homes", 1, 1, 2, 2, INF, cat, empty_nb, 1)["found"]), "Inf height")
	assert_fn.call(not bool(BuildingPicker.pick_building_for_plot(9, 1, "spaceport", 1, 1, 2, 2, 30.0, cat, empty_nb, 1)["found"]), "unknown kind")
	assert_fn.call(not bool(BuildingPicker.pick_building_for_plot(10, 1, "homes", 1, 1, 1, 1, 30.0, cat, empty_nb, 1)["found"]), "plot too small for 2x2")
	assert_fn.call(not bool(BuildingPicker.pick_building_for_plot(11, 1, "homes", 1, 1, 2, 2, 10.0, cat, empty_nb, 1)["found"]), "height cap too low")

	var placed: Array[Dictionary] = []
	var no_rep_ok: bool = true
	for p: int in range(16):
		var nb: Array[Dictionary] = []
		var back_n: int = mini(4, placed.size())
		for b_i: int in range(1, back_n + 1):
			var pr: Dictionary = placed[placed.size() - b_i]
			nb.append({"id": pr["id"], "dist_plots": b_i, "height_m": pr["height_m"], "colour": pr["colour"]})
		var res: Dictionary = BuildingPicker.pick_building_for_plot(100 + p, 10, "homes", 1, 1, 3, 2, 40.0, cat, nb, 42)
		if not bool(res["found"]) or bool(res["used_fallback_repeat"]):
			no_rep_ok = false
		var bid: String = String(res["building_id"])
		for check_i: int in range(maxi(0, placed.size() - 4), placed.size()):
			if String(placed[check_i]["id"]) == bid:
				no_rep_ok = false
		placed.append(res["building"])
	assert_fn.call(no_rep_ok, "never repeats within 4 plots across 16-plot street")

	var single: Array[Dictionary] = [cat[0]]
	var nb_same: Array[Dictionary] = [{"id": cat[0]["id"], "dist_plots": 1, "height_m": cat[0]["height_m"], "colour": cat[0]["colour"]}]
	var fb: Dictionary = BuildingPicker.pick_building_for_plot(200, 20, "homes", 1, 1, 3, 3, 50.0, single, nb_same, 1)
	assert_fn.call(bool(fb["found"]) and bool(fb["used_fallback_repeat"]), "fallback when no choice")

	var pt: Dictionary = BuildingPicker.pick_building_for_plot(301, 30, "homes", 2, 0, 3, 3, 120.0, cat, empty_nb, 7)
	var rv: Dictionary = BuildingPicker.pick_building_for_plot(302, 31, "homes", 0, 2, 3, 3, 120.0, cat, empty_nb, 7)
	assert_fn.call(bool(pt["found"]) and String(pt["building_id"]) == "poor_tower_0", "poor tower picked")
	assert_fn.call(bool(rv["found"]) and String(rv["building_id"]) == "rich_villa_0", "rich villa picked")

	var a: Dictionary = BuildingPicker.pick_building_for_plot(400, 40, "homes", 1, 1, 3, 2, 50.0, cat, empty_nb, 999)
	var b: Dictionary = BuildingPicker.pick_building_for_plot(400, 40, "homes", 1, 1, 3, 2, 50.0, cat, empty_nb, 999)
	assert_fn.call(a == b, "deterministic pick")

	var neg_nb: Array[Dictionary] = [{"id": "x", "dist_plots": -1, "height_m": -5.0, "colour": ""}]
	assert_fn.call(bool(BuildingPicker.pick_building_for_plot(-50, -10, "homes", 1, 1, 3, 3, 50.0, cat, neg_nb, -999)["found"]), "negative metadata safe")
	assert_fn.call(bool(BuildingPicker.pick_building_for_plot(1000000000, 1000000000, "offices", 999, 999, 9999, 9999, 1000000000.0, cat, empty_nb, 1000000000)["found"]), "huge inputs safe")
	assert_fn.call(not String(a["street_family"]).is_empty(), "street family assigned")
	assert_fn.call(float(a["score"]) > 0.0, "positive cohesion score")
