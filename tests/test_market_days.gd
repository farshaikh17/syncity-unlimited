extends RefCounted
## Checks written by Gemini for sim/market_days.gd.



static func run(assert_fn: Callable) -> void:
	var p1: Dictionary = MarketDays.plan_site(101, 100.0, 200.0, 24.0, 16.0, 1, 1, 5, 10.5, MarketDays.WEATHER_CLEAR, MarketDays.SEASON_SUMMER, 42)
	var p2: Dictionary = MarketDays.plan_site(101, 100.0, 200.0, 24.0, 16.0, 1, 1, 5, 10.5, MarketDays.WEATHER_CLEAR, MarketDays.SEASON_SUMMER, 42)
	assert_fn.call(p1 == p2, "plan_site must be deterministic")

	var site_days: Array[int] = MarketDays.pick_market_days(101, 1, 42)
	assert_fn.call(site_days.size() == 2, "medium density has 2 market days")
	var open_day: int = site_days[0]
	var m_type: String = MarketDays.pick_market_type(101, 1, 1, 42)
	var peak_h: float = 20.0 if m_type == MarketDays.MARKET_NIGHT else 11.0
	var p_open: Dictionary = MarketDays.plan_site(101, 0.0, 0.0, 24.0, 16.0, 1, 1, open_day, peak_h, MarketDays.WEATHER_CLEAR, MarketDays.SEASON_SPRING, 42)
	assert_fn.call(str(p_open["phase"]) == MarketDays.PHASE_OPEN, "open at peak hour")
	assert_fn.call(bool(p_open["is_active"]), "active at peak hour")
	assert_fn.call(int(p_open["stall_count"]) > 0, "open market places stalls")
	assert_fn.call((p_open["stalls"] as Array).size() == int(p_open["stall_count"]), "stalls array matches stall_count")

	var setup_h: float = (MarketDays.NIGHT_MARKET_OPEN_H if m_type == MarketDays.MARKET_NIGHT else MarketDays.DAY_MARKET_OPEN_H) - 0.5
	var p_setup: Dictionary = MarketDays.plan_site(101, 0.0, 0.0, 24.0, 16.0, 1, 1, open_day, setup_h, MarketDays.WEATHER_CLEAR, MarketDays.SEASON_SPRING, 42)
	assert_fn.call(str(p_setup["phase"]) == MarketDays.PHASE_SETUP, "setup phase half hour before open")
	assert_fn.call(float(p_setup["activity_factor"]) > 0.0 and float(p_setup["activity_factor"]) < float(p_open["activity_factor"]), "setup activity < peak")

	var teardown_h: float = (MarketDays.NIGHT_MARKET_CLOSE_H if m_type == MarketDays.MARKET_NIGHT else MarketDays.DAY_MARKET_CLOSE_H) + 0.5
	var p_down: Dictionary = MarketDays.plan_site(101, 0.0, 0.0, 24.0, 16.0, 1, 1, open_day, teardown_h, MarketDays.WEATHER_CLEAR, MarketDays.SEASON_SPRING, 42)
	assert_fn.call(str(p_down["phase"]) == MarketDays.PHASE_TEARDOWN, "teardown phase half hour after close")
	assert_fn.call(float(p_down["activity_factor"]) > 0.0 and float(p_down["activity_factor"]) < float(p_open["activity_factor"]), "teardown activity < peak")

	var p_storm: Dictionary = MarketDays.plan_site(101, 0.0, 0.0, 24.0, 16.0, 1, 1, open_day, peak_h, MarketDays.WEATHER_STORM, MarketDays.SEASON_SPRING, 42)
	assert_fn.call(str(p_storm["phase"]) == MarketDays.PHASE_CANCELLED_WEATHER, "storm cancels market")
	assert_fn.call(not bool(p_storm["is_active"]) and int(p_storm["stall_count"]) == 0, "cancelled market has 0 stalls")

	var p_rain: Dictionary = MarketDays.plan_site(101, 0.0, 0.0, 24.0, 16.0, 1, 1, open_day, peak_h, MarketDays.WEATHER_LIGHT_RAIN, MarketDays.SEASON_SPRING, 42)
	assert_fn.call(float(p_rain["activity_factor"]) < float(p_open["activity_factor"]), "light rain lowers activity")
	assert_fn.call(int(p_rain["stall_count"]) <= int(p_open["stall_count"]), "light rain does not add stalls")

	var p_summer: Dictionary = MarketDays.plan_site(101, 0.0, 0.0, 24.0, 16.0, 1, 1, open_day, peak_h, MarketDays.WEATHER_CLEAR, MarketDays.SEASON_SUMMER, 42)
	var p_winter: Dictionary = MarketDays.plan_site(101, 0.0, 0.0, 24.0, 16.0, 1, 1, open_day, peak_h, MarketDays.WEATHER_CLEAR, MarketDays.SEASON_WINTER, 42)
	assert_fn.call(float(p_summer["activity_factor"]) > float(p_winter["activity_factor"]), "summer > winter activity")

	var m_a: Dictionary = {"is_active": true, "x_m": 0.0, "y_m": 0.0, "shop_bonus_peak": 0.14}
	var m_b: Dictionary = {"is_active": true, "x_m": 0.0, "y_m": 0.0, "shop_bonus_peak": 0.14}
	var m_c: Dictionary = {"is_active": true, "x_m": 0.0, "y_m": 0.0, "shop_bonus_peak": 0.14}
	var b1: float = MarketDays.evaluate_shop_bonus_from_markets(0.0, 0.0, [m_a])
	var b2: float = MarketDays.evaluate_shop_bonus_from_markets(0.0, 0.0, [m_a, m_b])
	var b3: float = MarketDays.evaluate_shop_bonus_from_markets(0.0, 0.0, [m_a, m_b, m_c])
	assert_fn.call(absf(b1 - 0.14) < 0.0001, "single market at dist 0 equals peak")
	assert_fn.call(b2 > b1 and b2 < 0.28, "diminishing returns on 2 markets")
	assert_fn.call(b3 <= MarketDays.MAX_STACKED_SHOP_BONUS + 0.00001, "stacked bonus capped")
	assert_fn.call(MarketDays.evaluate_shop_bonus_from_markets(80.0, 0.0, [m_a]) == 0.0, "zero at radius edge")
	assert_fn.call(MarketDays.evaluate_shop_bonus_from_markets(95.0, 0.0, [m_a]) == 0.0, "zero outside radius")

	var weather_30: Array[String] = []
	for i: int in range(MarketDays.DAYS_PER_MONTH):
		weather_30.append(MarketDays.WEATHER_STORM if (i % 10 == 0) else MarketDays.WEATHER_CLEAR)
	var summary: Dictionary = MarketDays.compute_monthly_market_summary(101, 24.0, 16.0, 1, 1, 0, weather_30, MarketDays.SEASON_SPRING, 42)
	assert_fn.call(int(summary["scheduled_days"]) >= 8, "at least 8 scheduled days in 30d month")
	assert_fn.call(int(summary["held_days"]) + int(summary["cancelled_days"]) == int(summary["scheduled_days"]), "held + cancelled == scheduled")
	assert_fn.call(float(summary["monthly_avg_shop_bonus"]) > 0.0, "monthly avg bonus positive")

	var p_zero: Dictionary = MarketDays.plan_site(0, 0.0, 0.0, 0.0, 0.0, 0, 0, 0, 0.0, MarketDays.WEATHER_CLEAR, MarketDays.SEASON_SPRING, 0)
	assert_fn.call(int(p_zero["stall_count"]) == 0 and not bool(p_zero["is_active"]), "zero plaza safe")

	var p_neg: Dictionary = MarketDays.plan_site(-50, -100.0, -200.0, -16.0, -16.0, -3, -2, -9, -4.5, MarketDays.WEATHER_CLEAR, MarketDays.SEASON_SPRING, -99)
	assert_fn.call(int(p_neg["stall_count"]) == 0 and not bool(p_neg["is_active"]), "negative plaza safe")

	var p_huge: Dictionary = MarketDays.plan_site(999999999, 10000000.0, 10000000.0, 5000.0, 5000.0, 99, 99, 100000, 1234.5, MarketDays.WEATHER_CLEAR, MarketDays.SEASON_SUMMER, 2147483647)
	assert_fn.call(int(p_huge["stall_count"]) <= MarketDays.MAX_STALLS_PER_SITE, "huge plaza clamped")

	var p_unk: Dictionary = MarketDays.plan_site(101, 0.0, 0.0, 24.0, 16.0, 1, 1, open_day, peak_h, "fog_unknown", "dry_unknown", 42)
	assert_fn.call(bool(p_unk["is_active"]), "unknown weather defaults safely")
	var empty_arr: Array[Dictionary] = []
	assert_fn.call(MarketDays.evaluate_shop_bonus_from_markets(0.0, 0.0, empty_arr) == 0.0, "empty list returns 0")
