extends RefCounted
## Checks written by Gemini for sim/crane_and_scaffold.gd.


static func run(assert_fn: Callable) -> void:
	assert_fn.call(not bool(CraneAndScaffold.compute_site_schedule(1, 0.0, 0.0, 2, "homes", 1, 1)["valid"]), "zero new height")
	assert_fn.call(not bool(CraneAndScaffold.compute_site_schedule(2, 0.0, -10.0, 2, "homes", 1, 1)["valid"]), "negative new height")
	assert_fn.call(not bool(CraneAndScaffold.compute_site_schedule(3, 0.0, NAN, 2, "homes", 1, 1)["valid"]), "NaN height")
	assert_fn.call(not bool(CraneAndScaffold.compute_site_schedule(4, 0.0, 20.0, 0, "homes", 1, 1)["valid"]), "zero footprint")
	assert_fn.call(not bool(CraneAndScaffold.compute_site_schedule(5, 0.0, 20.0, -4, "homes", 1, 1)["valid"]), "negative footprint")
	assert_fn.call(not bool(CraneAndScaffold.compute_site_schedule(6, 0.0, 20.0, 2, "castle", 1, 1)["valid"]), "unknown kind")

	var green: Dictionary = CraneAndScaffold.compute_site_schedule(10, 0.0, 12.0, 2, "homes", 1, 42)
	var redev: Dictionary = CraneAndScaffold.compute_site_schedule(10, 12.0, 60.0, 4, "offices", 2, 42)
	assert_fn.call(bool(green["valid"]) and not bool(green["is_redevelopment"]), "greenfield flag")
	assert_fn.call(bool(redev["valid"]) and bool(redev["is_redevelopment"]), "redevelopment flag")
	assert_fn.call(int(redev["total_days"]) > int(green["total_days"]), "redev longer than low greenfield")

	var house: Dictionary = CraneAndScaffold.compute_site_schedule(11, 0.0, 8.0, 1, "homes", 0, 5)
	var mid: Dictionary = CraneAndScaffold.compute_site_schedule(12, 0.0, 28.0, 4, "homes", 1, 5)
	var mega: Dictionary = CraneAndScaffold.compute_site_schedule(13, 20.0, 140.0, 12, "offices", 2, 5)
	assert_fn.call(String(house["crane_type"]) == "none", "8m house no crane")
	assert_fn.call(String(mid["crane_type"]) == "tower", "28m mid tower crane")
	assert_fn.call(String(mega["crane_type"]) == "dual_tower", "140m dual tower crane")
	assert_fn.call(float(mega["crane_height_m"]) > 140.0, "crane above roof")

	var s0: Dictionary = CraneAndScaffold.evaluate_site_at_day(redev, 0.0)
	var s_end: Dictionary = CraneAndScaffold.evaluate_site_at_day(redev, float(redev["total_days"]) + 5.0)
	assert_fn.call(String(s0["phase"]) == "hoarding", "day 0 hoarding")
	assert_fn.call(bool(s_end["is_complete"]) and String(s_end["crane_type"]) == "none", "complete clears crane")
	assert_fn.call(String(CraneAndScaffold.evaluate_site_at_day(redev, -10.0)["phase"]) == "hoarding", "negative day safe")

	var lim_zero: Dictionary = CraneAndScaffold.compute_max_active_sites(0, 0.0, 0, 1.0)
	var lim_200k: Dictionary = CraneAndScaffold.compute_max_active_sites(200000, 0.8, 20000, 1.0)
	var lim_huge: Dictionary = CraneAndScaffold.compute_max_active_sites(1000000000, 5.0, 1000000000, 5.0)
	assert_fn.call(int(lim_zero["max_active_sites"]) == 0, "zero plots -> 0 sites")
	assert_fn.call(int(lim_200k["max_active_sites"]) >= 50 and int(lim_200k["max_active_sites"]) <= 120, "200k city active sites")
	assert_fn.call(int(lim_huge["max_active_sites"]) <= CraneAndScaffold.MAX_CITY_SITES_HARD_CAP, "huge city bounded")

	assert_fn.call(CraneAndScaffold.can_start_new_site(10, 2, true, lim_200k), "can start under cap")
	assert_fn.call(not CraneAndScaffold.can_start_new_site(int(lim_200k["max_active_sites"]), 0, false, lim_200k), "blocked at site cap")
	assert_fn.call(not CraneAndScaffold.can_start_new_site(0, int(lim_200k["max_tower_cranes"]), true, lim_200k), "blocked at crane cap")

	var a: Dictionary = CraneAndScaffold.compute_site_schedule(77, 15.0, 85.0, 6, "offices", 2, 1234)
	var b: Dictionary = CraneAndScaffold.compute_site_schedule(77, 15.0, 85.0, 6, "offices", 2, 1234)
	assert_fn.call(a == b, "deterministic schedule")
	var huge_s: Dictionary = CraneAndScaffold.compute_site_schedule(1000000000, 1e9, 1e9, 9999, "offices", 999, 1000000000)
	assert_fn.call(bool(huge_s["valid"]) and float(huge_s["new_height_m"]) == CraneAndScaffold.MAX_HEIGHT_M, "huge heights clamped")
