extends RefCounted
## Checks written by Gemini for sim/night_windows.gd.


static func run(assert_fn: Callable) -> void:
	assert_fn.call(not bool(NightWindows.compute_lit_fraction(1, 20.0, 2, "monument", 1, true, 1)["valid"]), "unknown kind")
	assert_fn.call(not bool(NightWindows.compute_lit_fraction(1, NAN, 2, "homes", 1, true, 1)["valid"]), "NaN hour")
	assert_fn.call(not bool(NightWindows.compute_lit_fraction(1, INF, 2, "homes", 1, true, 1)["valid"]), "Inf hour")

	var unocc: Dictionary = NightWindows.compute_lit_fraction(10, 20.0, 2, "homes", 1, false, 1)
	assert_fn.call(bool(unocc["valid"]) and float(unocc["lit_fraction"]) == 0.0, "unoccupied dark")

	var off_17: float = float(NightWindows.compute_lit_fraction(100, 17.0, 2, "offices", 1, true, 42)["lit_fraction"])
	var off_21: float = float(NightWindows.compute_lit_fraction(100, 21.0, 2, "offices", 1, true, 42)["lit_fraction"])
	var home_14: float = float(NightWindows.compute_lit_fraction(101, 14.0, 2, "homes", 1, true, 42)["lit_fraction"])
	var home_20: float = float(NightWindows.compute_lit_fraction(101, 20.0, 2, "homes", 1, true, 42)["lit_fraction"])
	assert_fn.call(off_17 > off_21 * 3.0, "offices empty in evening")
	assert_fn.call(home_20 > home_14 * 5.0, "homes light up in evening")

	var home_3am: float = float(NightWindows.compute_lit_fraction(101, 3.0, 2, "homes", 1, true, 42)["lit_fraction"])
	var off_3am: float = float(NightWindows.compute_lit_fraction(100, 3.0, 2, "offices", 1, true, 42)["lit_fraction"])
	assert_fn.call(home_3am >= 0.02 and home_3am <= 0.12, "few home lights all night")
	assert_fn.call(off_3am >= 0.02 and off_3am <= 0.10, "few office lights all night")

	var off_wd: float = float(NightWindows.compute_lit_fraction(200, 14.0, 2, "offices", 1, true, 7)["lit_fraction"])
	var off_we: float = float(NightWindows.compute_lit_fraction(200, 14.0, 5, "offices", 1, true, 7)["lit_fraction"])
	var home_wd23: float = float(NightWindows.compute_lit_fraction(201, 23.0, 2, "homes", 1, true, 7)["lit_fraction"])
	var home_we23: float = float(NightWindows.compute_lit_fraction(201, 23.0, 5, "homes", 1, true, 7)["lit_fraction"])
	assert_fn.call(off_wd > off_we * 2.5, "offices dark on weekend")
	assert_fn.call(home_we23 > home_wd23, "homes lit later on weekend")

	var max_jump: float = 0.0
	var prev_v: float = float(NightWindows.compute_lit_fraction(55, 23.9167, 2, "homes", 1, true, 99)["lit_fraction"])
	for step: int in range(288):
		var cur_v: float = float(NightWindows.compute_lit_fraction(55, float(step) / 12.0, 2, "homes", 1, true, 99)["lit_fraction"])
		var d: float = absf(cur_v - prev_v)
		if d > max_jump:
			max_jump = d
		prev_v = cur_v
	assert_fn.call(max_jump <= 0.045, "smooth no-flicker 24h curve")

	var mono_ok: bool = true
	var pb: float = 0.0
	for s_i: int in range(101):
		var bv: float = NightWindows.compute_window_brightness(55, 7, float(s_i) / 100.0, 99)
		if bv < pb - 0.0001:
			mono_ok = false
		pb = bv
	assert_fn.call(mono_ok, "monotonic per-window fade")

	var a: Dictionary = NightWindows.compute_lit_fraction(77, 19.35, 4, "shops", 2, true, 123)
	var b: Dictionary = NightWindows.compute_lit_fraction(77, 19.35, 4, "shops", 2, true, 123)
	assert_fn.call(a == b, "deterministic")

	var z: Dictionary = NightWindows.compute_lit_fraction(0, 0.0, 0, "homes", 0, true, 0)
	var neg: Dictionary = NightWindows.compute_lit_fraction(-50, -3.5, -2, "homes", -5, true, -999)
	var huge: Dictionary = NightWindows.compute_lit_fraction(1000000000, 1000020.0, 1000000000, "offices", 999, true, 1000000000)
	assert_fn.call(bool(z["valid"]), "zero inputs valid")
	assert_fn.call(bool(neg["valid"]), "negative inputs wrap safely")
	assert_fn.call(bool(huge["valid"]), "huge inputs wrap safely")
	assert_fn.call(NightWindows.compute_window_brightness(-1, -1, -0.5, -1) == 0.0, "negative window frac -> 0")
	assert_fn.call(NightWindows.compute_window_brightness(1000000000, 1000000000, 5.0, 1000000000) == 1.0, "huge window frac -> 1")
	assert_fn.call(float(a["warmth_01"]) > 0.0 and float(a["warmth_01"]) <= 1.0, "valid warmth")
	assert_fn.call(float(a["overnight_floor"]) >= NightWindows.MIN_OCCUPIED_FLOOR, "overnight floor positive")
