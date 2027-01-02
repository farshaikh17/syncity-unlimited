extends RefCounted


static func run(assert_fn: Callable) -> void:
	MegaProjects.instant_build = true
	var h: HospitalGrowth = HospitalGrowth.new(10.0, 20.0, true, 120.0)
	assert_fn.call(h.level() == 1 and h.is_operational(), "starts operational at level 1")
	assert_fn.call(h.capacity() == 1000, "level 1 capacity is 1,000")
	assert_fn.call(h.land_tiles() == 4, "level 1 takes 4 land tiles")
	assert_fn.call(h.monthly_upkeep() == 420, "level 1 upkeep is 420")
	assert_fn.call(absf(h.coverage_radius() - 18.0) < 0.0001, "level 1 radius is 18.0")

	var hb: HospitalGrowth = HospitalGrowth.new(0.0, 0.0, false, 120.0)
	assert_fn.call(not hb.is_operational() and hb.capacity() == 0 and hb.monthly_upkeep() == 0, "unbuilt hospital has 0 capacity and 0 upkeep")
	assert_fn.call(not bool(hb.start_upgrade(99999, 10)["ok"]), "cannot upgrade while initial build is in progress")
	assert_fn.call(not bool(hb.cancel_upgrade()["ok"]), "cannot cancel initial construction via cancel_upgrade")
	hb.step_month()
	hb.step_month()
	var hb_done: Dictionary = hb.step_month()
	assert_fn.call(bool(hb_done["upgrade_completed"]) and hb.is_operational() and hb.capacity() == 1000, "initial build finishes after 3 months")

	assert_fn.call(not bool(h.start_upgrade(0, 10)["ok"]), "rejects upgrade with 0 money")
	assert_fn.call(not bool(h.start_upgrade(-5000, 10)["ok"]), "rejects upgrade with negative money")
	assert_fn.call(not bool(h.start_upgrade(50000, 0)["ok"]), "rejects upgrade with 0 extra land")
	assert_fn.call(not bool(h.start_upgrade(50000, -2)["ok"]), "rejects upgrade with negative land")

	var res_c: Dictionary = h.start_upgrade(20000, 5)
	assert_fn.call(bool(res_c["ok"]) and h.is_upgrading(), "upgrade starts before cancel test")
	var canc: Dictionary = h.cancel_upgrade()
	assert_fn.call(bool(canc["ok"]) and int(canc["money_refunded"]) == 9000 and int(canc["land_released"]) == 2 and not h.is_upgrading(), "cancel_upgrade refunds 50% money and releases land")
	assert_fn.call(h.total_invested() == 21000, "total_invested reflects net sunk cost after cancel")
	assert_fn.call(not bool(h.cancel_upgrade()["ok"]), "second cancel_upgrade returns ok=false")

	var hf: HospitalGrowth = HospitalGrowth.new(10.0, 20.0, true, 180.0)
	var res2: Dictionary = hf.start_upgrade(20000, 5)
	assert_fn.call(bool(res2["ok"]) and int(res2["money_spent"]) == 18000 and int(res2["land_used"]) == 2 and int(res2["build_months"]) == 4, "level 2 upgrade starts cleanly")
	assert_fn.call(not bool(hf.start_upgrade(99999, 99)["ok"]), "rejects concurrent upgrade while building")
	var st1: Dictionary = hf.step_month()
	assert_fn.call(int(st1["level"]) == 1 and bool(st1["upgrading"]), "stays level 1 while building")
	hf.step_month()
	hf.step_month()
	var st_done: Dictionary = hf.step_month()
	assert_fn.call(bool(st_done["upgrade_completed"]) and hf.level() == 2 and hf.capacity() == 2500, "promotes to level 2 on month 4")

	for target: int in [3, 4, 5]:
		var r: Dictionary = hf.start_upgrade(1000000, 50)
		assert_fn.call(bool(r["ok"]), "upgrade to level %d starts" % target)
		while hf.is_upgrading():
			hf.step_month()
	assert_fn.call(hf.level() == 5 and hf.capacity() == 10000, "reaches max level 5 with 10,000 patients")
	assert_fn.call(absf(hf.coverage_radius() - 180.0) < 0.0001, "level 5 expands to whole city radius (180.0)")
	assert_fn.call(not bool(hf.start_upgrade(1000000, 50)["ok"]), "rejects upgrade past max level 5")
	assert_fn.call(hf.total_invested() == 157000, "total invested across all 5 steps is 157,000")

	var s0: Dictionary = hf.serve_patients(0)
	var s_neg: Dictionary = hf.serve_patients(-500)
	var s_over: Dictionary = hf.serve_patients(15000)
	var s_huge: Dictionary = hf.serve_patients(1000000000000)
	assert_fn.call(int(s0["served"]) == 0 and int(s0["unserved"]) == 0 and int(s_neg["served"]) == 0, "serve_patients handles 0 and negative demand")
	assert_fn.call(int(s_over["served"]) == 10000 and int(s_over["unserved"]) == 5000 and absf(float(s_over["load_ratio"]) - 1.5) < 0.0001, "serve_patients reports overflow accurately")
	assert_fn.call(int(s_huge["served"]) == 10000 and int(s_huge["demand"]) == HospitalGrowth.MAX_PATIENTS_INPUT, "serve_patients clamps huge demand safely")

	assert_fn.call(absf(hf.effectiveness_at_distance(0.0) - 1.0) < 0.0001, "effectiveness at distance 0 is 1.0")
	assert_fn.call(absf(hf.effectiveness_at_distance(-15.0) - 1.0) < 0.0001, "negative distance clamps to 1.0")
	assert_fn.call(absf(hf.effectiveness_at_distance(180.0) - 0.25) < 0.0001, "effectiveness at city outer edge is 0.25")
	assert_fn.call(hf.effectiveness_at_distance(60.0) > hf.effectiveness_at_distance(140.0), "effectiveness fades monotonically with distance")
	assert_fn.call(hf.effectiveness_at_distance(181.0) == 0.0 and hf.effectiveness_at_distance(1000000000.0) == 0.0, "beyond radius and huge distance return 0.0")
	assert_fn.call(absf(hf.effectiveness_at_point(10.0, 20.0) - 1.0) < 0.0001, "effectiveness at hospital point is 1.0")

	var h2: HospitalGrowth = HospitalGrowth.new(5.0, 5.0, true, 150.0)
	h2.start_upgrade(50000, 10)
	h2.step_month()
	var restored: HospitalGrowth = HospitalGrowth.from_dict(h2.to_dict())
	assert_fn.call(restored.level() == h2.level() and restored.is_upgrading() and restored.months_remaining() == h2.months_remaining(), "to_dict/from_dict preserves in-progress upgrade")
	assert_fn.call(restored.total_invested() == h2.total_invested(), "to_dict/from_dict preserves total_invested")

	var corrupt: HospitalGrowth = HospitalGrowth.from_dict({"level": 5, "operational": true, "upgrading": true, "target_level": 5, "months_remaining": 4})
	assert_fn.call(not corrupt.is_upgrading() and corrupt.months_remaining() == 0, "from_dict sanitizes max-level phantom upgrade")

	var compact: Array[Dictionary] = [
		{"patients": 4000, "dist_from_center": 8.0,  "local_clinic_dist": 4.0},
		{"patients": 3500, "dist_from_center": 15.0, "local_clinic_dist": 4.0},
		{"patients": 2500, "dist_from_center": 22.0, "local_clinic_dist": 5.0},
	]
	var c1: Dictionary = HospitalGrowth.compare_city_strategy(compact, 120)
	assert_fn.call(int(c1["hospital_total_cost"]) < int(c1["clinics_total_cost"]) and float(c1["hospital_avg_eff"]) >= 0.85, "compact city favors upgraded hospital")

	var sprawl: Array[Dictionary] = [
		{"patients": 2500, "dist_from_center": 55.0, "local_clinic_dist": 4.0},
		{"patients": 2500, "dist_from_center": 70.0, "local_clinic_dist": 4.0},
		{"patients": 2500, "dist_from_center": 85.0, "local_clinic_dist": 4.0},
		{"patients": 2500, "dist_from_center": 95.0, "local_clinic_dist": 4.0},
	]
	var c2: Dictionary = HospitalGrowth.compare_city_strategy(sprawl, 120)
	assert_fn.call(float(c2["clinics_avg_eff"]) - float(c2["hospital_avg_eff"]) >= 0.25, "sprawling city favors local small clinics on health quality")

	var starter: Array[Dictionary] = [
		{"patients": 1500, "dist_from_center": 10.0, "local_clinic_dist": 4.0},
		{"patients": 1000, "dist_from_center": 24.0, "local_clinic_dist": 4.0},
	]
	var c3: Dictionary = HospitalGrowth.compare_city_strategy(starter, 12)
	assert_fn.call(int(c3["clinics_upfront"]) <= int(c3["hospital_upfront"]) and int(c3["clinics_build_months"]) < int(c3["hospital_build_months"]), "starter town favors clinics for speed and early cash")


	_test_inactive_and_remote_hospitals(assert_fn)


static func _test_inactive_and_remote_hospitals(check: Callable) -> void:
	var world := SimWorld.new(42, 96, 96)
	var site: Dictionary = {"id": 1, "def_id": "hospital", "origin": Vector2i(2, 2), "capacity": 999}
	world.services.service_buildings[1] = site
	var growth: HospitalGrowth = world.hospital_growth.register_hospital(1, Vector2i(2, 2), world)
	check.call(bool(growth.start_upgrade(100_000, 100)["ok"]), "Hospital fixture has an upgrade pending")
	var remaining: int = growth.months_remaining()
	for inactive: String in ["unfinished", "broken"]:
		site[inactive] = true
		world.hospital_growth.step_month(world)
		check.call(world.hospital_growth.last_total_served == 0 and growth.months_remaining() == remaining and int(site["capacity"]) == 999, "Inactive hospital neither treats patients, advances upgrades nor changes service stats: " + inactive)
		site.erase(inactive)
	world.buildings[1] = {"id": 1, "zone_cat": Zones.Category.RESIDENTIAL, "origin": Vector2i(80, 80), "residents": 1000, "abandoned": false}
	world.demand_model.pop_total = 1000
	world.civics.avg_air = 0.0
	world.civics.dirty_water = 0.0
	check.call(world.hospital_growth._compute_patient_demand(growth, 1, world) == 0, "Remote hospital does not inherit whole-city population as local patients")
	world.buildings[1]["origin"] = Vector2i(3, 3)
	check.call(world.hospital_growth._compute_patient_demand(growth, 1, world) == 50, "Nearby residents contribute their real patient demand")
	world.hospital_growth.step_month(world)
	check.call(growth.months_remaining() == remaining - 1 and world.hospital_growth.last_total_served > 0, "Operational hospital resumes upgrade and care")
