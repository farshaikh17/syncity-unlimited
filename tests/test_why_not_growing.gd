extends RefCounted
## Checks written by Gemini for sim/why_not_growing.gd.


static func run(assert_fn: Callable) -> void:
	var r1: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"lot_id": "ok_1"})
	assert_fn.call(bool(r1["growing"]) and str(r1["reason_code"]) == "growing_normally", "healthy lot")

	var r2: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"is_under_construction": true, "has_power": false})
	assert_fn.call(bool(r2["growing"]) and str(r2["reason_code"]) == "under_construction", "under construction")

	var r3: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"has_road": false, "has_power": false, "demand": -50.0})
	assert_fn.call(str(r3["reason_code"]) == "no_road" and float(r3["growth_readiness_pct"]) == 0.0, "no_road priority")

	var r4: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"has_road": true, "road_connected_to_grid": false, "has_power": false})
	assert_fn.call(str(r4["reason_code"]) == "utility_disconnected", "utility disconnected")

	var r5: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"has_road": true, "road_connected_to_grid": true, "has_power": false, "has_water": false})
	assert_fn.call(str(r5["reason_code"]) == "no_power" and str(r5["runner_up_code"]) == "no_water", "no_power over no_water")

	var r6: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"has_water": false})
	assert_fn.call(str(r6["reason_code"]) == "no_water", "no_water")

	var r7: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"is_abandoned": true, "crime": 80.0})
	assert_fn.call(str(r7["reason_code"]) == "abandoned_decay" and str(r7["runner_up_code"]) == "high_crime", "abandoned decay")

	var r8: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"demand": -15.0})
	assert_fn.call(str(r8["reason_code"]) == "low_demand" and float(r8["gap_to_target"]) == 20.0, "low demand gap")

	var r9: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"wealth": "rich", "tax_pct": 11.0, "land_value": 80.0, "park_appeal": 60.0})
	assert_fn.call(str(r9["reason_code"]) == "high_taxes", "rich high tax")

	var r10: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"zone": "residential", "jobs_access": 10.0})
	assert_fn.call(str(r10["reason_code"]) == "no_jobs", "res no_jobs")

	var r11: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"zone": "commercial", "customers_access": 15.0})
	assert_fn.call(str(r11["reason_code"]) == "few_customers", "com few_customers")

	var r12: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"zone": "industrial", "freight_access": 5.0})
	assert_fn.call(str(r12["reason_code"]) == "poor_freight", "ind poor_freight")

	var r13: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"zone": "office", "education": 20.0})
	assert_fn.call(str(r13["reason_code"]) == "low_education", "office low_education")

	var r14: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"zone": "industrial", "pollution": 95.0})
	assert_fn.call(bool(r14["growing"]), "industrial tolerates pollution")

	var r15: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"zone": "residential", "wealth": "poor", "density": "high", "land_value": 15.0, "park_appeal": 5.0, "education": 15.0, "fire_cover": 70.0, "transit_access": 60.0, "lot_tiles": 6})
	assert_fn.call(bool(r15["growing"]), "poor tower ignores rich amenities")

	var r16: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"density": "high", "traffic_ratio": 1.0, "fire_cover": 80.0, "transit_access": 60.0})
	assert_fn.call(str(r16["reason_code"]) == "heavy_traffic", "high density traffic")

	var r17: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"zone": "commercial", "density": "high", "fire_cover": 80.0, "transit_access": 10.0})
	assert_fn.call(str(r17["reason_code"]) == "low_transit_access", "high density transit")

	var r18: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"zone": "residential", "density": "high", "lot_tiles": 2, "fire_cover": 80.0, "transit_access": 60.0})
	assert_fn.call(str(r18["reason_code"]) == "lot_too_small", "lot too small")

	var r19: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"zone": "residential", "wealth": "rich", "land_value": 80.0, "park_appeal": 10.0})
	assert_fn.call(str(r19["reason_code"]) == "low_park_appeal", "rich park appeal")

	var r20: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"density": "low", "at_zoned_density_cap": true})
	assert_fn.call(str(r20["reason_code"]) == "zoned_density_cap", "zoned density cap")

	var r21: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"demand": -500.0, "tax_pct": -20.0, "lot_tiles": 0})
	assert_fn.call(str(r21["reason_code"]) == "low_demand" and float(r21["metric_value"]) == -100.0, "zero and negative clamping")

	var r22: Dictionary = WhyNotGrowing.diagnose_why_not_growing({"demand": 1e9, "tax_pct": 1e9, "crime": NAN, "pollution": INF})
	assert_fn.call(not bool(r22["growing"]) and float(r22["severity_score"]) <= 88.0, "huge and NaN/Inf clamping")
