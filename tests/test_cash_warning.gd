extends RefCounted

static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(42, 32, 32)
	var b: BudgetSystem = w.budget
	w.funds = 12000
	b.last_net = -1000
	check.call(b.cash_months(w) == 12 and CashWarning.describe(w)["level"] == 1, "Exactly twelve months left warns, with actual forecast")
	var notice: Notices = Notices.new()
	notice.setup(w)
	check.call(notice._show_cash_if_due() and b.cash_warning_seen_level == 1 and notice._box.get_child_count() == 1, "First runway warning shows once")
	check.call(not notice._show_cash_if_due(), "Same risk does not repeat")
	notice._on_month(100, 0)
	check.call(notice._box.get_child_count() == 1, "Ordinary notice cooldown cannot repeat a cash warning")
	w.funds = 6000
	check.call(notice._show_cash_if_due() and b.cash_warning_seen_level == 2 and notice._box.get_child_count() == 1, "Six month warning replaces the previous cash card")
	w.funds = 3000
	check.call(notice._show_cash_if_due() and b.cash_warning_seen_level == 3, "Three month warning escalates")
	w.funds = 1000
	check.call(notice._show_cash_if_due() and b.cash_warning_seen_level == 4, "One month warning escalates")
	w.funds = 0
	check.call(notice._show_cash_if_due() and b.cash_warning_seen_level == 5, "Zero funds warns once")
	w.funds = 15000
	check.call(CashWarning.describe(w).is_empty(), "Cash beyond twelve months does not warn")
	w.funds = 3000
	check.call(not notice._show_cash_if_due(), "Recovery does not reset a level already shown")
	var restored: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(restored.budget.cash_warning_seen_level == 5 and restored.budget.cash_months(restored) == 3, "Seen levels and real forecast survive save/load")
	var new_notice: Notices = Notices.new()
	new_notice.setup(restored)
	check.call(not new_notice._show_cash_if_due(), "Reopening a city cannot repeat its warning")
	var panel: BudgetPanel = BudgetPanel.new()
	panel.setup(restored)
	panel.open_tab(0)
	check.call(panel._cash_warning.visible and panel._cash_warning.text.contains("3 months") and panel._cash_warning.text.contains("3."), "City Hall Money keeps the runway and three actions visible")
	restored.funds = 15000
	panel.refresh()
	check.call(not panel._cash_warning.visible, "Recovered treasury clears persistent warning")
	w.cheats.unlimited_money = true
	check.call(b.cash_months(w) < 0 and CashWarning.describe(w).is_empty(), "Unlimited money cannot produce a false cash warning")
	w.cheats.unlimited_money = false
	b.last_net = -1000
	b.last_loan_cost = 1000
	b.loans.clear()
	w.funds = 1000
	check.call(b.cash_months(w) < 0, "Already-expired loan is not incorrectly forecast as ongoing expense")
	b.last_net = 0
	b.last_loan_cost = 0
	b.loans = [{"monthly": 250, "months_left": 2}] as Array[Dictionary]
	w.funds = 600
	check.call(b.forecast(w, 3) == PackedInt32Array([350, 100, 100]) and b.cash_months(w) < 0, "New loan payments are forecast and stop exactly at maturity")
	b.loans.clear()
	b.last_net = -1000
	w.funds = 2000
	w.policies.active.append("neighbourhood_watch")
	b.last_tax_by_cat = [100, 250, 10]
	var warning: Dictionary = CashWarning.describe(w)
	var actions: Array[String] = warning["actions"]
	check.call(actions.size() == 3 and actions[0].contains("Neighbourhood Watch") and actions[0].contains(UiTheme.money(PolicySystem.monthly_cost_of(w.policies.get_def("neighbourhood_watch"), w.demand_model.pop_total))), "Cost advice shows the actual active policy price")
	check.call(actions[1].contains("shop") and actions[1].contains(UiTheme.money(250)), "Revenue advice names the actual largest tax receipt")
	check.call(actions[2].contains(UiTheme.money(BudgetSystem.loan_monthly(BudgetSystem.LOAN_SIZES[0], b.next_interest()))), "Short runway shows real available loan repayment")
	w.policies.active.clear()
	w.terrain.heights.fill(12.0)
	w.funds = 50000
	w.command_bus.place_service(Vector2i(5,5), "wind_turbine")
	b.set_funding("power", 1.2)
	var saving: int = b.department_cost(w, "power") - b.department_cost(w, "power", 1.1)
	check.call(saving > 0 and CashWarning.best_actions(w, 2)[0].contains(UiTheme.money(saving)), "Funding remedy uses the real department cost at the proposed level")
	b.bankruptcy_triggered = true
	check.call(not CashWarning.best_actions(w, 2)[2].contains("loan"), "Unavailable loans are not recommended")
	var old: Dictionary = SaveLoad.save_to_dict(w)
	old["runtime"]["budget"].erase("cash_warning_seen_level")
	var old_city: SimWorld = SaveLoad.load_from_dict(old)
	check.call(old_city.budget.cash_warning_seen_level == 0, "Old saves without the new field still load")
	notice.free()
	new_notice.free()
	panel.free()
