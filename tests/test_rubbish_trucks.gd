extends RefCounted
## Checks written by Gemini for sim/rubbish_trucks.gd.


static func run(assert_fn: Callable) -> void:
	var r0: Dictionary = RubbishTrucks.simulate_city([], 5, 100.0, 50.0, 50.0, 50.0)
	assert_fn.call(float(r0["total_generated_tpd"]) == 0.0 and int(r0["total_truck_trips_day"]) == 0, "empty city returns zeros")

	var d_sample: Array = [
		{"id": "d1", "name": "Old Town", "residents": 15000, "shop_jobs": 2500, "industry_jobs": 1200, "haul_distance_km": 4.5, "road_id": "main_rd"},
		{"id": "d2", "name": "Bayfront", "residents": 10000, "shop_jobs": 3000, "industry_jobs": 200, "haul_distance_km": 6.0, "road_id": "bay_rd"},
	]
	var a: Dictionary = RubbishTrucks.simulate_city(d_sample, 4, 20.0, 15.0, 20.0, 20.0)
	var b: Dictionary = RubbishTrucks.simulate_city(d_sample, 4, 20.0, 15.0, 20.0, 20.0)
	assert_fn.call(a == b, "identical inputs produce identical output")

	var t10k: float = RubbishTrucks.daily_waste_tons(10000, 2000, 1000)
	assert_fn.call(absf(t10k - 11.2) < 0.01, "10k res + 2k shop + 1k ind produces 11.2 tons/day")
	assert_fn.call(RubbishTrucks.daily_waste_tons(0, 0, 0) == 0.0, "zero pop yields zero waste")
	assert_fn.call(RubbishTrucks.daily_waste_tons(-5000, -100, -50) == 0.0, "negative pop yields zero waste")

	var neg: Dictionary = RubbishTrucks.simulate_city(
		[{"id": "n1", "residents": -100, "haul_distance_km": -5.0, "bin_capacity_tons": -10.0}],
		-5, -10.0, -10.0, -10.0, -10.0
	)
	assert_fn.call(float(neg["total_generated_tpd"]) == 0.0 and int(neg["trucks_assigned"]) == 0, "negative simulation inputs clamped")

	var huge: Dictionary = RubbishTrucks.simulate_city(
		[{"id": "h1", "residents": 200000, "shop_jobs": 40000, "industry_jobs": 35000, "haul_distance_km": 8.0}],
		20, 120.0, 80.0, 100.0, 100.0
	)
	assert_fn.call(float(huge["total_generated_tpd"]) > 200.0 and int(huge["total_truck_trips_day"]) > 20, "200k city produces realistic waste and trips")

	var no_t: Dictionary = RubbishTrucks.simulate_city(d_sample, 0, 50.0, 50.0, 50.0, 50.0)
	assert_fn.call(float(no_t["total_collected_tpd"]) == 0.0 and float(no_t["total_uncollected_tpd"]) == float(no_t["total_generated_tpd"]), "zero trucks leaves all waste uncollected")
	assert_fn.call(str(no_t["districts"][0]["bin_status"]) == "overflowing", "zero trucks marks bins overflowing")

	var full_t: Dictionary = RubbishTrucks.simulate_city(d_sample, 10, 50.0, 50.0, 50.0, 50.0)
	assert_fn.call(float(full_t["total_uncollected_tpd"]) == 0.0, "adequate trucks collect 100% of waste")

	var d0: Dictionary = full_t["districts"][0]
	assert_fn.call(int(d0["truck_trips_day"]) == int(ceil(float(d0["collected_tpd"]) / RubbishTrucks.TRUCK_CAPACITY_TONS)), "truck trips match capacity math")
	assert_fn.call(absf(float(d0["truck_km_day"]) - float(d0["truck_trips_day"]) * 4.5 * 2.0) < 0.05, "round-trip road distance accurate")

	var sp: Dictionary = full_t["disposal_split_tpd"]
	assert_fn.call(float(sp["recycling"]) <= float(full_t["total_collected_tpd"]) * RubbishTrucks.MAX_RECYCLING_SHARE + 0.05, "recycling respects stream cap")
	assert_fn.call(float(sp["compost"]) <= float(full_t["total_collected_tpd"]) * RubbishTrucks.MAX_COMPOST_SHARE + 0.05, "compost respects stream cap")
	var sp_sum: float = float(sp["recycling"]) + float(sp["compost"]) + float(sp["wte_burn"]) + float(sp["landfill"]) + float(sp["dumped"])
	assert_fn.call(absf(sp_sum - float(full_t["total_collected_tpd"])) < 0.1, "disposal split sums to collected waste")

	assert_fn.call(float(full_t["power_mwh_month"]) > 0.0, "waste-to-energy generates positive power MWh")
	var no_wte: Dictionary = RubbishTrucks.simulate_city(d_sample, 10, 50.0, 50.0, 0.0, 50.0)
	assert_fn.call(float(no_wte["power_mwh_month"]) == 0.0, "zero WTE generates zero power")

	var dumped_res: Dictionary = RubbishTrucks.simulate_city(d_sample, 10, 0.0, 0.0, 0.0, 0.0)
	assert_fn.call(float(dumped_res["disposal_split_tpd"]["dumped"]) > 0.0, "zero facility capacity marks waste dumped")
	assert_fn.call(float(dumped_res["pollution_units_month"]) > float(full_t["pollution_units_month"]) * 2.0, "dumping spikes pollution")

	var cmp_all: Dictionary = RubbishTrucks.compare_choices(100.0)
	var ch: Dictionary = cmp_all["choices"]
	assert_fn.call(ch.size() == 4 and ch.has("landfill") and ch.has("recycling") and ch.has("wte_burn") and ch.has("compost"), "all 4 disposal choices returned")
	assert_fn.call(float(ch["landfill"]["pollution_units"]) > float(ch["recycling"]["pollution_units"]), "landfill pollutes more than recycling")
	assert_fn.call(float(ch["wte_burn"]["power_mwh_month"]) > 0.0 and float(ch["landfill"]["power_mwh_month"]) == 0.0, "only WTE produces electricity")
	assert_fn.call(float(ch["compost"]["pollution_units"]) < float(ch["wte_burn"]["pollution_units"]), "compost pollutes less than burning")

	var cmp_z: Dictionary = RubbishTrucks.compare_choices(0.0)
	assert_fn.call(float(cmp_z["choices"]["landfill"]["net_monthly_cost"]) == 0.0, "zero tons yields zero cost")
	var cmp_n: Dictionary = RubbishTrucks.compare_choices(-50.0)
	assert_fn.call(float(cmp_n["daily_tons"]) == 0.0, "negative tons clamped to zero")
	assert_fn.call(int(full_t["trucks_needed"]) == int(ceil(float(full_t["total_generated_tpd"]) / 24.0)), "trucks needed math exact")

	var near: Dictionary = RubbishTrucks.simulate_city([{"id": "d1", "residents": 15000, "shop_jobs": 2500, "industry_jobs": 1200, "haul_distance_km": 1.0}], 5, 20.0, 20.0, 20.0, 20.0)
	var far: Dictionary = RubbishTrucks.simulate_city([{"id": "d1", "residents": 15000, "shop_jobs": 2500, "industry_jobs": 1200, "haul_distance_km": 12.0}], 5, 20.0, 20.0, 20.0, 20.0)
	assert_fn.call(float(far["monthly_cost_breakdown"]["truck_fuel"]) > float(near["monthly_cost_breakdown"]["truck_fuel"]) * 10.0, "longer road hauls raise fuel cost")

	var mb: Dictionary = full_t["monthly_cost_breakdown"]
	var gross: float = float(mb["trucks_fixed"]) + float(mb["truck_fuel"]) + float(mb["facilities_fixed"]) + float(mb["facilities_opex"])
	assert_fn.call(float(mb["net_total"]) < gross, "recycling/compost/WTE revenue offsets gross cost")
