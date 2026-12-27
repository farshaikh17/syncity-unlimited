extends RefCounted
## Checks written by Gemini for sim/district_demand.gd.


static func run(assert_fn: Callable) -> void:
	var st0: Dictionary = DistrictDemand.step_demand_month({}, {"tax_pct": 9.0, "connections": 60.0})
	assert_fn.call(float(st0["demand_res"]) > 0.0 and float(st0["residential"]) >= 1.0, "empty city bootstrap")

	var s_in: Dictionary = {"residential": 5000.0, "shops": 900.0, "offices": 800.0, "industry": 900.0, "demand_res": 10.0}
	var p_in: Dictionary = {"tax_res": 8.0, "tax_shops": 9.0, "tax_offices": 7.0, "tax_ind": 11.0, "schools": 70.0, "wealth": 65.0, "connections": 75.0}
	assert_fn.call(DistrictDemand.step_demand_month(s_in, p_in) == DistrictDemand.step_demand_month(s_in, p_in), "determinism")

	var st_tax: Dictionary = DistrictDemand.step_demand_month(
		{"residential": 10000.0, "shops": 1800.0, "offices": 1600.0, "industry": 1800.0},
		{"tax_res": 9.0, "tax_shops": 9.0, "tax_offices": 5.0, "tax_ind": 16.0, "schools": 75.0, "wealth": 70.0, "connections": 70.0}
	)
	assert_fn.call(float(st_tax["demand_offices"]) > float(st_tax["demand_industry"]), "per-zone tax steering")

	var st_cap: Dictionary = DistrictDemand.step_demand_month(
		{"residential": 995.0, "shops": 180.0, "offices": 160.0, "industry": 180.0, "demand_res": 30.0},
		{"tax_pct": 6.0, "zoned_cap_res": 1000.0}
	)
	assert_fn.call(float(st_cap["residential"]) <= 1000.0 and float(st_cap["residential"]) >= 995.0, "zoned cap respected")

	var st_zcap: Dictionary = DistrictDemand.step_demand_month({"residential": 0.0}, {"tax_pct": 5.0, "zoned_cap_res": 0.0})
	assert_fn.call(float(st_zcap["residential"]) == 0.0, "zero cap blocks growth")

	var st_tech: Dictionary = DistrictDemand.step_demand_month(
		{"residential": 20000.0, "shops": 3600.0, "offices": 5000.0, "industry": 1000.0, "demand_res": 20.0},
		{"tax_pct": 8.0, "wealth": 85.0, "schools": 90.0, "connections": 80.0}
	)
	var tech_w: Dictionary = st_tech["demand_res_by_wealth"]
	assert_fn.call(float(tech_w["rich"]) > float(tech_w["poor"]), "rich sub-demand leads in tech city")

	var st_ind: Dictionary = DistrictDemand.step_demand_month(
		{"residential": 20000.0, "shops": 3000.0, "offices": 500.0, "industry": 6500.0, "demand_res": 20.0},
		{"tax_pct": 8.0, "wealth": 20.0, "schools": 20.0, "connections": 80.0}
	)
	var ind_w: Dictionary = st_ind["demand_res_by_wealth"]
	assert_fn.call(float(ind_w["poor"]) > float(ind_w["rich"]), "poor sub-demand leads in ind city")

	var st_hi: Dictionary = DistrictDemand.step_demand_month({"residential": 10000.0, "demand_res": 0.0}, {"tax_pct": 25.0})
	assert_fn.call(float(st_hi["demand_res"]) < 0.0 and float(st_hi["demand_res"]) >= -DistrictDemand.MAX_MONTHLY_DEMAND_STEP, "high tax damped")

	var st_lo: Dictionary = DistrictDemand.step_demand_month({"residential": 10000.0, "demand_res": 0.0}, {"tax_pct": 0.0})
	assert_fn.call(float(st_lo["demand_res"]) <= DistrictDemand.MAX_MONTHLY_DEMAND_STEP, "zero tax step clamped")

	var st_unemp: Dictionary = DistrictDemand.step_demand_month({"residential": 10000.0, "shops": 500.0, "offices": 500.0, "industry": 500.0}, {"tax_pct": 9.0})
	assert_fn.call(float(st_unemp["unemployment_pct"]) > 50.0, "unemployment reported")

	var st_vac: Dictionary = DistrictDemand.step_demand_month({"residential": 2000.0, "shops": 1000.0, "offices": 1000.0, "industry": 1000.0}, {"tax_pct": 9.0})
	assert_fn.call(float(st_vac["job_vacancy_pct"]) > 50.0, "job vacancy reported")

	var drv: Dictionary = st_vac["primary_drivers"]
	assert_fn.call(drv.size() == 4, "4 primary drivers")

	var st_zero: Dictionary = DistrictDemand.step_demand_month(
		{"residential": 0.0, "shops": 0.0, "offices": 0.0, "industry": 0.0},
		{"tax_pct": 0.0, "wealth": 0.0, "schools": 0.0, "connections": 0.0}
	)
	assert_fn.call(float(st_zero["residential"]) >= 0.0, "zero inputs safe")

	var st_neg: Dictionary = DistrictDemand.step_demand_month(
		{"residential": -500.0, "shops": -100.0, "demand_res": -500.0},
		{"tax_pct": -10.0, "wealth": -50.0, "schools": -50.0, "connections": -50.0}
	)
	assert_fn.call(float(st_neg["residential"]) >= 0.0 and float(st_neg["demand_res"]) >= -100.0, "negative inputs clamped")

	var st_huge: Dictionary = DistrictDemand.step_demand_month(
		{"residential": 1e9, "shops": 1e9, "demand_res": 1e9},
		{"tax_pct": 1e9, "wealth": 1e9, "schools": 1e9, "connections": 1e9}
	)
	assert_fn.call(float(st_huge["residential"]) <= DistrictDemand.MAX_ENTITY_CAP, "huge inputs clamped")

	var st_nan: Dictionary = DistrictDemand.step_demand_month(
		{"residential": NAN, "shops": INF, "demand_res": -INF},
		{"tax_pct": NAN, "wealth": INF, "schools": -INF, "connections": NAN}
	)
	assert_fn.call(not is_nan(float(st_nan["residential"])) and not is_inf(float(st_nan["demand_res"])), "NaN/Inf guarded")

	# 17–20. 60-month whipsaw & growth stability check inside GDScript
	var ws: Dictionary = {"residential": 120.0, "shops": 22.0, "offices": 16.0, "industry": 24.0, "demand_res": 15.0}
	var max_sw: float = 0.0
	for m: int in range(1, 61):
		var tx: float = 5.0 if ((m / 6) % 2 == 0) else 15.0
		ws = DistrictDemand.step_demand_month(ws, {"tax_pct": tx, "connections": 65.0})
		if float(ws["max_monthly_swing"]) > max_sw:
			max_sw = float(ws["max_monthly_swing"])
	assert_fn.call(max_sw <= DistrictDemand.MAX_MONTHLY_DEMAND_STEP, "whipsaw max swing bounded")
	assert_fn.call(float(ws["residential"]) > 0.0, "whipsaw city survives")
	assert_fn.call(float(ws["demand_res"]) >= -100.0 and float(ws["demand_res"]) <= 100.0, "demand in bounds")
	assert_fn.call(float(ws["jobs_per_worker"]) >= 0.0, "jobs per worker non-negative")
