extends RefCounted
## Checks written by Gemini for sim/crime_model.gd.


static func run(assert_fn: Callable) -> void:
	var r0: Dictionary = CrimeModel.step_city([], 100, 0)
	assert_fn.call(float(r0["city_crime_avg"]) == 0.0 and int(r0["total_incidents"]) == 0, "empty city returns zeros")

	var d_sample: Array = [
		{"id": "d1", "name": "Dockside", "population": 12000, "unemployment_pct": 28.0, "wealth": 25.0, "schools": 30.0, "empty_building_pct": 22.0, "police_cover": 50.0, "patrol_cars": 8, "crime": 45.0},
	]
	var a: Dictionary = CrimeModel.step_city(d_sample, 400, 120)
	var b: Dictionary = CrimeModel.step_city(d_sample, 400, 120)
	assert_fn.call(a == b, "identical inputs produce identical output")

	var police_only: Array = [
		{"id": "p1", "name": "Police State", "population": 20000, "unemployment_pct": 45.0, "wealth": 20.0, "schools": 15.0, "empty_building_pct": 35.0, "police_cover": 100.0, "patrol_cars": 5000, "crime": 60.0},
	]
	var h_police: Array = CrimeModel.simulate_months(police_only, 5000, 200, 24)
	var final_police_crime: float = float(h_police[h_police.size() - 1]["city_crime_avg"])
	assert_fn.call(final_police_crime >= 30.0, "100% police + 5000 patrols alone cannot bring structural crime below 30")
	assert_fn.call(str(h_police[h_police.size() - 1]["districts"][0]["advice"]).contains("More police alone will not solve crime"), "advice warns player that police alone will not solve crime")

	var root_fix: Array = [
		{"id": "r1", "name": "Healthy District", "population": 20000, "unemployment_pct": 4.0, "wealth": 72.0, "schools": 88.0, "empty_building_pct": 2.0, "police_cover": 55.0, "patrol_cars": 12, "crime": 60.0},
	]
	var h_root: Array = CrimeModel.simulate_months(root_fix, 500, 50, 24)
	var final_root_crime: float = float(h_root[h_root.size() - 1]["city_crime_avg"])
	assert_fn.call(final_root_crime < 15.0, "fixing jobs, schools, and empty buildings solves crime")
	assert_fn.call(final_root_crime < final_police_crime - 20.0, "root-cause fix beats police-only dramatically")

	var supp_max: float = CrimeModel.compute_police_suppression(100.0, 1000000, 1000)
	assert_fn.call(supp_max <= CrimeModel.MAX_POLICE_SUPPRESSION_FRAC, "police suppression never exceeds 0.55 cap")

	assert_fn.call(CrimeModel.compute_police_suppression(0.0, 0, 10000) == 0.0, "zero police gives zero suppression")

	var neg: Dictionary = CrimeModel.step_city(
		[{"id": "n1", "population": -500, "unemployment_pct": -20.0, "wealth": -10.0, "schools": -50.0, "empty_building_pct": -5.0, "police_cover": -30.0, "patrol_cars": -10, "crime": -40.0}],
		-100,
		-50
	)
	assert_fn.call(float(neg["city_crime_avg"]) == 0.0 and int(neg["inmates_end"]) == 0, "negative inputs clamped to zero")

	var huge: Dictionary = CrimeModel.step_city(
		[{"id": "h1", "population": 250000, "unemployment_pct": 999.0, "wealth": 999.0, "schools": 999.0, "empty_building_pct": 999.0, "police_cover": 999.0, "patrol_cars": 999999, "crime": 999.0}],
		500000,
		100000
	)
	assert_fn.call(float(huge["city_crime_avg"]) >= 0.0 and float(huge["city_crime_avg"]) <= 100.0 and int(huge["total_incidents"]) > 0, "huge inputs bounded and valid")

	var zpop: Dictionary = CrimeModel.step_city(
		[{"id": "z1", "population": 0, "unemployment_pct": 50.0, "wealth": 10.0, "schools": 10.0, "empty_building_pct": 80.0, "police_cover": 0.0, "patrol_cars": 0, "crime": 50.0}],
		100,
		0
	)
	assert_fn.call(int(zpop["total_incidents"]) == 0 and int(zpop["total_arrests"]) == 0, "zero pop yields zero incidents")

	var p_base: float = CrimeModel.compute_root_pressure(5.0, 70.0, 80.0, 2.0)
	var p_jobs: float = CrimeModel.compute_root_pressure(35.0, 70.0, 80.0, 2.0)
	var p_poor: float = CrimeModel.compute_root_pressure(5.0, 15.0, 80.0, 2.0)
	var p_nosch: float = CrimeModel.compute_root_pressure(5.0, 70.0, 15.0, 2.0)
	var p_empty: float = CrimeModel.compute_root_pressure(5.0, 70.0, 80.0, 35.0)
	assert_fn.call(p_jobs > p_base + 20.0, "high unemployment raises crime pressure strongly")
	assert_fn.call(p_poor > p_base + 8.0, "low wealth raises crime pressure")
	assert_fn.call(p_nosch > p_base + 12.0, "weak schools raise crime pressure")
	assert_fn.call(p_empty > p_base + 15.0, "empty buildings raise crime pressure strongly")

	var s_nopat: float = CrimeModel.compute_police_suppression(50.0, 0, 10000)
	var s_pat: float = CrimeModel.compute_police_suppression(50.0, 10, 10000)
	assert_fn.call(s_pat > s_nopat, "active patrols add suppression on top of station cover")

	var d_no_p: Dictionary = CrimeModel.step_city(
		[{"id": "a1", "population": 10000, "unemployment_pct": 25.0, "wealth": 30.0, "schools": 40.0, "empty_building_pct": 15.0, "police_cover": 50.0, "patrol_cars": 0, "crime": 50.0}],
		500,
		50
	)
	var d_with_p: Dictionary = CrimeModel.step_city(
		[{"id": "a1", "population": 10000, "unemployment_pct": 25.0, "wealth": 30.0, "schools": 40.0, "empty_building_pct": 15.0, "police_cover": 50.0, "patrol_cars": 15, "crime": 50.0}],
		500,
		50
	)
	assert_fn.call(int(d_with_p["total_arrests"]) > int(d_no_p["total_arrests"]), "patrols increase arrests")

	var d_ok_pr: Dictionary = CrimeModel.step_city(d_sample, 500, 100)
	var d_over_pr: Dictionary = CrimeModel.step_city(d_sample, 50, 100)
	assert_fn.call(float(d_over_pr["city_crime_avg"]) > float(d_ok_pr["city_crime_avg"]), "overcrowded prison raises crime")

	var d_nopr: Dictionary = CrimeModel.step_city(d_sample, 0, 50)
	assert_fn.call(int(d_nopr["inmates_end"]) == 0, "zero prison capacity holds zero inmates")

	var r_bad: Dictionary = CrimeModel.step_city(
		[{"id": "b1", "population": 10000, "unemployment_pct": 40.0, "wealth": 25.0, "schools": 15.0, "empty_building_pct": 10.0, "police_cover": 40.0, "patrol_cars": 5, "crime": 40.0}],
		500,
		200
	)
	var r_good: Dictionary = CrimeModel.step_city(
		[{"id": "g1", "population": 10000, "unemployment_pct": 3.0, "wealth": 75.0, "schools": 90.0, "empty_building_pct": 2.0, "police_cover": 40.0, "patrol_cars": 5, "crime": 40.0}],
		500,
		200
	)
	assert_fn.call(float(r_good["recidivism_rate"]) < float(r_bad["recidivism_rate"]), "good schools and jobs reduce recidivism")

	assert_fn.call(float(h_police[h_police.size() - 1]["monthly_security_cost"]) > float(h_root[h_root.size() - 1]["monthly_security_cost"]) * 10.0, "police-only approach is massively more expensive")
	assert_fn.call(float(h_root[0]["city_crime_avg"]) > 35.0, "crime declines gradually rather than teleporting")
	assert_fn.call(str(d_over_pr["districts"][0]["advice"]).contains("overcrowded"), "overcrowded prison triggers specific advice")
	assert_fn.call(int(d_with_p["total_arrests"]) <= int(d_with_p["total_incidents"]), "arrests never exceed incidents")
	assert_fn.call(CrimeModel.compute_root_pressure(100.0, 0.0, 0.0, 100.0) <= 100.0, "max root pressure clamped at 100")

	var mix: Dictionary = CrimeModel.step_city(
		[
			{"id": "safe", "population": 10000, "unemployment_pct": 3.0, "wealth": 85.0, "schools": 90.0, "empty_building_pct": 1.0, "police_cover": 70.0, "patrol_cars": 8, "crime": 10.0},
			{"id": "rough", "population": 10000, "unemployment_pct": 35.0, "wealth": 20.0, "schools": 20.0, "empty_building_pct": 30.0, "police_cover": 20.0, "patrol_cars": 1, "crime": 75.0},
		],
		500,
		100
	)
	var c0: float = float(mix["districts"][0]["crime"])
	var c1: float = float(mix["districts"][1]["crime"])
	assert_fn.call(float(mix["city_crime_avg"]) >= minf(c0, c1) and float(mix["city_crime_avg"]) <= maxf(c0, c1), "city crime average bounded by districts")
