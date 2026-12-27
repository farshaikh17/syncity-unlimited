extends RefCounted


static func run(assert_fn: Callable) -> void:
	assert_fn.call(PolicyMaker.check({"name": "Clean Air", "effects": {"pollution": -0.10}}) == "", "valid policy passes")
	assert_fn.call(PolicyMaker.check({"name": "", "effects": {"crime": -0.10}}) != "", "empty name rejected")
	assert_fn.call(PolicyMaker.check({"name": "Bad\nName", "effects": {"crime": -0.10}}) != "", "newline in name rejected")
	assert_fn.call(PolicyMaker.check({"name": "Tab\tName", "effects": {"crime": -0.10}}) != "", "tab in name rejected")
	assert_fn.call(PolicyMaker.check({"name": "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA", "effects": {"crime": -0.10}}) != "", "too-long name rejected")
	assert_fn.call(PolicyMaker.check({"name": "Empty", "effects": {}}) != "", "empty effects rejected")
	assert_fn.call(PolicyMaker.check({"name": "Five", "effects": {"crime": -0.1, "fire": -0.1, "water": -0.1, "power": -0.1, "traffic": -0.1}}) != "", ">4 effects rejected")
	assert_fn.call(PolicyMaker.check({"name": "Unknown", "effects": {"magic": -0.1}}) != "", "unknown effect rejected")
	assert_fn.call(PolicyMaker.check({"name": "ZeroPad", "effects": {"crime": 0.0}}) != "", "zero effect rejected")
	assert_fn.call(PolicyMaker.check({"name": "OutOfRange", "effects": {"crime": -0.50}}) != "", "out-of-range rejected")
	assert_fn.call(PolicyMaker.check({"name": "MicroTrick", "effects": {"crime": -0.005}}) != "", "micro-effect trick rejected")
	assert_fn.call(PolicyMaker.check({"name": "PureBad", "effects": {"crime": 0.20, "pollution": 0.20}}) != "", "pure-bad policy rejected")

	var p_ord_1: int = PolicyMaker.price_per_1000({"garbage": 0.4, "water": 0.4, "power": 0.4, "traffic": 0.4, "crime": -0.4})
	var p_ord_2: int = PolicyMaker.price_per_1000({"crime": -0.4, "garbage": 0.4, "water": 0.4, "power": 0.4, "traffic": 0.4})
	assert_fn.call(p_ord_1 == p_ord_2 and p_ord_1 > 0, "price_per_1000 is key-order invariant and closes 5th-key hiding")

	var convex_ok: bool = true
	var neg_keys: Array[String] = PolicyMaker._sorted_keys(PolicyMaker.NEGATIVE_IS_GOOD)
	for k: String in neg_keys:
		var spec: Dictionary = PolicyMaker.NEGATIVE_IS_GOOD[k] as Dictionary
		var scale_v: float = float(spec["scale"])
		var steps: Array[float] = [float(spec["min_step"]), scale_v * 0.25, scale_v * 0.50]
		for step_val: float in steps:
			if step_val * 2.0 <= scale_v + 1e-9:
				var d_single: Dictionary = {}
				d_single[k] = -step_val
				var d_double: Dictionary = {}
				d_double[k] = -(step_val * 2.0)
				if PolicyMaker.price_per_1000(d_double) <= 2 * PolicyMaker.price_per_1000(d_single):
					convex_ok = false
	var pos_keys: Array[String] = PolicyMaker._sorted_keys(PolicyMaker.POSITIVE_IS_GOOD)
	for k: String in pos_keys:
		var spec: Dictionary = PolicyMaker.POSITIVE_IS_GOOD[k] as Dictionary
		var scale_v: float = float(spec["scale"])
		var steps: Array[float] = [float(spec["min_step"]), scale_v * 0.25, scale_v * 0.50]
		for step_val: float in steps:
			if step_val * 2.0 <= scale_v + 1e-9:
				var d_single: Dictionary = {}
				d_single[k] = step_val
				var d_double: Dictionary = {}
				d_double[k] = step_val * 2.0
				if PolicyMaker.price_per_1000(d_double) <= 2 * PolicyMaker.price_per_1000(d_single):
					convex_ok = false
	assert_fn.call(convex_ok, "strict convexity holds for all 13 effects at valid steps")

	var p_good: int = PolicyMaker.price_per_1000({"crime": -0.30})
	var p_disc: int = PolicyMaker.price_per_1000({"crime": -0.30, "traffic": 0.20})
	var p_dump: int = PolicyMaker.price_per_1000({"crime": -0.30, "garbage": 0.40, "pollution": 0.40, "water": 0.40})
	assert_fn.call(p_disc < p_good and p_dump > 0, "bad effect lowers price but dump-stat never makes good free")
	assert_fn.call(PolicyMaker.price_per_1000({"crime": 0.40, "pollution": 0.40}) == 0, "pure bad returns 0")
	assert_fn.call(PolicyMaker.price_per_1000({}) == 0, "empty returns 0")

	var one_big: int = PolicyMaker.city_monthly_cost([{"effects": {"crime": -0.40}}], 10000)
	var four_split: int = PolicyMaker.city_monthly_cost([
		{"effects": {"crime": -0.10}},
		{"effects": {"crime": -0.10}},
		{"effects": {"crime": -0.10}},
		{"effects": {"crime": -0.10}},
	], 10000)
	assert_fn.call(four_split >= one_big, "splitting -0.40 crime into 4x -0.10 policies is no cheaper than 1 policy")

	assert_fn.call(PolicyMaker.monthly_cost({"crime": -0.10}, 0) == 0, "0 population costs 0")
	assert_fn.call(PolicyMaker.monthly_cost({"crime": -0.10}, -500) == 0, "negative population costs 0")
	assert_fn.call(PolicyMaker.monthly_cost({"crime": -0.04}, 10) >= 1, "tiny town with good policy still pays >= 1")
	assert_fn.call(PolicyMaker.monthly_cost({"crime": -0.40}, 1000000000000) == PolicyMaker.monthly_cost({"crime": -0.40}, PolicyMaker.MAX_POPULATION), "huge population clamped safely")

	assert_fn.call(PolicyMaker.price_per_1000({"crime": -1000000000.0}) == PolicyMaker.price_per_1000({"crime": -0.40}), "huge negative clamps")
	assert_fn.call(PolicyMaker.price_per_1000({"rating": 1000000000000.0}) == PolicyMaker.price_per_1000({"rating": 5.0}), "huge positive clamps")
	assert_fn.call(PolicyMaker.price_per_1000({"health": -1000000000.0}) == 0, "huge negative health returns 0")
	assert_fn.call(PolicyMaker.price_per_1000({"crime": -0.0001}) == 1, "tiny unvalidated good effect is never free")
