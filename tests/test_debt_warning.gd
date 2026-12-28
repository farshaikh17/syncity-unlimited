extends RefCounted
## Checks written by Gemini for sim/debt_warning.gd.


static func run(assert_fn: Callable) -> void:
	var z: Dictionary = DebtWarning.evaluate({})
	assert_fn.call(str(z["warning_level"]) == "bankrupt" and float(z["total_income"]) == 0.0, "empty zero-cash state handled safely")

	var sample: Dictionary = {
		"cash": 50000.0,
		"tax_revenue": 40000.0,
		"trade_revenue": 8000.0,
		"transit_revenue": 2000.0,
		"services_cost": 35000.0,
		"roads_cost": 10000.0,
		"transit_cost": 9000.0,
		"waste_cost": 6000.0,
		"tax_rate_pct": 9.0,
	}
	assert_fn.call(DebtWarning.evaluate(sample) == DebtWarning.evaluate(sample), "identical inputs yield identical report")

	var s12: Dictionary = sample.duplicate()
	s12["cash"] = 100000.0
	var s6: Dictionary = sample.duplicate()
	s6["cash"] = 50000.0
	var s3: Dictionary = sample.duplicate()
	s3["cash"] = 25000.0
	var w12: Dictionary = DebtWarning.evaluate(s12)
	var w6: Dictionary = DebtWarning.evaluate(s6)
	var w3: Dictionary = DebtWarning.evaluate(s3)
	assert_fn.call(str(w12["warning_level"]) == "warn_12m", "10 months runway triggers 12-month warning")
	assert_fn.call(str(w6["warning_level"]) == "warn_6m", "5 months runway triggers 6-month warning")
	assert_fn.call(str(w3["warning_level"]) == "warn_3m", "2.5 months runway triggers 3-month warning")

	var b12: Dictionary = sample.duplicate()
	b12["cash"] = 120000.0
	var b6: Dictionary = sample.duplicate()
	b6["cash"] = 60000.0
	var b3: Dictionary = sample.duplicate()
	b3["cash"] = 30000.0
	assert_fn.call(str(DebtWarning.evaluate(b12)["warning_level"]) == "warn_12m", "exact 12.0 mo triggers warn_12m")
	assert_fn.call(str(DebtWarning.evaluate(b6)["warning_level"]) == "warn_6m", "exact 6.0 mo triggers warn_6m")
	assert_fn.call(str(DebtWarning.evaluate(b3)["warning_level"]) == "warn_3m", "exact 3.0 mo triggers warn_3m")

	var sw: Dictionary = sample.duplicate()
	sw["cash"] = 200000.0
	var watch: Dictionary = DebtWarning.evaluate(sw)
	assert_fn.call(str(watch["warning_level"]) == "watch" and float(watch["runway_months"]) == 20.0, "20 months runway gives watch status")

	var ss: Dictionary = sample.duplicate()
	ss["tax_revenue"] = 70000.0
	var safe: Dictionary = DebtWarning.evaluate(ss)
	assert_fn.call(str(safe["warning_level"]) == "safe" and float(safe["runway_months"]) == DebtWarning.SAFE_RUNWAY_CAP, "surplus returns safe status")
	assert_fn.call(float(safe["net_monthly"]) == 20000.0 and float(safe["cash_end"]) == 70000.0, "surplus math exact")

	var se: Dictionary = sample.duplicate()
	se["tax_revenue"] = 50000.0
	var even: Dictionary = DebtWarning.evaluate(se)
	assert_fn.call(str(even["warning_level"]) == "safe" and float(even["net_monthly"]) == 0.0, "break-even with cash is safe")

	var sb: Dictionary = sample.duplicate()
	sb["cash"] = -15000.0
	var bank: Dictionary = DebtWarning.evaluate(sb)
	assert_fn.call(str(bank["warning_level"]) == "bankrupt" and float(bank["runway_months"]) == 0.0, "negative cash triggers bankrupt")

	var neg: Dictionary = DebtWarning.evaluate({
		"cash": 10000.0,
		"tax_revenue": -5000.0,
		"trade_revenue": -1000.0,
		"services_cost": -2000.0,
		"roads_cost": -1000.0,
	})
	assert_fn.call(float(neg["total_income"]) == 0.0 and float(neg["total_expense"]) == 0.0, "negative revenues and expenses clamped to 0")

	var huge: Dictionary = DebtWarning.evaluate({
		"cash": 500000000.0,
		"tax_revenue": 25000000.0,
		"services_cost": 40000000.0,
		"roads_cost": 5000000.0,
	})
	assert_fn.call(float(huge["net_monthly"]) == -20000000.0 and str(huge["warning_level"]) == "watch", "huge city budget handled cleanly")

	assert_fn.call(str(w6["biggest_expense"]["category"]) == "services" and float(w6["biggest_expense"]["amount"]) == 35000.0, "biggest expense identified correctly")

	var levs: Array = w6["ranked_levers"]
	assert_fn.call(levs.size() == 3 and float(levs[0]["monthly_gain"]) >= float(levs[1]["monthly_gain"]) and float(levs[1]["monthly_gain"]) >= float(levs[2]["monthly_gain"]), "top 3 levers sorted descending")

	assert_fn.call(str(w6["plain_report"]).contains("6 MONTHS LEFT") and str(w6["plain_report"]).contains("Best move:"), "6m plain report is clear and actionable")
	assert_fn.call(str(w3["plain_report"]).contains("3 MONTHS LEFT"), "3m plain report is urgent and clear")
	assert_fn.call(str(w12["plain_report"]).contains("12 MONTHS LEFT"), "12m plain report gives heads up")
	assert_fn.call(str(safe["plain_report"]).contains("HEALTHY BUDGET"), "healthy budget plain report positive")

	var debt_case: Dictionary = DebtWarning.evaluate({
		"cash": 10000.0,
		"tax_revenue": 5000.0,
		"debt_interest": 25000.0,
		"loan_balance": 5000000.0,
		"tax_rate_pct": 19.0,
	})
	assert_fn.call(str(debt_case["best_help"]).to_lower().contains("pay down"), "heavy loan interest makes loan payoff top lever")

	var has_tax_hike: bool = false
	for lv: Dictionary in debt_case["ranked_levers"]:
		if str(lv["id"]) == "raise_tax_1pct":
			has_tax_hike = true
	assert_fn.call(not has_tax_hike, "already-high tax suppresses tax hike advice")

	var zero_rev: Dictionary = DebtWarning.evaluate({"cash": 5000.0, "services_cost": 5000.0})
	assert_fn.call(str(zero_rev["ranked_levers"][0]["id"]) == "trim_services", "zero revenue suggests trimming services")

	var huge_neg: Dictionary = DebtWarning.evaluate({"cash": -9000000000000000.0, "services_cost": 1000.0})
	assert_fn.call(float(huge_neg["cash_start"]) == -DebtWarning.MAX_CASH_ABS, "extreme negative cash clamped safely")
