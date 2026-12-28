extends RefCounted
## Checks written by Gemini for sim/adviser_todo.gd.


static func run(assert_fn: Callable) -> void:
	var z: Dictionary = AdviserTodo.pick_monthly_messages({}, [])
	assert_fn.call(int(z["message_count"]) == 1 and str(z["messages"][0]["id"]) == "budget_bankrupt", "zero-cash empty city flags bankrupt")
	assert_fn.call(str(z["praise"]) == "", "empty city does not earn fake praise")

	var crisis: Dictionary = {
		"cash": 20000.0,
		"net_monthly": -10000.0,
		"runway_months": 2.0,
		"active_fires": 3,
		"uncollected_waste_tpd": 15.0,
		"power_water_shortage_pct": 25.0,
		"crime_rate": 60.0,
		"police_cover": 80.0,
		"max_congestion": 1.4,
		"worst_road": "Harbor Bridge",
		"school_coverage": 20.0,
		"population": 12000,
		"trade_loss_monthly": 15000.0,
		"pollution": 75.0,
		"unemployment_pct": 28.0,
		"happiness": 32.0,
	}
	var a: Dictionary = AdviserTodo.pick_monthly_messages(crisis, [])
	var b: Dictionary = AdviserTodo.pick_monthly_messages(crisis, [])
	assert_fn.call(a == b, "identical inputs produce identical adviser output")
	assert_fn.call(int(a["message_count"]) == 3 and a["messages"].size() == 3, "strictly capped at 3 messages")
	assert_fn.call(int(a["messages"][0]["priority"]) >= int(a["messages"][1]["priority"]) and int(a["messages"][1]["priority"]) >= int(a["messages"][2]["priority"]), "messages sorted most urgent first")
	assert_fn.call(str(a["messages"][0]["id"]) == "budget_3m", "3-month runway is #1 urgent message")
	assert_fn.call(str(a["messages"][1]["id"]) == "fire_active", "active fires is #2 urgent message")

	var skip1: Dictionary = AdviserTodo.pick_monthly_messages(crisis, ["budget_3m", "fire_active"])
	var has_b3: bool = false
	var has_fa: bool = false
	for m: Dictionary in skip1["messages"]:
		if str(m["id"]) == "budget_3m":
			has_b3 = true
		if str(m["id"]) == "fire_active":
			has_fa = true
	assert_fn.call(not has_b3 and not has_fa, "closed messages never repeat")
	assert_fn.call(str(skip1["messages"][0]["id"]) == "waste_overflow", "next most urgent message promoted to top")

	var all_ids: Array[String] = [
		"budget_bankrupt", "budget_3m", "budget_6m", "budget_12m",
		"fire_active", "waste_overflow", "utility_shortage",
		"crime_structural", "crime_high", "traffic_jam",
		"school_low", "trade_loss", "pollution_high", "jobs_shortage",
	]
	var none_left: Dictionary = AdviserTodo.pick_monthly_messages(crisis, all_ids)
	assert_fn.call(int(none_left["message_count"]) == 0, "closing all messages returns 0 messages")

	var neg: Dictionary = AdviserTodo.pick_monthly_messages({
		"cash": 50000.0,
		"net_monthly": 5000.0,
		"runway_months": -5.0,
		"active_fires": -2,
		"uncollected_waste_tpd": -10.0,
		"power_water_shortage_pct": -50.0,
		"crime_rate": -20.0,
		"max_congestion": -1.0,
		"school_coverage": -10.0,
		"population": -500,
		"trade_loss_monthly": -9999.0,
		"pollution": -10.0,
		"unemployment_pct": -5.0,
		"happiness": -40.0,
	}, [])
	assert_fn.call(int(neg["message_count"]) == 0, "negative problem values produce no false alarms")

	var huge: Dictionary = AdviserTodo.pick_monthly_messages({
		"cash": 100000000.0,
		"net_monthly": 5000000.0,
		"population": 250000,
		"trade_loss_monthly": 999999999.0,
		"max_congestion": 99.0,
		"worst_road": "Ring Expressway",
		"school_coverage": 92.0,
		"crime_rate": 8.0,
		"happiness": 88.0,
	}, [])
	assert_fn.call(int(huge["message_count"]) == 2 and str(huge["praise"]) != "", "huge healthy city flags real issues and earns praise")

	var sc: Dictionary = AdviserTodo.pick_monthly_messages({"cash": 100000.0, "net_monthly": 1000.0, "crime_rate": 55.0, "police_cover": 85.0}, [])
	assert_fn.call(str(sc["messages"][0]["id"]) == "crime_structural", "high-police high-crime triggers structural advice")

	var lc: Dictionary = AdviserTodo.pick_monthly_messages({"cash": 100000.0, "net_monthly": 1000.0, "crime_rate": 55.0, "police_cover": 30.0}, [])
	assert_fn.call(str(lc["messages"][0]["id"]) == "crime_high", "low-police high-crime triggers patrol+root advice")

	var b_bank: Dictionary = AdviserTodo.pick_monthly_messages({"cash": -100.0, "net_monthly": -50.0}, [])
	var b_6m: Dictionary = AdviserTodo.pick_monthly_messages({"cash": 50000.0, "net_monthly": -10000.0, "runway_months": 5.0}, [])
	var b_12m: Dictionary = AdviserTodo.pick_monthly_messages({"cash": 100000.0, "net_monthly": -10000.0, "runway_months": 10.0}, [])
	assert_fn.call(str(b_bank["messages"][0]["id"]) == "budget_bankrupt", "negative cash triggers budget_bankrupt")
	assert_fn.call(str(b_6m["messages"][0]["id"]) == "budget_6m", "5 mo runway triggers budget_6m")
	assert_fn.call(str(b_12m["messages"][0]["id"]) == "budget_12m", "10 mo runway triggers budget_12m")

	var p_happy: Dictionary = AdviserTodo.pick_monthly_messages({"cash": 50000.0, "net_monthly": 2000.0, "population": 2000, "happiness": 86.0}, [])
	var p_surp: Dictionary = AdviserTodo.pick_monthly_messages({"cash": 50000.0, "net_monthly": 25000.0, "population": 2000, "happiness": 60.0}, [])
	var p_sch: Dictionary = AdviserTodo.pick_monthly_messages({"cash": 50000.0, "net_monthly": 1000.0, "population": 2000, "school_coverage": 90.0, "happiness": 60.0, "crime_rate": 30.0}, [])
	var p_crm: Dictionary = AdviserTodo.pick_monthly_messages({"cash": 50000.0, "net_monthly": 1000.0, "population": 2000, "school_coverage": 50.0, "happiness": 60.0, "crime_rate": 10.0}, [])
	var p_none: Dictionary = AdviserTodo.pick_monthly_messages({"cash": 50000.0, "net_monthly": -1000.0, "runway_months": 50.0, "population": 2000, "school_coverage": 40.0, "happiness": 50.0, "crime_rate": 30.0, "max_congestion": 0.8}, [])
	assert_fn.call(str(p_happy["praise"]).contains("happiness"), "high happiness earns praise")
	assert_fn.call(str(p_surp["praise"]).contains("surplus"), "healthy surplus earns praise")
	assert_fn.call(str(p_sch["praise"]).contains("schools"), "strong schools earn praise")
	assert_fn.call(str(p_crm["praise"]).contains("crime low"), "low crime earns praise")
	assert_fn.call(str(p_none["praise"]) == "", "mediocre city gets no fake praise")

	var tr_check: Dictionary = AdviserTodo.pick_monthly_messages(crisis, ["budget_3m", "fire_active", "waste_overflow", "utility_shortage", "crime_structural"])
	assert_fn.call(str(tr_check["messages"][0]["message"]).contains("Harbor Bridge"), "worst road named in traffic message")

	var tiny: Dictionary = AdviserTodo.pick_monthly_messages({"cash": 50000.0, "net_monthly": 1000.0, "population": 300, "school_coverage": 0.0}, [])
	assert_fn.call(int(tiny["message_count"]) == 0, "school warning waits until 500 people")

	var at500: Dictionary = AdviserTodo.pick_monthly_messages({"cash": 50000.0, "net_monthly": 1000.0, "population": 520, "school_coverage": 0.0}, [])
	assert_fn.call(int(at500["message_count"]) == 1 and str(at500["messages"][0]["id"]) == "school_low", "school warning fires at 520 people")
