class_name TestCityHall
extends RefCounted
## The City Hall screen must show real numbers and its controls must change the real city.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = ShowcaseBuilder.build_showcase_world()
	var panel: BudgetPanel = BudgetPanel.new()
	panel.setup(w)
	panel.toggle_visible()
	assert_fn.call(panel.is_open(), "City Hall opens")
	assert_fn.call(panel._result.text.ends_with(UiTheme.number(absi(w.budget.last_net))), "City Hall opens with last month's result in big letters")
	var sum: int = 0
	for bar_v: Variant in panel._amount_bars.values():
		sum += (bar_v as BudgetPanel.AmountBar).amount
	assert_fn.call(sum == w.budget.last_net, "The amounts under the result add up to it")
	assert_fn.call(panel._dept_rows.size() == BudgetSystem.DEPARTMENTS.size(), "Every department has a funding slider")
	var scheduled_cost: int = 0
	for department: String in BudgetSystem.DEPARTMENTS:
		scheduled_cost += w.budget.department_cost(w, department)
	assert_fn.call((panel._section_answers[1] as Label).text == UiTheme.money(scheduled_cost), "Services shows the real monthly funding total")
	assert_fn.call((panel._section_answers[4] as Label).text == UiTheme.number(w.neighbours.connected.size()), "Neighbours shows road connections to other cities")
	assert_fn.call(panel._pages[4].is_ancestor_of(panel._section_answers[4] as Label), "Refreshing deals keeps the Neighbours summary on its page")
	assert_fn.call((panel._section_answers[8] as Label).text == UiTheme.number(w.housing.homeless), "Homes shows the number of people without a home")

	# A slider announces a new value at the end of the frame, so the test announces it by hand.
	(panel._dept_rows["police"]["slider"] as HSlider).value_changed.emit(70.0)
	assert_fn.call(absf(w.budget.get_funding("police") - 0.7) < 0.001, "Moving a funding slider changes the department's funding")
	(panel._dept_rows["police"]["slider"] as HSlider).value_changed.emit(100.0)

	var funds_before: int = w.funds
	var loans_before: int = w.budget.loans.size()
	w.command_bus.take_loan(BudgetSystem.LOAN_SIZES[0])
	panel.refresh()
	assert_fn.call(w.budget.loans.size() == loans_before + 1 and w.funds == funds_before + BudgetSystem.LOAN_SIZES[0], "A loan adds its money at once and is listed")
	var loan_text: String = ""
	for c: Node in panel._loan_box.get_children():
		if c is Label:
			loan_text += (c as Label).text
	assert_fn.call(loan_text.contains("months"), "The loan list shows what is still owed")

	var rule: Dictionary = w.policies.defs[0]
	w.command_bus.set_policy(str(rule["id"]), true)
	panel.refresh()
	assert_fn.call(panel._rules_summary.text.begins_with("1 rules on") or panel._rules_summary.text.begins_with("1 rule"), "Switching a rule on shows in the rules summary")
	assert_fn.call((panel._section_answers[3] as Label).text == "1", "City rules leads with the number of active rules")
	w.command_bus.set_policy(str(rule["id"]), false)

	assert_fn.call(panel._forecast.values.size() == 12, "The forecast chart has twelve months")
	assert_fn.call(BudgetPanel._funding_note("police", 0.5).begins_with("Deep cut") and BudgetPanel._funding_note("police", 1.0) == "Normal.", "Funding levels are explained in words")
	panel.open_tab(2)
	assert_fn.call(panel._pages[2].visible and not panel._pages[0].visible, "Tabs switch pages")
	var reachable: Array[int] = []
	for button: Button in panel._tab_buttons:
		button.pressed.emit()
		for item: int in range(panel._section_pages.item_count):
			var page: int = panel._section_pages.get_item_id(item)
			panel._section_pages.item_selected.emit(item)
			if panel._pages[page].visible and page not in reachable:
				reachable.append(page)
	assert_fn.call(panel._tab_buttons.size() == 6 and reachable.size() == BudgetPanel.TABS.size(), "All City Hall pages remain reachable through six sections")
	panel.open_tab(0)
	var cat: int = Zones.Category.RESIDENTIAL
	var taxes: Dictionary = panel._tax_totals[0]
	(taxes["slider"] as HSlider).value_changed.emit(8.0)
	assert_fn.call(w.demand_model.get_tax_rate(cat, 1) == 8.0 and w.demand_model.get_tax_rate(cat, 2) == 8.0 and w.demand_model.get_tax_rate(cat, 3) == 8.0, "The Homes slider sets the rate for every wealth level")
	(panel._sliders[[cat, 1]] as HSlider).value_changed.emit(7.0)
	assert_fn.call((taxes["rate"] as Label).text == "Mixed" and w.demand_model.get_tax_rate(cat, 2) == 8.0, "A wealth-specific rate leaves the others alone and shows Mixed")
	var loan_description: Node = panel._loan_box.get_child(0)
	panel.toggle_visible()
	assert_fn.call(not panel.is_open() and panel._loan_box.get_child(0) == loan_description, "Closing City Hall from its toggle leaves its lists alone")
	panel.toggle_visible()
	assert_fn.call(panel.is_open() and panel._loan_box.get_child(0) != loan_description, "Opening City Hall refreshes its lists")
	panel.free()
