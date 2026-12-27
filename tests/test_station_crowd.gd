extends RefCounted


static func run(assert_fn: Callable) -> void:
	var r0: Dictionary = StationCrowd.evaluate(0, 6.0, 120)
	assert_fn.call(float(r0["wait_minutes"]) == 0.0, "zero waiting gives 0 wait time")
	assert_fn.call(float(r0["platform_fullness"]) == 0.0, "zero waiting gives 0 fullness")
	assert_fn.call(int(r0["boarded_count"]) == 0 and int(r0["give_up_count"]) == 0, "zero waiting gives 0 boarded and 0 give-ups")
	assert_fn.call(str(r0["status"]) == "clear", "zero waiting status is clear")
	assert_fn.call(int(r0["hourly_capacity"]) == 720 and float(r0["load_factor"]) == 0.0, "zero waiting reports hourly capacity and 0 load")

	var r_calm: Dictionary = StationCrowd.evaluate(60, 6.0, 120)
	assert_fn.call(absf(float(r_calm["wait_minutes"]) - 5.0) < 0.01, "60 waiting / 6 tph / 120 seats gives 5.0 min wait")
	assert_fn.call(absf(float(r_calm["platform_fullness"]) - 0.24) < 0.001, "60 / 250 capacity gives 0.24 fullness")
	assert_fn.call(int(r_calm["boarded_count"]) == 60 and int(r_calm["give_up_count"]) == 0, "calm station boards everyone")
	assert_fn.call(str(r_calm["status"]) == "smooth", "calm station status is smooth")
	assert_fn.call(absf(float(r_calm["load_factor"]) - (60.0 / 720.0)) < 0.001, "calm load factor matches waiting / hourly capacity")

	var r_busy: Dictionary = StationCrowd.evaluate(360, 6.0, 120)
	assert_fn.call(absf(float(r_busy["wait_minutes"]) - 15.0) < 0.01, "3x seat load triples wait to 15.0 min")
	assert_fn.call(float(r_busy["platform_fullness"]) == 1.0, "360 / 250 clamps fullness to 1.0")
	assert_fn.call(int(r_busy["boarded_count"]) + int(r_busy["give_up_count"]) == 360, "rider conservation holds under backlog")
	assert_fn.call(str(r_busy["status"]) == "crowded", "backlog status is crowded")

	var r_sev: Dictionary = StationCrowd.evaluate(500, 4.0, 100)
	assert_fn.call(str(r_sev["status"]) == "overcrowded", "severe backlog status is overcrowded")
	assert_fn.call(int(r_sev["boarded_count"]) + int(r_sev["give_up_count"]) == 500, "rider conservation holds when overcrowded")

	var r_slow: Dictionary = StationCrowd.evaluate(40, 2.0, 120)
	assert_fn.call(str(r_slow["status"]) == "busy" and str(r_slow["advice"]).contains("infrequently"), "low frequency triggers busy and frequency advice")

	var r_tight: Dictionary = StationCrowd.evaluate(200, 8.0, 220, 250)
	assert_fn.call(str(r_tight["status"]) == "crowded" and str(r_tight["advice"]).contains("getting tight"), "tight platform triggers crowded and tight advice")

	var r_no_t: Dictionary = StationCrowd.evaluate(80, 0.0, 100)
	assert_fn.call(str(r_no_t["status"]) == "no_service" and int(r_no_t["give_up_count"]) == 80 and int(r_no_t["boarded_count"]) == 0, "0 trains gives no_service and 100% give-up")

	var r_no_s: Dictionary = StationCrowd.evaluate(50, 6.0, 0)
	assert_fn.call(str(r_no_s["status"]) == "no_service" and int(r_no_s["give_up_count"]) == 50, "0 seats gives no_service and 100% give-up")

	var r_tiny: Dictionary = StationCrowd.evaluate(20, 0.00001, 100)
	assert_fn.call(is_finite(float(r_tiny["wait_minutes"])) and float(r_tiny["wait_minutes"]) == StationCrowd.MAX_WAIT_MINUTES, "tiny non-zero tph stays finite and caps wait")
	assert_fn.call(int(r_tiny["boarded_count"]) + int(r_tiny["give_up_count"]) == 20, "rider conservation holds for tiny tph")

	var r_neg: Dictionary = StationCrowd.evaluate(-100, -5.0, -50, -10)
	assert_fn.call(int(r_neg["people_waiting"]) == 0 and str(r_neg["status"]) == "clear", "negative inputs clamp safely to clear")

	var r_huge_p: Dictionary = StationCrowd.evaluate(1000000000, 6.0, 120)
	assert_fn.call(int(r_huge_p["people_waiting"]) == StationCrowd.MAX_PEOPLE_WAITING, "huge waiting clamps to MAX_PEOPLE_WAITING")
	assert_fn.call(float(r_huge_p["wait_minutes"]) == StationCrowd.MAX_WAIT_MINUTES and float(r_huge_p["platform_fullness"]) == 1.0, "huge crowd caps wait and fullness")
	assert_fn.call(int(r_huge_p["boarded_count"]) + int(r_huge_p["give_up_count"]) == int(r_huge_p["people_waiting"]), "huge crowd preserves rider conservation")

	var r_huge_t: Dictionary = StationCrowd.evaluate(100, 1000000.0, 1000000)
	assert_fn.call(str(r_huge_t["status"]) == "smooth" and int(r_huge_t["give_up_count"]) == 0, "huge capacity clamps cleanly with 0 give-ups")

	var need_calm: float = StationCrowd.estimate_needed_trains_per_hour(240, 120, 12.0)
	assert_fn.call(absf(need_calm - 5.0) < 0.01, "estimate_needed_trains_per_hour returns 5.0 tph for 240 waiting / 120 seats / 12m target")
	assert_fn.call(StationCrowd.estimate_needed_trains_per_hour(0, 120, 12.0) == 0.0, "0 waiting needs 0.0 tph")

	var m1: Dictionary = StationCrowd.evaluate(150, 6.0, 100)
	var m2: Dictionary = StationCrowd.evaluate(300, 6.0, 100)
	assert_fn.call(float(m2["wait_minutes"]) >= float(m1["wait_minutes"]) and int(m2["give_up_count"]) >= int(m1["give_up_count"]), "more people never lowers wait or give-ups")
	assert_fn.call(StationCrowd.evaluate(220, 5.0, 90) == StationCrowd.evaluate(220, 5.0, 90), "deterministic repeated evaluation")
