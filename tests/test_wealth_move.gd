extends RefCounted
## Checks written by Gemini for sim/wealth_move.gd.


static func run(assert_fn: Callable) -> void:
	var r0: Dictionary = WealthMove.step_wealth_move_month([])
	assert_fn.call(int(r0["total_population"]) == 0, "empty city")

	var r1: Dictionary = WealthMove.step_wealth_move_month([{"district_id": "solo", "low": 500, "mid": 600, "high": 400, "housing_capacity": 2000}])
	assert_fn.call(int(r1["total_population"]) == 1500 and int(r1["total_moved"]) == 0, "single district")

	var base_city: Array[Dictionary] = [
		{"district_id": "old_quarter", "low": 1500, "mid": 2500, "high": 2000, "housing_capacity": 7500, "land_value": 52, "crime": 78, "pollution": 72, "schools": 28, "views": 40},
		{"district_id": "harbor_hills", "low": 600, "mid": 1800, "high": 2600, "housing_capacity": 7000, "land_value": 82, "crime": 12, "pollution": 14, "schools": 88, "views": 90},
		{"district_id": "mill_flats", "low": 3200, "mid": 1200, "high": 200, "housing_capacity": 6500, "land_value": 24, "crime": 45, "pollution": 62, "schools": 35, "views": 22},
		{"district_id": "oak_suburb", "low": 1200, "mid": 2800, "high": 1200, "housing_capacity": 7000, "land_value": 58, "crime": 18, "pollution": 16, "schools": 74, "views": 65},
	]
	var step1: Dictionary = WealthMove.step_wealth_move_month(base_city)
	assert_fn.call(int(step1["total_low"]) == 6500 and int(step1["total_mid"]) == 8300 and int(step1["total_high"]) == 6000, "tier conservation")
	assert_fn.call(step1 == WealthMove.step_wealth_move_month(base_city), "determinism")

	var cap_city: Array[Dictionary] = [
		{"district_id": "bad", "low": 1000, "mid": 2000, "high": 2000, "housing_capacity": 6000, "land_value": 20, "crime": 90, "pollution": 90, "schools": 10, "views": 10},
		{"district_id": "tiny_paradise", "low": 0, "mid": 0, "high": 990, "housing_capacity": 1000, "land_value": 90, "crime": 5, "pollution": 5, "schools": 95, "views": 95},
		{"district_id": "open_suburb", "low": 500, "mid": 500, "high": 500, "housing_capacity": 5000, "land_value": 65, "crime": 15, "pollution": 15, "schools": 75, "views": 70},
	]
	var r_cap: Dictionary = WealthMove.step_wealth_move_month(cap_city)
	var cap_ds: Array = r_cap["districts"]
	assert_fn.call(int(cap_ds[1]["total_pop"]) <= 1000 and int(r_cap["total_high"]) == 3490, "capacity enforced")

	var full_city: Array[Dictionary] = [
		{"district_id": "a", "low": 1000, "mid": 1000, "high": 1000, "housing_capacity": 3000, "crime": 95, "pollution": 95},
		{"district_id": "b", "low": 1000, "mid": 1000, "high": 1000, "housing_capacity": 3000, "crime": 5, "pollution": 5, "schools": 95, "views": 95, "land_value": 90},
	]
	var r_full: Dictionary = WealthMove.step_wealth_move_month(full_city)
	assert_fn.call(int(r_full["total_population"]) == 6000, "full city conserved")

	var s1_ds: Array = step1["districts"]
	assert_fn.call((2000 - int(s1_ds[0]["high"])) <= int(2000.0 * WealthMove.MAX_MONTHLY_SHIFT_FRAC) + 1, "max 4% outflow")

	var gent_city: Array[Dictionary] = [
		{"district_id": "booming_core", "low": 4000, "mid": 1000, "high": 500, "housing_capacity": 8000, "land_value": 92, "crime": 10, "pollution": 10, "schools": 90, "views": 90},
		{"district_id": "affordable_east", "low": 1000, "mid": 1000, "high": 100, "housing_capacity": 8000, "land_value": 18, "crime": 20, "pollution": 20, "schools": 50, "views": 40},
	]
	var r_gent: Dictionary = WealthMove.step_wealth_move_month(gent_city)
	var g_ds: Array = r_gent["districts"]
	assert_fn.call(bool(g_ds[0]["gentrifying"]) and int(g_ds[0]["displaced_low_monthly"]) > 0, "gentrification tracked")
	assert_fn.call(str(s1_ds[0]["main_push_factor"]) == "high_crime", "push factor")
	assert_fn.call(str(s1_ds[1]["main_pull_factor"]) == "scenic_views", "pull factor")

	var sep_city: Array[Dictionary] = [
		{"district_id": "poor_towers", "low": 9000, "mid": 1000, "high": 0, "housing_capacity": 12000, "land_value": 20, "crime": 30, "pollution": 35, "schools": 40, "views": 30},
		{"district_id": "rich_villas", "low": 0, "mid": 100, "high": 400, "housing_capacity": 600, "land_value": 90, "crime": 5, "pollution": 5, "schools": 95, "views": 95},
	]
	var r_sep: Dictionary = WealthMove.step_wealth_move_month(sep_city)
	assert_fn.call(int(r_sep["total_population"]) == 10500, "density wealth separation")

	var s_base: Dictionary = WealthMove.score_district({"land_value": 60, "crime": 20, "pollution": 20, "schools": 60, "views": 60})
	assert_fn.call(float(WealthMove.score_district({"land_value": 60, "crime": 80, "pollution": 20, "schools": 60, "views": 60})["high"]) < float(s_base["high"]), "crime lowers high")
	assert_fn.call(float(WealthMove.score_district({"land_value": 60, "crime": 20, "pollution": 80, "schools": 60, "views": 60})["high"]) < float(s_base["high"]), "pollution lowers high")
	assert_fn.call(float(WealthMove.score_district({"land_value": 60, "crime": 20, "pollution": 20, "schools": 95, "views": 60})["mid"]) > float(s_base["mid"]), "schools raise mid")
	assert_fn.call(float(WealthMove.score_district({"land_value": 60, "crime": 20, "pollution": 20, "schools": 60, "views": 95})["high"]) > float(s_base["high"]), "views raise high")

	var r_zero: Dictionary = WealthMove.step_wealth_move_month([
		{"district_id": "z1", "low": 0, "mid": 0, "high": 0, "housing_capacity": 0},
		{"district_id": "z2", "low": 0, "mid": 0, "high": 0, "housing_capacity": 0},
	])
	assert_fn.call(int(r_zero["total_population"]) == 0, "zero inputs")

	var r_neg: Dictionary = WealthMove.step_wealth_move_month([
		{"district_id": "n1", "low": -50, "mid": -100, "high": -10, "housing_capacity": -500, "land_value": -40, "crime": -20},
		{"district_id": "n2", "low": 100, "mid": 100, "high": 100, "housing_capacity": 500},
	])
	assert_fn.call(int(r_neg["total_population"]) == 300, "negative clamping")

	var r_huge: Dictionary = WealthMove.step_wealth_move_month([
		{"district_id": "h1", "low": 1000000, "mid": 1000000, "high": 1000000, "housing_capacity": 5000000, "land_value": 1e9, "crime": 1e9},
		{"district_id": "h2", "low": 1000000, "mid": 1000000, "high": 1000000, "housing_capacity": 5000000, "land_value": 80, "crime": 5, "schools": 90, "views": 90},
	])
	assert_fn.call(int(r_huge["total_population"]) == 6000000, "huge conservation")

	var r_nan: Dictionary = WealthMove.step_wealth_move_month([
		{"district_id": "nan1", "low": 500, "mid": 500, "high": 500, "land_value": NAN, "crime": INF, "pollution": -INF},
		{"district_id": "nan2", "low": 500, "mid": 500, "high": 500, "schools": NAN, "views": INF},
	])
	assert_fn.call(int(r_nan["total_population"]) == 3000, "NaN/Inf guarded")

	# 20. 36-month decline & rescue
	var sim: Array[Dictionary] = base_city.duplicate(true)
	for _m: int in range(12):
		var r_dec: Dictionary = WealthMove.step_wealth_move_month(sim)
		sim = r_dec["districts"]
	sim[0]["crime"] = 8.0
	sim[0]["pollution"] = 8.0
	sim[0]["schools"] = 92.0
	sim[0]["land_value"] = 86.0
	sim[0]["views"] = 94.0
	var final_res: Dictionary = {}
	for _m2: int in range(24):
		final_res = WealthMove.step_wealth_move_month(sim)
		sim = final_res["districts"]
	assert_fn.call(float(sim[0]["wealth_index"]) > 0.5417 and int(final_res["total_population"]) == 20800, "36-month rescue & conservation")
