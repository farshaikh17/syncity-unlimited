class_name TestMonthlyReport
extends RefCounted
## Tests for sim/monthly_report.gd and extended sim/city_history.gd:
## deltas (what changed), causal explanations (why), prioritised actions
## (what the player can do), save/load persistence, and legacy save safety.

static func run(assert_fn: Callable) -> void:
	_test_first_and_second_month_deltas(assert_fn)
	_test_deficit_and_decline_reasons_and_actions(assert_fn)
	_test_save_load_and_legacy_save(assert_fn)


static func _test_first_and_second_month_deltas(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.month_count = 1
	world.demand_model.pop_total = 200
	world.funds = 50000
	world.budget.last_net = 1500
	world.budget.last_tax_income = 3000
	world.budget.last_service_upkeep = 1500
	world.history.record(world)

	var r1: Dictionary = world.history.latest_monthly_report()
	assert_fn.call(not r1.is_empty(), "Job24: first month generates a monthly report")
	assert_fn.call(int(r1["month"]) == 1, "Job24: report records month 1")
	assert_fn.call(bool(r1["has_previous_month"]) == false, "Job24: month 1 does not invent previous-month deltas")
	assert_fn.call((r1["changes"] as Array).size() == MonthlyReport.REPORT_METRICS.size(), "Job24: report includes all tracked metrics")

	# Second month with growth and surplus.
	world.month_count = 2
	world.demand_model.pop_total = 260
	world.funds = 52000
	world.budget.last_net = 2000
	world.history.record(world)

	var r2: Dictionary = world.history.latest_monthly_report()
	assert_fn.call(bool(r2["has_previous_month"]) == true, "Job24: month 2 computes deltas against month 1")
	assert_fn.call(str(r2["mood"]) == "good", "Job24: strong growth with surplus reports mood 'good'")

	var pop_row: Dictionary = {}
	for row_v: Variant in (r2["changes"] as Array):
		var row: Dictionary = row_v as Dictionary
		if str(row["key"]) == "population":
			pop_row = row
			break
	assert_fn.call(is_equal_approx(float(pop_row.get("delta", 0.0)), 60.0), "Job24: population delta is +60")
	assert_fn.call(str(pop_row.get("direction", "")) == "up", "Job24: population direction is 'up'")
	assert_fn.call(str(pop_row.get("sentiment", "")) == "good", "Job24: population growth sentiment is 'good'")


static func _test_deficit_and_decline_reasons_and_actions(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(77, 32, 32)
	world.month_count = 1
	world.demand_model.pop_total = 400
	world.funds = 4000
	world.budget.last_net = 200
	world.history.record(world)

	# Month 2: deficit, population drop, high crime.
	world.month_count = 2
	world.demand_model.pop_total = 350
	world.funds = 2000
	world.budget.last_net = -1000
	world.budget.last_tax_income = 800
	world.budget.last_service_upkeep = 1800
	world.civics.avg_crime = 45.0
	world.history.record(world)

	var r: Dictionary = world.history.latest_monthly_report()
	assert_fn.call(str(r["mood"]) == "warning", "Job24: deficit and crime drop trigger warning mood")
	assert_fn.call((r["reasons"] as Array).size() >= 2, "Job24: multiple causes explained in reasons")
	assert_fn.call((r["actions"] as Array).size() >= 2, "Job24: concrete actions suggested for the player")
	assert_fn.call((r["actions"] as Array).size() <= MonthlyReport.MAX_ACTIONS, "Job24: actions capped at MAX_ACTIONS")
	var top_action: Dictionary = (r["actions"] as Array)[0] as Dictionary
	assert_fn.call(str(top_action["id"]) == "close_deficit", "Job24: cash runway deficit is prioritized first")
	assert_fn.call(not str(top_action["action"]).is_empty(), "Job24: top action includes clear player guidance")


static func _test_save_load_and_legacy_save(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(55, 32, 32)
	world.month_count = 1
	world.demand_model.pop_total = 150
	world.history.record(world)

	var saved: Dictionary = SaveLoad.save_to_dict(world)
	var loaded: SimWorld = SaveLoad.load_from_dict(saved)
	assert_fn.call(loaded.history.monthly_reports.size() == 1, "Job24: monthly_reports survive save/load")
	assert_fn.call(int(loaded.history.latest_monthly_report().get("month", -1)) == 1, "Job24: latest_monthly_report preserved after load")

	# Legacy save without monthly_reports key in runtime["history"].
	var legacy: Dictionary = saved.duplicate(true)
	var hist_dict: Dictionary = legacy["runtime"]["history"] as Dictionary
	hist_dict.erase("monthly_reports")
	legacy["runtime"]["history"] = hist_dict

	var old_city: SimWorld = SaveLoad.load_from_dict(legacy)
	assert_fn.call(old_city.history.monthly_reports.is_empty(), "Job24: legacy save loads cleanly with empty monthly_reports")
	old_city.month_count = 2
	old_city.history.record(old_city)
	assert_fn.call(old_city.history.monthly_reports.size() == 1, "Job24: legacy city begins recording monthly reports on next month")
