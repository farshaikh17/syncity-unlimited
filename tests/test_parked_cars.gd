extends RefCounted
## Checks written by Gemini for sim/parked_cars.gd.


static func run(assert_fn: Callable) -> void:
	assert_fn.call(not bool(ParkedCars.compute_parked_cars(1, 12.0, 2, "runway", 1, 1, 10, 10, false, 1)["valid"]), "unknown frontage")
	assert_fn.call(not bool(ParkedCars.compute_parked_cars(1, NAN, 2, "homes", 1, 1, 10, 10, false, 1)["valid"]), "NaN hour")
	assert_fn.call(not bool(ParkedCars.compute_parked_cars(1, INF, 2, "homes", 1, 1, 10, 10, false, 1)["valid"]), "Inf hour")

	var zb: Dictionary = ParkedCars.compute_parked_cars(2, 22.0, 2, "homes", 1, 1, 0, 0, false, 1)
	assert_fn.call(bool(zb["valid"]) and int(zb["total_parked"]) == 0, "0 bays -> 0 cars")

	var h_night: Dictionary = ParkedCars.compute_parked_cars(10, 2.0, 2, "homes", 1, 1, 10, 10, false, 42)
	var h_day: Dictionary = ParkedCars.compute_parked_cars(10, 13.0, 2, "homes", 1, 1, 10, 10, false, 42)
	assert_fn.call(int(h_night["total_parked"]) > int(h_day["total_parked"]) * 2, "homes full at night")

	var s_day: Dictionary = ParkedCars.compute_parked_cars(11, 15.0, 5, "shops", 1, 1, 10, 20, false, 42)
	var s_night: Dictionary = ParkedCars.compute_parked_cars(11, 3.0, 5, "shops", 1, 1, 10, 20, false, 42)
	assert_fn.call(int(s_day["total_parked"]) > int(s_night["total_parked"]) * 6, "shops busy midday")

	var o_wd: Dictionary = ParkedCars.compute_parked_cars(12, 11.0, 2, "offices", 2, 1, 10, 30, false, 42)
	var o_we: Dictionary = ParkedCars.compute_parked_cars(12, 11.0, 6, "offices", 2, 1, 10, 30, false, 42)
	assert_fn.call(int(o_wd["total_parked"]) > int(o_we["total_parked"]) * 4, "offices busy weekday")

	var poor: Dictionary = ParkedCars.compute_parked_cars(20, 22.0, 2, "homes", 1, 0, 10, 10, false, 7)
	var rich: Dictionary = ParkedCars.compute_parked_cars(20, 22.0, 2, "homes", 1, 2, 10, 10, false, 7)
	assert_fn.call(int(rich["total_parked"]) > int(poor["total_parked"]), "rich owns more cars")
	assert_fn.call(int(rich["lot_parked"]) >= int(rich["curb_parked"]), "rich uses off-street first")

	var no_tr: Dictionary = ParkedCars.compute_parked_cars(30, 14.0, 2, "shops", 1, 1, 20, 20, false, 9)
	var w_tr: Dictionary = ParkedCars.compute_parked_cars(30, 14.0, 2, "shops", 1, 1, 20, 20, true, 9)
	assert_fn.call(int(w_tr["total_parked"]) < int(no_tr["total_parked"]), "transit reduces parking")

	var cap_ok: bool = true
	for k: String in ["homes", "shops", "offices", "industry", "park", "station", "mixed"]:
		var r: Dictionary = ParkedCars.compute_parked_cars(40, 17.0, 2, k, 2, 2, 8, 12, false, 11)
		if int(r["lot_parked"]) > 12 or int(r["curb_parked"]) > 8:
			cap_ok = false
	assert_fn.call(cap_ok, "respects all bay caps")

	var a: Dictionary = ParkedCars.compute_parked_cars(50, 18.5, 4, "mixed", 1, 1, 12, 18, false, 99)
	var b: Dictionary = ParkedCars.compute_parked_cars(50, 18.5, 4, "mixed", 1, 1, 12, 18, false, 99)
	assert_fn.call(a == b, "deterministic")

	var neg: Dictionary = ParkedCars.compute_parked_cars(-5, -4.0, -3, "homes", -2, -2, -10, -5, false, -99)
	assert_fn.call(bool(neg["valid"]) and int(neg["total_parked"]) == 0, "negative bays safe")

	var huge: Dictionary = ParkedCars.compute_parked_cars(1000000000, 1000000.0, 1000000000, "shops", 999, 999, 99999, 99999, false, 1000000000)
	assert_fn.call(bool(huge["valid"]) and int(huge["total_bays"]) == ParkedCars.MAX_BAYS_PER_SEGMENT * 2, "huge bays clamped")
	assert_fn.call((huge["parked_cars"] as Array).size() <= ParkedCars.MAX_CAR_RECORDS_PER_SEGMENT, "car records capped")
	assert_fn.call(float(a["occupancy_ratio"]) >= 0.0 and float(a["occupancy_ratio"]) <= 1.0, "occupancy ratio in 0..1")
	assert_fn.call(int(huge["overflow_cars"]) >= 0, "non-negative overflow")

	var st_wd: Dictionary = ParkedCars.compute_parked_cars(60, 11.0, 2, "station", 1, 1, 10, 40, true, 3)
	var pk_we: Dictionary = ParkedCars.compute_parked_cars(61, 13.0, 6, "park", 1, 1, 10, 20, false, 3)
	assert_fn.call(int(st_wd["total_parked"]) > 15, "station park-and-ride busy weekday")
	assert_fn.call(int(pk_we["total_parked"]) > 15, "park busy weekend afternoon")
	assert_fn.call(int(st_wd["lot_parked"]) >= int(st_wd["curb_parked"]), "station prefers parking lot")
	assert_fn.call(int(h_night["total_parked"]) == int(h_night["lot_parked"]) + int(h_night["curb_parked"]), "lot + curb == total")
