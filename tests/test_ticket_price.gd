extends RefCounted
## Checks written by Gemini for sim/ticket_price.gd.



static func run(assert_fn: Callable) -> void:
	var mix: Dictionary = {"poor": 0.35, "middle": 0.45, "rich": 0.20}
	var cfg: Dictionary = {
		"bus": {"base_daily_riders": 12000, "daily_capacity": 18000, "monthly_operating_cost": 420000},
		"tram": {"base_daily_riders": 9000, "daily_capacity": 14000, "monthly_operating_cost": 480000},
		"train": {"base_daily_riders": 15000, "daily_capacity": 22000, "monthly_operating_cost": 950000},
		"metro": {"base_daily_riders": 28000, "daily_capacity": 40000, "monthly_operating_cost": 2100000},
	}
	var r_free: Dictionary = TicketPrice.evaluate_mode_fare_improved("bus", 0.0, 12000, 30000, 400000, mix)
	var r_ref: Dictionary = TicketPrice.evaluate_mode_fare_improved("bus", 2.0, 12000, 30000, 400000, mix)
	assert_fn.call(int(r_free["daily_riders"]) > int(r_ref["daily_riders"]), "free > ref")
	assert_fn.call(int(r_free["monthly_fare_income"]) == 0, "free income 0")
	assert_fn.call(int(r_free["daily_cars_removed"]) > int(r_ref["daily_cars_removed"]), "free removes more cars")

	var r_cr: Dictionary = TicketPrice.evaluate_mode_fare_improved("bus", 0.0, 12000, 10000, 400000, mix)
	assert_fn.call(int(r_cr["daily_riders"]) == int(round(10000.0 * TicketPrice.MAX_CRUSH_LOAD_RATIO)), "crush cap")
	assert_fn.call(int(r_cr["monthly_operating_cost"]) > 400000, "wear surcharge")
	assert_fn.call(int(r_cr["unmet_daily_riders"]) > 0, "unmet tracked")

	var r_hi: Dictionary = TicketPrice.evaluate_mode_fare_improved("bus", 100.0, 12000, 30000, 400000, mix)
	assert_fn.call(int(r_hi["daily_riders"]) == 0, "extreme 0 riders")
	assert_fn.call(int(r_hi["monthly_fare_income"]) == 0, "extreme 0 income")
	assert_fn.call(int(r_hi["daily_cars_removed"]) == 0, "extreme 0 cars")

	var r_mid: Dictionary = TicketPrice.evaluate_mode_fare_improved("metro", 5.0, 28000, 40000, 2100000, mix)
	var r_exp: Dictionary = TicketPrice.evaluate_mode_fare_improved("metro", 14.0, 28000, 40000, 2100000, mix)
	assert_fn.call(float(r_exp["poor_access_pct"]) < float(r_mid["poor_access_pct"]), "high fare cuts poor access")
	assert_fn.call(float(r_mid["farebox_recovery_pct"]) > 0.0, "farebox recovery > 0")

	var opt_bus: Dictionary = TicketPrice.find_optimal_fare("bus", 12000, 18000, 420000, mix)
	var opt_metro: Dictionary = TicketPrice.find_optimal_fare("metro", 28000, 40000, 2100000, mix)
	assert_fn.call(float(opt_bus["optimal_revenue_price"]) >= 0.5, "bus opt fare")
	assert_fn.call(int(opt_metro["max_monthly_fare_income"]) > int(r_exp["monthly_fare_income"]), "opt beats overpriced")

	var skewed: Dictionary = {"bus": 2.0, "tram": 3.0, "train": 4.0, "metro": 18.0}
	var c_on: Dictionary = TicketPrice.evaluate_city_fares_improved(skewed, cfg, mix, true)
	var c_off: Dictionary = TicketPrice.evaluate_city_fares_improved(skewed, cfg, mix, false)
	assert_fn.call(int(c_on["cross_mode_shifted_riders"]) > 0, "cross mode shift > 0")
	assert_fn.call(int((c_on["modes"]["bus"] as Dictionary)["daily_riders"]) > int((c_off["modes"]["bus"] as Dictionary)["daily_riders"]), "bus absorbs riders")
	assert_fn.call(int(c_on["total_daily_riders"]) > int(c_off["total_daily_riders"]), "total riders higher")

	var r_z: Dictionary = TicketPrice.evaluate_mode_fare_improved("bus", 2.0, 0.0, 0.0, 0.0, {})
	assert_fn.call(int(r_z["daily_riders"]) == 0, "zero safe")
	var r_nan: Dictionary = TicketPrice.evaluate_mode_fare_improved("bad", NAN, INF, 10000.0, -500.0, {"poor": NAN})
	assert_fn.call(str(r_nan["mode"]) == "bus", "unknown mode -> bus")
	var r_huge: Dictionary = TicketPrice.evaluate_mode_fare_improved("metro", 1000000000000.0, 100000000.0, 100000000.0, 1000000.0, mix)
	assert_fn.call(int(r_huge["daily_riders"]) == 0, "huge price -> 0 riders")

	var d1: Dictionary = TicketPrice.evaluate_city_fares_improved({"bus": 2.0, "tram": 3.0, "train": 4.0, "metro": 5.0}, cfg, mix)
	var d2: Dictionary = TicketPrice.evaluate_city_fares_improved({"bus": 2.0, "tram": 3.0, "train": 4.0, "metro": 5.0}, cfg, mix)
	assert_fn.call(int(d1["total_monthly_fare_income"]) == int(d2["total_monthly_fare_income"]), "deterministic")
