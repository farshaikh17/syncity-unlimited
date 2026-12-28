extends RefCounted

static func run(assert_fn: Callable) -> void:
	var tp: TradePrices = TradePrices.new()
	assert_fn.call(absf(tp.price("power") - 10.0) < 0.0001, "default power base price is 10.0")
	assert_fn.call(absf(tp.price("water") - 8.0) < 0.0001, "default water base price is 8.0")
	assert_fn.call(absf(tp.price("coal") - 12.0) < 0.0001, "default coal base price is 12.0")
	assert_fn.call(absf(tp.price("oil") - 18.0) < 0.0001, "default oil base price is 18.0")
	assert_fn.call(absf(tp.price("ore") - 15.0) < 0.0001, "default ore base price is 15.0")
	assert_fn.call(absf(tp.price("food") - 9.0) < 0.0001, "default food base price is 9.0")
	assert_fn.call(tp.price("diamonds") == 0.0 and tp.price_int("diamonds") == 0, "unknown good returns 0")

	tp.setup({"power": 20.0, "water": 10.0, "coal": 50.0, "oil": 100.0, "ore": 40.0, "food": 15.0})
	assert_fn.call(absf(tp.price("oil") - 100.0) < 0.0001 and tp.price_int("oil") == 100, "custom setup and price_int")

	var oil_before: float = tp.price("oil")
	var coal_before: float = tp.price("coal")
	tp.step_month({"coal": 10000.0}, {"oil": 10000.0})
	assert_fn.call(tp.price("oil") > oil_before and tp.last_delta("oil") > 0.0, "shortage raises oil price and records positive delta")
	assert_fn.call((tp.price("oil") - oil_before) / oil_before <= 0.030001, "oil monthly rise stays within 3%")
	assert_fn.call(tp.price("coal") < coal_before and tp.last_delta("coal") < 0.0, "surplus lowers coal price and records negative delta")
	assert_fn.call((coal_before - tp.price("coal")) / coal_before <= 0.030001, "coal monthly drop stays within 3%")

	for i: int in range(100):
		tp.step_month({"coal": 1000000.0}, {"oil": 1000000.0})
	assert_fn.call(absf(tp.price("oil") - 130.0) < 0.001, "oil caps at 130%")
	assert_fn.call(absf(tp.price("coal") - 35.0) < 0.001, "coal floors at 70%")

	tp.step_month({"oil": 1000.0}, {"oil": 1005.0})
	assert_fn.call(tp.price("oil") < 130.0, "tiny lingering shortage allows mean reversion off 130% ceiling")

	for j: int in range(40):
		tp.step_month({}, {})
	assert_fn.call(absf(tp.price("oil") - 100.0) < 0.001 and absf(tp.price("coal") - 50.0) < 0.001, "idle trade returns to exact base price")

	var tp_bad: TradePrices = TradePrices.new()
	tp_bad.setup({"power": 0.0, "water": -50.0, "coal": "invalid", "oil": NAN, "ore": INF})
	assert_fn.call(tp_bad.price("power") == 0.0 and tp_bad.price("water") == 0.0, "zero and negative base prices clamp to 0")
	assert_fn.call(tp_bad.price("coal") == 0.0 and tp_bad.price("oil") == 0.0 and tp_bad.price("ore") == 0.0, "corrupt/NaN/Inf base prices handled safely")
	tp_bad.step_month({"food": -100.0, "power": "bad"}, {"food": NAN, "water": INF})
	assert_fn.call(absf(tp_bad.price("food") - 9.0) < 0.0001, "corrupt and negative volumes treated as zero")

	var tp_huge: TradePrices = TradePrices.new()
	tp_huge.setup({"power": 1000000000.0, "water": 1000000000.0})
	tp_huge.step_month({"power": 1000000000000000.0}, {"water": 1000000000000000.0})
	assert_fn.call(not is_nan(tp_huge.price("power")) and tp_huge.price("power") >= 700000000.0, "huge sold volume stays safe")
	assert_fn.call(not is_nan(tp_huge.price("water")) and tp_huge.price("water") <= 1300000000.0, "huge wanted volume stays safe")

	var corrupt_restored: TradePrices = TradePrices.from_dict({"base_prices": {"power": "oops"}, "multipliers": {"power": "bad", "water": 99.0}, "months_elapsed": "nope"})
	assert_fn.call(absf(corrupt_restored.multiplier("water") - 1.30) < 0.0001 and corrupt_restored.price("power") == 0.0, "corrupted from_dict recovers safely")

	var det_a: TradePrices = TradePrices.new()
	var det_b: TradePrices = TradePrices.new()
	for m: int in range(12):
		det_a.step_month({"power": float(m * 50)}, {"power": 250.0})
		det_b.step_month({"power": float(m * 50)}, {"power": 250.0})
	assert_fn.call(absf(det_a.price("power") - det_b.price("power")) < 0.000001, "deterministic across runs")
	var rt: TradePrices = TradePrices.from_dict(det_a.to_dict())
	assert_fn.call(absf(rt.price("power") - det_a.price("power")) < 0.000001 and absf(rt.last_delta("power") - det_a.last_delta("power")) < 0.000001, "to_dict/from_dict preserves price and last_delta")
