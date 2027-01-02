class_name BudgetPanel
extends CanvasLayer
## City Hall: the money page (income, costs, taxes, a twelve month forecast), funding for each department,
## loans, city rules and deals with the neighbouring cities.

const CATEGORIES: Array[Dictionary] = [
	{"cat": Zones.Category.RESIDENTIAL, "label": "Homes"},
	{"cat": Zones.Category.COMMERCIAL, "label": "Shops"},
	{"cat": Zones.Category.INDUSTRIAL, "label": "Industry"},
]
## How wide a page is, without its scroll bar.
const PAGE_WIDTH: float = 620.0
const WEALTH: Array[String] = ["Poor (low income)", "Middle income", "Rich (high income)"]
const TABS: Array[String] = ["Money", "Departments", "Loans", "Policies", "Neighbours", "Specialities", "Sights", "Land", "Homes", "Projects", "Goals", "Areas", "Events"]
const SECTIONS: Array[Dictionary] = [
	{"name": "Money", "icon": "graphs", "pages": [0, 2]},
	{"name": "Services", "icon": "services", "pages": [1]},
	{"name": "Policies", "icon": "hall", "pages": [3]},
	{"name": "Neighbours", "icon": "world", "pages": [4]},
	{"name": "Homes and land", "icon": "homes", "pages": [8, 7, 11]},
	{"name": "Projects and goals", "icon": "rewards", "pages": [9, 10, 5, 6, 12]},
]
const DEPARTMENT_LABELS: Dictionary = {
	"roads": "Roads", "power": "Power", "water": "Water", "police": "Police", "fire": "Fire brigade",
	"health": "Health", "education": "Schools", "park": "Parks", "garbage": "Garbage collection", "transit": "Public transport",
}

## The player wants the strip of land on this side of the map.
signal land_requested(side: String)
## The player wants to see this place.
signal place_requested(tile: Vector2i)

var _homes_box: VBoxContainer
var _projects_box: VBoxContainer
var _goals_box: VBoxContainer
var _areas_box: VBoxContainer
var _events_box: VBoxContainer

var _land_box: VBoxContainer
var _sim_world: SimWorld
var _panel: PanelContainer
var _amounts: Dictionary = {} # row name -> Label
var _sliders: Dictionary = {} # [category, tier] -> HSlider
var _percents: Dictionary = {} # [category, tier] -> Label
var _tab_buttons: Array[Button] = []
var _section_pages: OptionButton
var _scroll: ScrollContainer
var _hall_title: Label
var _close_icon: ToolIcon
var _money_labels: Array[Label] = []
var _muted_money_labels: Array[Label] = []
var _tax_card: PanelContainer
var _tax_group: OptionButton
var _tax_scope: Label
var _tax_totals: Array[Dictionary] = []
var _wealth_controls: Array[VBoxContainer] = []
var _income_rows: VBoxContainer
var _cost_rows: VBoxContainer
var _money_rows: Dictionary = {}
var _zero_income: Label
var _zero_cost: Label
var _result_caption: Label
var _pages: Array[VBoxContainer] = []
var _tab: int = 0
var _forecast: ForecastChart
var _forecast_note: Label
var _cash_warning: Label
var _result: Label
var _result_note: Label
var _page_title: Label
var _amount_bars: Dictionary = {} # row name -> AmountBar
var _tax_income_labels: Array[Label] = []
var _utility_box: VBoxContainer
var _dept_rows: Dictionary = {} # department -> {"slider", "cost", "pct"}
var _loan_box: VBoxContainer
var _response_box: VBoxContainer
var _rules_box: VBoxContainer
var _deals_box: VBoxContainer
var _rules_summary: Label
var _stamp_slider: HSlider
var _stamp_amount: Label
var _stamp_receipts: Label
var _stamp_dragging: bool = false
var _policy_group: String = ""
var _specialities: SpecialityPage
var _farm_box: VBoxContainer
var _sights: SightsPage


func setup(p_world: SimWorld) -> void:
	_sim_world = p_world
	_build_ui()
	_panel.visible = false
	_sim_world.month_passed.connect(func(_m: int, _t: int) -> void:
		if _panel.visible:
			refresh())
	_sim_world.rules_changed.connect(func() -> void:
		if _panel.visible:
			refresh())


func toggle_visible() -> void:
	if _panel != null:
		_panel.visible = not _panel.visible
		if _panel.visible:
			refresh()


func is_open() -> bool:
	return _panel != null and _panel.visible


func open_tab(index: int) -> void:
	_select_tab(index)
	if _panel != null and not _panel.visible:
		toggle_visible()


func refresh() -> void:
	if _sim_world == null or _panel == null:
		return
	var b: BudgetSystem = _sim_world.budget
	_set_amount("Taxes", b.last_tax_income)
	_set_amount("Stamp duty", b.last_stamp_duty)
	_set_amount("Running costs of departments", -(b.last_road_upkeep + b.last_utility_upkeep + b.last_service_upkeep))
	_set_amount("Road repairs", -b.last_repair_cost)
	_set_amount("City staff", -b.last_staff_cost)
	_set_amount("City rules", -b.last_policy_cost)
	_set_amount("Heritage buildings", -b.last_heritage_cost)
	_set_amount("Loan repayments", -b.last_loan_cost)
	_set_amount("Deals with neighbours", b.last_deal_net)
	_set_amount("Mega projects", b.last_project_income)
	_set_amount("Loans and shares", b.last_lending_income)
	_set_amount("Mines, factories and fuel", b.last_resource_net)
	_set_amount("Buses, trams and trains", b.last_transit_income)
	_set_amount("Highway tolls", b.last_toll_income)
	_set_amount("Specialities", b.last_special_income)
	_show_result(b.last_net)
	for i: int in range(3):
		_tax_income_labels[i].text = "All incomes last month: " + UiTheme.money(b.last_tax_by_cat[i])
	for key_v: Variant in _sliders.keys():
		var pair: Array = key_v as Array
		var rate: float = _sim_world.demand_model.get_tax_rate(int(pair[0]), int(pair[1]))
		(_sliders[key_v] as HSlider).set_value_no_signal(rate)
		(_percents[key_v] as Label).text = "%d%%" % int(rate)
	_refresh_tax_totals()
	var cash: Dictionary = CashWarning.describe(_sim_world)
	_cash_warning.visible = not cash.is_empty()
	if _cash_warning.visible:
		_cash_warning.text = str(cash["title"]) + "\n" + str(cash["text"])
	_forecast.values = b.forecast(_sim_world, 12)
	_forecast.queue_redraw()
	if not _forecast.values.is_empty():
		_forecast_note.text = "Projected balance in a year: %s" % UiTheme.money(_forecast.values[_forecast.values.size() - 1])
	_refresh_departments()
	_refresh_loans()
	_refresh_response()
	_refresh_rules()
	_refresh_deals()
	_refresh_land()
	_refresh_homes()
	_refresh_education()
	_refresh_projects()
	_refresh_goals()
	_refresh_events()
	_refresh_areas()
	_specialities.refresh(_sim_world)
	_refresh_farm()
	_sights.refresh(_sim_world)


func _set_amount(row: String, amount: int) -> void:
	var lbl: Label = _amounts[row] as Label
	lbl.text = ("+" if amount > 0 else "") + UiTheme.money(amount)
	lbl.add_theme_color_override("font_color", UiTheme.GOOD if amount > 0 else (UiTheme.BAD if amount < 0 else UiTheme.MUTED))
	(_amount_bars[row] as AmountBar).amount = amount


## The big number, the sentence under it, and bars that can be compared with each other.
func _show_result(net: int) -> void:
	_result_caption.text = "Last month you earned" if net > 0 else ("Last month you lost" if net < 0 else "Last month you broke even")
	_result.text = ("+" if net > 0 else "") + UiTheme.money(net)
	_result.add_theme_color_override("font_color", UiTheme.GOOD if net >= 0 else UiTheme.BAD)
	var came_in: int = 0
	var went_out: int = 0
	var most: int = 1
	for bar_v: Variant in _amount_bars.values():
		var amount: int = (bar_v as AmountBar).amount
		came_in += maxi(0, amount)
		went_out += maxi(0, -amount)
		most = maxi(most, absi(amount))
	_result_note.text = "%s came in and %s went out." % [UiTheme.money(came_in), UiTheme.money(went_out)]
	var zero_income: int = 0
	var zero_cost: int = 0
	for row_name: String in _amount_bars:
		var bar: AmountBar = _amount_bars[row_name] as AmountBar
		var row: VBoxContainer = _money_rows[row_name] as VBoxContainer
		var income: bool = bar.amount > 0 or (bar.amount == 0 and bool(row.get_meta("income")))
		var column: VBoxContainer = _income_rows if income else _cost_rows
		if row.get_parent() != column:
			row.reparent(column)
		row.visible = bar.amount != 0
		if not row.visible:
			if income:
				zero_income += 1
			else:
				zero_cost += 1
		bar.most = most
		bar.queue_redraw()
	_zero_income.text = "%d sources brought in nothing" % zero_income
	_zero_cost.text = "%d cost categories had no spending" % zero_cost
	_zero_income.visible = zero_income > 0
	_zero_cost.visible = zero_cost > 0
	_income_rows.move_child(_zero_income, -1)
	_cost_rows.move_child(_zero_cost, -1)


# ------------------------------------------------------------------ departments

func _refresh_utility_report() -> void:
	for c: Node in _utility_box.get_children():
		_utility_box.remove_child(c)
		c.queue_free()
	var rep: Dictionary = UtilityReport.describe(_sim_world)
	_utility_box.add_child(UiTheme.label("Power, water, sewage and air", UiTheme.FONT_EMPHASIS, UiTheme.GOOD if bool(rep["ok"]) else UiTheme.BAD))
	for row_v: Variant in rep["rows"]:
		var r: Dictionary = row_v as Dictionary
		var line: String = "%s: OK" % r["label"]
		if str(r["id"]) in ["power", "water", "sewage"] and (int(r["supply"]) > 0 or int(r["use"]) > 0):
			line = "%s: %d made, %d used" % [r["label"], int(r["supply"]), int(r["use"])] if str(r["id"]) != "sewage" else "%s: %d treated, %d made" % [r["label"], int(r["supply"]), int(r["use"])]
		if bool(r["short"]):
			line = "%s: SHORT. %s" % [r["label"], " ".join(PackedStringArray(r["reasons"]))]
		_utility_box.add_child(_wrapped(line, UiTheme.BAD if bool(r["short"]) else UiTheme.MUTED))
		if bool(r["short"]) and not str(r["fix"]).is_empty():
			_utility_box.add_child(_wrapped("What to do: " + str(r["fix"]), UiTheme.WARN))
	_utility_box.add_child(HSeparator.new())


func _refresh_response() -> void:
	for c: Node in _response_box.get_children():
		_response_box.remove_child(c)
		c.queue_free()
	_response_box.add_child(UiTheme.label("How fast help arrives", UiTheme.FONT_EMPHASIS))
	for row_v: Variant in ResponseReport.describe(_sim_world)["rows"]:
		var r: Dictionary = row_v as Dictionary
		var line: String = "%s: %d station%s, homes wait %.1f minutes on average (%.1f on empty roads)." % [r["label"], int(r["stations"]), "" if int(r["stations"]) == 1 else "s", float(r["average_minutes"]), float(r["free_flow_minutes"])]
		if int(r["stations"]) == 0:
			line = "%s: no station." % r["label"]
		_response_box.add_child(_wrapped(line + " " + " ".join(PackedStringArray(r["reasons"])), UiTheme.BAD if not (r["reasons"] as Array).is_empty() else UiTheme.MUTED))
		if not str(r["fix"]).is_empty():
			_response_box.add_child(_wrapped("What to do: " + str(r["fix"]), UiTheme.WARN))
	var recent: Array[Dictionary] = _sim_world.fires.incidents
	for k: int in range(recent.size() - 1, maxi(-1, recent.size() - 4), -1):
		var inc: Dictionary = recent[k]
		var result: String = "burnt down" if str(inc["outcome"]) == "lost" else ("saved, late, repairs %s" % UiTheme.money(int(inc["bill"])) if int(inc["bill"]) > 0 else "saved")
		_response_box.add_child(_wrapped("Fire, %s: %s. %s" % [inc["name"], result, inc["why"]], UiTheme.MUTED))
	var crashes: Array[Dictionary] = _sim_world.road_wear.incidents
	for k: int in range(crashes.size() - 1, maxi(-1, crashes.size() - 4), -1):
		var c: Dictionary = crashes[k]
		_response_box.add_child(_wrapped("Road accident at %s: blocked %d days. %s" % [c["tile"], int(c["days"]), c["why"]], UiTheme.MUTED))


func _refresh_departments() -> void:
	_refresh_utility_report()
	var b: BudgetSystem = _sim_world.budget
	for d: String in BudgetSystem.DEPARTMENTS:
		var row: Dictionary = _dept_rows[d] as Dictionary
		var level: float = b.get_funding(d)
		(row["slider"] as HSlider).set_value_no_signal(level * 100.0)
		(row["pct"] as Label).text = "%d%%" % roundi(level * 100.0)
		(row["cost"] as Label).text = UiTheme.money(int(b.last_department_cost.get(d, b.department_cost(_sim_world, d)))) + " a month"
		_show_note(row["note"] as Label, d, level)


## What a funding level really does, in words.
static func _funding_note(department: String, level: float) -> String:
	if level >= 1.1:
		return "Extra funding: works a little better than normal."
	if level >= 0.95:
		return "Normal."
	if level >= 0.7:
		return "Cut: buildings reach less far and work slower."
	return "Deep cut: expect real problems in this department."


# ------------------------------------------------------------------ loans

func _refresh_loans() -> void:
	for c: Node in _loan_box.get_children():
		_loan_box.remove_child(c)
		c.queue_free()
	var b: BudgetSystem = _sim_world.budget
	_loan_box.add_child(_wrapped(("A loan gives money now. The next one costs %d%% extra, paid back over %d years. Each running loan makes the next one dearer and the people less happy. You can hold %d loans." % [roundi(b.next_interest() * 100.0), BudgetSystem.LOAN_MONTHS / 12, BudgetSystem.MAX_LOANS]) if b.loans.size() < BudgetSystem.MAX_LOANS else "You have all %d loans. The bank gives no more until one is paid back." % BudgetSystem.MAX_LOANS, UiTheme.MUTED))
	if b.bankruptcy_enabled:
		var in_trouble: bool = b.months_in_bankruptcy > 0
		var patience: int = int((_sim_world.tuning.get("economy", {}) as Dictionary).get("bankruptcy_months", 12))
		var line: String = "The state is watching: %d of %d bad months. Earn more than you spend, or it asks you to resign." % [mini(patience, b.months_in_bankruptcy), patience] if in_trouble else "A city with all %d loans that keeps losing money for a year has to look for a new mayor." % BudgetSystem.MAX_LOANS
		_loan_box.add_child(_wrapped(line, UiTheme.BAD if in_trouble else UiTheme.MUTED))
	for amount: int in BudgetSystem.LOAN_SIZES:
		var row: HBoxContainer = HBoxContainer.new()
		var text: Label = UiTheme.label("Borrow %s, repay %s a month" % [UiTheme.money(amount), UiTheme.money(BudgetSystem.loan_monthly(amount, b.next_interest()))], UiTheme.FONT_BODY)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var take: Button = UiTheme.button("Take loan", func() -> void:
			_sim_world.command_bus.take_loan(amount)
			refresh())
		take.disabled = b.loans.size() >= BudgetSystem.MAX_LOANS
		row.add_child(take)
		_loan_box.add_child(row)
	_loan_box.add_child(HSeparator.new())
	if b.loans.is_empty():
		_loan_box.add_child(UiTheme.label("You owe nothing.", UiTheme.FONT_BODY, UiTheme.GOOD))
	var info: Dictionary = DebtMarket.describe(_sim_world)
	for row_v: Variant in info["loans"]:
		var r: Dictionary = row_v as Dictionary
		_loan_box.add_child(_debt_row("%s loan: %s a month for %d more months" % [UiTheme.money(int(r["amount"])), UiTheme.money(int(r["monthly"])), int(r["months_left"])], "Pay off for %s" % UiTheme.money(int(r["payoff"])), "repay_loan", int(r["index"])))
	_loan_box.add_child(HSeparator.new())
	_loan_box.add_child(_wrapped("City bonds: cheaper and longer than loans (20 years, 20%% extra), but only for a city of %d people or more." % DebtMarket.BOND_MIN_PEOPLE, UiTheme.MUTED))
	for offer_v: Variant in info["bond_offers"]:
		var o: Dictionary = offer_v as Dictionary
		var brow: HBoxContainer = HBoxContainer.new()
		var btext: Label = UiTheme.label("Sell a %s bond, repay %s a month" % [UiTheme.money(int(o["amount"])), UiTheme.money(int(o["monthly"]))], UiTheme.FONT_BODY)
		btext.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		brow.add_child(btext)
		var sell: Button = UiTheme.button("Sell bond", func() -> void:
			_sim_world.command_bus.debt("bond", int(o["amount"]))
			refresh(), str(o["refusal"]))
		sell.disabled = not str(o["refusal"]).is_empty()
		brow.add_child(sell)
		_loan_box.add_child(brow)
	for row_v: Variant in info["bonds"]:
		var r: Dictionary = row_v as Dictionary
		_loan_box.add_child(_debt_row("%s bond: %s a month for %d more months" % [UiTheme.money(int(r["amount"])), UiTheme.money(int(r["monthly"])), int(r["months_left"])], "Pay off for %s" % UiTheme.money(int(r["payoff"])), "repay_bond", int(r["index"])))
	_loan_box.add_child(HSeparator.new())
	var rs: Button = UiTheme.button("Restructure debt: one loan, %s a month" % UiTheme.money(int(info["restructure_monthly"])), func() -> void:
		_sim_world.command_bus.debt("restructure")
		refresh(), "Combines all loans and bonds into one 20-year loan, with a 3% fee. Only for a city in trouble.")
	rs.disabled = not bool(info["can_restructure"])
	_loan_box.add_child(rs)
	if not bool(info["can_restructure"]):
		_loan_box.add_child(_wrapped(str(info["restructure_note"]), UiTheme.MUTED))
	_loan_box.add_child(HSeparator.new())
	_loan_box.add_child(UiTheme.label("Tax income last month, by zone and wealth", UiTheme.FONT_BODY))
	for t_v: Variant in b.income_table():
		var t: Dictionary = t_v as Dictionary
		_loan_box.add_child(UiTheme.label("%s, %s: %s" % [t["zone"], t["wealth"], UiTheme.money(int(t["amount"]))], UiTheme.FONT_BODY, UiTheme.MUTED))



func _debt_row(text: String, button_text: String, what: String, index: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = UiTheme.label(text, UiTheme.FONT_BODY, UiTheme.WARN)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(UiTheme.button(button_text, func() -> void:
		_sim_world.command_bus.debt(what, index)
		refresh()))
	return row


# ------------------------------------------------------------------ rules

## Effects come from the same data the simulation uses, rather than inventing benefits.
const POLICY_LABELS: Dictionary = {
	"crime": "crime", "fire": "fire risk", "pollution": "air pollution", "water_pollution": "water pollution",
	"traffic_pollution": "traffic pollution", "garbage": "garbage", "water": "water demand", "power": "power demand",
	"traffic": "car use modifier", "traffic_capacity": "road capacity", "junction_capacity": "junction capacity",
	"rating": "city rating", "health": "health", "education": "education",
	"demand_r": "home demand", "demand_c": "shop demand", "demand_i": "industry demand",
	"high_tech": "high-tech share", "rent_help": "rent help", "pay": "wages", "jobless_homes": "job-related homelessness",
}
const LOWER_IS_GOOD: Array[String] = ["crime", "fire", "pollution", "water_pollution", "traffic_pollution",
	"garbage", "water", "power", "traffic", "jobless_homes"]
const POLICY_POINTS: Array[String] = ["health", "education", "rating"]


static func policy_effects(def: Dictionary) -> Dictionary:
	var good: PackedStringArray = []
	var bad: PackedStringArray = []
	var other: PackedStringArray = []
	var effects: Dictionary = def.get("effects", {})
	for key_v: Variant in effects:
		var key: String = str(key_v)
		var value: float = float(effects[key_v])
		if is_zero_approx(value):
			continue
		var label: String = str(POLICY_LABELS.get(key, key.replace("_", " ")))
		var amount: String = "%+.1f points" % value if POLICY_POINTS.has(key) else "%+.0f%%" % (value * 100.0)
		if key in ["high_tech", "rent_help"]:
			amount = "%+.0f percentage points" % (value * 100.0)
		var line: String = "%s %s" % [amount, label]
		if not POLICY_LABELS.has(key):
			other.append(line)
		elif (value < 0.0) == LOWER_IS_GOOD.has(key):
			good.append(line)
		else:
			bad.append(line)
	return {"good": ", ".join(good), "bad": ", ".join(bad), "other": ", ".join(other)}


func _build_stamp_duty(page: VBoxContainer) -> void:
	page.add_child(UiTheme.label("Stamp duty on rich home arrivals", UiTheme.FONT_SUBHEADING))
	page.add_child(_wrapped("A one-time charge for each new resident moving into a rich home. Existing residents and poorer households are not charged.", UiTheme.MUTED))
	_stamp_amount = UiTheme.label("", UiTheme.FONT_SECTION)
	page.add_child(_stamp_amount)
	_stamp_slider = HSlider.new()
	_stamp_slider.max_value = PolicySystem.MAX_STAMP_DUTY
	_stamp_slider.step = 25
	_stamp_slider.custom_minimum_size.y = 32
	_stamp_slider.drag_started.connect(func() -> void: _stamp_dragging = true)
	_stamp_slider.drag_ended.connect(func(changed: bool) -> void:
		_stamp_dragging = false
		if changed:
			_sim_world.command_bus.set_stamp_duty(roundi(_stamp_slider.value)))
	_stamp_slider.value_changed.connect(func(value: float) -> void:
		_update_stamp_label(roundi(value))
		if not _stamp_dragging:
			_sim_world.command_bus.set_stamp_duty(roundi(value)))
	page.add_child(_stamp_slider)
	_stamp_receipts = _wrapped("", UiTheme.MUTED)
	page.add_child(_stamp_receipts)
	page.add_child(HSeparator.new())


func _update_stamp_label(rate: int) -> void:
	_stamp_amount.text = "%s per arrival  •  up to %.1f%% fewer rich arrivals (before rounding)" % [UiTheme.money(rate), 50.0 * rate / PolicySystem.MAX_STAMP_DUTY]


func _refresh_rules() -> void:
	var pol: PolicySystem = _sim_world.policies
	var pop: int = _sim_world.demand_model.pop_total
	if not _stamp_dragging:
		_stamp_slider.set_value_no_signal(pol.stamp_duty_rate)
		_update_stamp_label(pol.stamp_duty_rate)
	_stamp_receipts.text = "Collected last month: %s. Accrued this month: %s." % [UiTheme.money(_sim_world.budget.last_stamp_duty), UiTheme.money(pol.stamp_duty_pending)]
	var cost_total: int = pol.monthly_cost(pop)
	_rules_summary.text = "%d rules on • %s per month" % [pol.active.size(), ("earns " + UiTheme.money(-cost_total)) if cost_total < 0 else ("costs " + UiTheme.money(cost_total))]
	if _tab != 3:
		return
	for c: Node in _rules_box.get_children():
		_rules_box.remove_child(c)
		c.queue_free()
	var groups: Dictionary = {}
	for d: Dictionary in pol.defs:
		var group: String = str(d.get("group", "Other"))
		if not groups.has(group):
			groups[group] = []
		groups[group].append(d)
	var filter_row: HBoxContainer = HBoxContainer.new()
	filter_row.add_child(UiTheme.label("Policy group", UiTheme.FONT_BODY))
	var filter: OptionButton = OptionButton.new()
	filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter.add_item("All groups")
	filter.set_item_metadata(0, "")
	for group: String in groups:
		filter.add_item(group)
		filter.set_item_metadata(filter.item_count - 1, group)
		if group == _policy_group:
			filter.select(filter.item_count - 1)
	filter.item_selected.connect(func(index: int) -> void:
		_policy_group = str(filter.get_item_metadata(index))
		_refresh_rules())
	filter_row.add_child(filter)
	_rules_box.add_child(filter_row)
	for group: String in groups:
		if not _policy_group.is_empty() and _policy_group != group:
			continue
		_rules_box.add_child(UiTheme.label(group, UiTheme.FONT_TITLE_SMALL))
		for d: Dictionary in groups[group]:
			var id: String = str(d["id"])
			var cost: int = PolicySystem.monthly_cost_of(d, pop)
			var card: PanelContainer = PanelContainer.new()
			card.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_8))
			var cell: VBoxContainer = VBoxContainer.new()
			card.add_child(cell)
			var header: HBoxContainer = HBoxContainer.new()
			var title: Label = UiTheme.label(str(d["name"]), UiTheme.FONT_SECTION)
			title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			header.add_child(title)
			var check: CheckButton = CheckButton.new()
			check.text = "On" if pol.is_active(id) else "Off"
			check.button_pressed = pol.is_active(id)
			var unlock_pop: int = int(d.get("population", 0))
			check.disabled = not check.button_pressed and _sim_world.milestones.enforce_unlocks and pop < unlock_pop
			check.toggled.connect(func(on: bool) -> void:
				_sim_world.command_bus.set_policy(id, on))
			header.add_child(check)
			cell.add_child(header)
			var price: String = ("Earns " + UiTheme.money(-cost)) if cost < 0 else ("Costs " + UiTheme.money(cost))
			if check.disabled:
				price += " per month  •  Unlocks at %d people" % unlock_pop
			var desc: Label = _wrapped(price + " per month" if not check.disabled else price, UiTheme.TEXT)
			desc.custom_minimum_size.x = 0
			cell.add_child(desc)
			var description: Label = _wrapped(str(d.get("text", "")), UiTheme.MUTED)
			description.custom_minimum_size.x = 0
			cell.add_child(description)
			var effects: Dictionary = policy_effects(d)
			var upside: String = str(effects["good"])
			if cost < 0:
				upside = ("City earns money; " + upside) if not upside.is_empty() else "City earns money"
			var downside: String = str(effects["bad"])
			if cost > 0:
				downside = ("Monthly cost; " + downside) if not downside.is_empty() else "Monthly cost"
			for entry: Array in [["Good side: " + (upside if not upside.is_empty() else "No additional modeled benefit"), UiTheme.GOOD],
				["Bad side: " + (downside if not downside.is_empty() else "No additional modeled downside"), UiTheme.WARN]]:
				var detail: Label = _wrapped(str(entry[0]), entry[1])
				detail.custom_minimum_size.x = 0
				cell.add_child(detail)
			if not str(effects["other"]).is_empty():
				var other: Label = _wrapped("Other effects: " + str(effects["other"]), UiTheme.MUTED)
				other.custom_minimum_size.x = 0
				cell.add_child(other)
			_rules_box.add_child(card)


# ------------------------------------------------------------------ neighbours

func _refresh_deals() -> void:
	for c: Node in _deals_box.get_children():
		_deals_box.remove_child(c)
		c.queue_free()
	var n: NeighbourSystem = _sim_world.neighbours
	if n.connected.is_empty():
		_deals_box.add_child(_wrapped("No road reaches the edge of the map yet. Build a road to the edge, and the city next door will trade with you.", UiTheme.WARN))
		_add_lending()
		return
	var names: PackedStringArray = PackedStringArray()
	for side: String in n.connected:
		names.append("%s (%s)" % [str(n.city_names.get(side, side)), side])
	_deals_box.add_child(_wrapped("Connected to: " + ", ".join(names), UiTheme.GOOD))
	for what: String in ["power", "water"]:
		var out: int = NeighbourSystem.exports(_sim_world, what)
		if out > 0:
			_deals_box.add_child(_wrapped("Your other cities buy %d %s here and pay %s a month." % [out, what, UiTheme.money(NeighbourSystem.export_value(what, out))], UiTheme.GOOD))
		var most: int = n.supply_limit(_sim_world, what)
		if most >= 0:
			_deals_box.add_child(_wrapped("Next door has %d %s to sell." % [most, what], UiTheme.MUTED))
	for kind_v: Variant in NeighbourSystem.DEALS.keys():
		var kind: String = str(kind_v)
		var def: Dictionary = NeighbourSystem.DEALS[kind] as Dictionary
		var count: int = int(n.deals.get(kind, 0))
		var price: int = int(def["price"])
		var row: HBoxContainer = HBoxContainer.new()
		var text: Label = UiTheme.label("%s: %s\n%s a month each" % [str(def["label"]), str(def["text"]), ("you earn " + UiTheme.money(-price)) if price < 0 else ("you pay " + UiTheme.money(price))], UiTheme.FONT_SMALL)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var less: Button = UiTheme.button("-", func() -> void:
			_sim_world.command_bus.set_deal(kind, count - 1)
			refresh())
		less.disabled = count <= 0
		row.add_child(less)
		var num: Label = UiTheme.label(str(count), UiTheme.FONT_EMPHASIS)
		num.custom_minimum_size = Vector2(26, 0)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(num)
		var more: Button = UiTheme.button("+", func() -> void:
			_sim_world.command_bus.set_deal(kind, count + 1)
			refresh())
		more.disabled = count >= NeighbourSystem.MAX_PER_KIND
		row.add_child(more)
		_deals_box.add_child(row)
	_add_lending()


# ------------------------------------------------------------------ building the screen

func _select_tab(index: int) -> void:
	_tab = index
	_page_title.text = TABS[index] if index != 0 else ""
	_page_title.visible = index != 0
	for i: int in range(_pages.size()):
		_pages[i].visible = i == index
	_section_pages.clear()
	for i: int in range(SECTIONS.size()):
		var pages: Array = SECTIONS[i]["pages"]
		var active: bool = index in pages
		_tab_buttons[i].set_pressed_no_signal(active)
		if active:
			for page: int in pages:
				_section_pages.add_item(TABS[page], page)
			_section_pages.select(pages.find(index))
	_section_pages.visible = _section_pages.item_count > 1
	_scroll.set_deferred("scroll_vertical", 0)
	_style_section_buttons()
	if _sim_world != null and _areas_box != null:
		_refresh_areas()
	if _sim_world != null and _rules_box != null and _tab == 3:
		_refresh_rules()


func _wrapped(text: String, color: Color = UiTheme.TEXT) -> Label:
	var l: Label = UiTheme.label(text, UiTheme.FONT_SMALL, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(PAGE_WIDTH - 10.0, 0)
	return l


func _build_ui() -> void:
	if _panel != null:
		return
	layer = 5
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_16))
	_panel.visible = false
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.offset_left = -UiTheme.SCREEN_EDGE
	_panel.offset_right = -UiTheme.SCREEN_EDGE
	_panel.offset_top = UiTheme.WINDOW_TOP
	_panel.offset_bottom = _panel.offset_top
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	add_child(_panel)
	var window: VBoxContainer = VBoxContainer.new()
	window.add_theme_constant_override("separation", UiTheme.SPACE_12)
	_panel.add_child(window)
	var band: PanelContainer = WheelStyle.title_band("City Hall", close, UiTheme.FONT_TITLE_MEDIUM)
	window.add_child(band)
	_hall_title = band.get_meta("title") as Label
	_close_icon = (band.get_meta("close") as Button).get_child(0) as ToolIcon
	var halves: HBoxContainer = HBoxContainer.new()
	halves.add_theme_constant_override("separation", UiTheme.SPACE_18)
	window.add_child(halves)

	# The list of pages down the left side.
	var side: VBoxContainer = VBoxContainer.new()
	side.custom_minimum_size = Vector2(174, 0)
	side.add_theme_constant_override("separation", UiTheme.SPACE_4)
	halves.add_child(side)
	for section: Dictionary in SECTIONS:
		var first_page: int = int(section["pages"][0])
		var btn: Button = UiTheme.button("", _select_tab.bind(first_page), str(section["name"]))
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(0, 44)
		var label_row := HBoxContainer.new()
		label_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label_row.offset_left = 12
		label_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label_row.add_theme_constant_override("separation", UiTheme.SPACE_10)
		label_row.add_child(ToolIcon.create(str(section["icon"]), 18))
		var name_label: Label = UiTheme.label(str(section["name"]), UiTheme.FONT_BODY)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label_row.add_child(name_label)
		btn.add_child(label_row)
		UiTheme.enable_keyboard(btn)
		side.add_child(btn)
		_tab_buttons.append(btn)
	halves.add_child(VSeparator.new())

	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size = Vector2(PAGE_WIDTH + 12.0, 0)
	box.add_theme_constant_override("separation", UiTheme.SPACE_8)
	halves.add_child(box)
	var head: HBoxContainer = HBoxContainer.new()
	box.add_child(head)
	_page_title = UiTheme.label("", UiTheme.FONT_TITLE_SMALL)
	head.add_child(_page_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	_section_pages = OptionButton.new()
	_section_pages.custom_minimum_size.y = 44
	_section_pages.item_selected.connect(func(item: int) -> void: _select_tab(_section_pages.get_item_id(item)))
	head.add_child(_section_pages)

	_scroll = ScrollContainer.new()
	_resize_dock()
	if is_inside_tree():
		get_viewport().size_changed.connect(_resize_dock)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	var pages: VBoxContainer = VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Room beside the scroll bar, or the amounts at the right touch it.
	var room: MarginContainer = MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_theme_constant_override("margin_right", UiTheme.SPACE_14)
	room.add_theme_constant_override("margin_left", UiTheme.SPACE_8)
	room.add_theme_constant_override("margin_top", UiTheme.SPACE_6)
	_scroll.add_child(room)
	room.add_child(pages)
	for i: int in range(TABS.size()):
		var page: VBoxContainer = VBoxContainer.new()
		page.add_theme_constant_override("separation", UiTheme.SPACE_6)
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pages.add_child(page)
		_pages.append(page)
	_build_money(_pages[0])
	_build_departments(_pages[1])
	_loan_box = _pages[2]
	_rules_summary = UiTheme.label("", UiTheme.FONT_BODY, UiTheme.MUTED)
	_pages[3].add_child(_rules_summary)
	_build_stamp_duty(_pages[3])
	_rules_box = VBoxContainer.new()
	_pages[3].add_child(_rules_box)
	_deals_box = _pages[4]
	_specialities = SpecialityPage.new()
	_specialities.add_theme_constant_override("separation", UiTheme.SPACE_6)
	_farm_box = VBoxContainer.new()
	_pages[5].add_child(_farm_box)
	_pages[5].add_child(_specialities)
	_sights = SightsPage.new()
	_sights.add_theme_constant_override("separation", UiTheme.SPACE_4)
	_pages[6].add_child(_sights)
	_land_box = VBoxContainer.new()
	_land_box.add_theme_constant_override("separation", UiTheme.SPACE_6)
	_pages[7].add_child(_land_box)
	_homes_box = VBoxContainer.new()
	_homes_box.add_theme_constant_override("separation", UiTheme.SPACE_6)
	_pages[8].add_child(_homes_box)
	_projects_box = VBoxContainer.new()
	_projects_box.add_theme_constant_override("separation", UiTheme.SPACE_6)
	_pages[9].add_child(_projects_box)
	_goals_box = VBoxContainer.new()
	_goals_box.add_theme_constant_override("separation", UiTheme.SPACE_6)
	_pages[10].add_child(_goals_box)
	_areas_box = VBoxContainer.new()
	_areas_box.add_theme_constant_override("separation", UiTheme.SPACE_6)
	_pages[11].add_child(_areas_box)
	_events_box = VBoxContainer.new()
	_events_box.add_theme_constant_override("separation", UiTheme.SPACE_6)
	_pages[12].add_child(_events_box)
	_select_tab(0)
	_restyle()
	UiTheme.add_listener(_restyle)


## Leave a clear city view to the left and keep both HUD bars usable.
func _resize_dock() -> void:
	var height: float = get_viewport().get_visible_rect().size.y if is_inside_tree() else 720.0
	_scroll.custom_minimum_size.y = clampf(height - UiTheme.WINDOW_TOP - UiTheme.DESK_HEIGHT - UiTheme.SCREEN_EDGE - 132.0, 260.0, 650.0)
	_panel.set_deferred("size", Vector2.ZERO)


func _style_section_buttons() -> void:
	for button: Button in _tab_buttons:
		var row: HBoxContainer = button.get_child(0) as HBoxContainer
		var color: Color = UiTheme.ON_PICKED if button.button_pressed else UiTheme.TEXT
		(row.get_child(0) as ToolIcon).set_tint(color)
		(row.get_child(1) as Label).add_theme_color_override("font_color", color)
		UiTheme.flat(button)
		button.add_theme_stylebox_override("pressed", UiTheme.box(UiTheme.PICKED, UiTheme.RADIUS_BUTTON, 0))
		button.add_theme_stylebox_override("hover_pressed", UiTheme.box(UiTheme.PICKED, UiTheme.RADIUS_BUTTON, 0))
		UiTheme.enable_keyboard(button)


func _restyle() -> void:
	_panel.theme = UiTheme.get_theme()
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_16))
	_tax_card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, UiTheme.RADIUS_PANEL, 14))
	var zone_colors: Array[Color] = [UiTheme.RESIDENTIAL, UiTheme.COMMERCIAL, UiTheme.INDUSTRIAL]
	for i: int in range(_tax_totals.size()):
		var tax: Dictionary = _tax_totals[i]
		var color: Color = zone_colors[i]
		var slider: HSlider = tax["slider"] as HSlider
		slider.add_theme_stylebox_override("grabber_area", UiTheme.box(color, 3, 0))
		slider.add_theme_stylebox_override("grabber_area_highlight", UiTheme.box(color.lightened(0.12), 3, 0))
	for label: Label in _money_labels:
		label.add_theme_color_override("font_color", UiTheme.TEXT)
	for label: Label in _muted_money_labels:
		label.add_theme_color_override("font_color", UiTheme.MUTED)
	_page_title.add_theme_color_override("font_color", UiTheme.HEADLINE)
	_style_section_buttons()
	if is_open():
		_result.add_theme_color_override("font_color", UiTheme.GOOD if _sim_world.budget.last_net >= 0 else UiTheme.BAD)
		for row_name: String in _amount_bars:
			var bar: AmountBar = _amount_bars[row_name] as AmountBar
			_set_amount(row_name, bar.amount)
			bar.queue_redraw()
		_forecast.queue_redraw()


## Who has a home, what it costs, and where people have lost theirs.
func _refresh_education() -> void:
	var r: Dictionary = EducationReport.describe(_sim_world)
	_homes_box.add_child(HSeparator.new())
	_homes_box.add_child(UiTheme.label("Education: %d of 100" % roundi(float(r["level"])), UiTheme.FONT_EMPHASIS))
	_homes_box.add_child(_wrapped(str(r["stage"]), UiTheme.MUTED))
	for p_v: Variant in r["parts"]:
		var p: Dictionary = p_v as Dictionary
		_homes_box.add_child(UiTheme.label("%s: %d %s" % [p["label"], int(p["points"]), p["note"]], UiTheme.FONT_BODY, UiTheme.MUTED))
	for g_v: Variant in r["gaps"]:
		var g: Dictionary = g_v as Dictionary
		_homes_box.add_child(UiTheme.label("%s: %d of %d wanted" % [g["label"], int(g["seats"]), int(g["wanted"])], UiTheme.FONT_BODY, UiTheme.BAD if bool(g["short"]) else UiTheme.MUTED))
	var j: Dictionary = r["job_shares"]
	var ws: Array = r["wealth_shares"]
	_homes_box.add_child(_wrapped("Jobs it brings: %d%% offices, %d%% of industry is high-tech, %d%% heavy. Homes: %d%% low, %d%% middle, %d%% high wealth." % [roundi(float(j["offices"]) * 100.0), roundi(float(j["high_tech"]) * 100.0), roundi(float(j["heavy"]) * 100.0), roundi(float(ws[0]) * 100.0), roundi(float(ws[1]) * 100.0), roundi(float(ws[2]) * 100.0)], UiTheme.MUTED))
	var more: Dictionary = r["ten_more"]
	_homes_box.add_child(_wrapped("Ten more points of education: high-tech %+d%%, heavy industry %+d%%, high-wealth homes %+d%%." % [roundi(float(more["high_tech"]) * 100.0), roundi(float(more["heavy"]) * 100.0), roundi(float(more["high_wealth"]) * 100.0)], UiTheme.MUTED))
	if not str(r["advice"]).is_empty():
		_homes_box.add_child(_wrapped("What to do: " + str(r["advice"]), UiTheme.WARN))


func _refresh_homes() -> void:
	for c: Node in _homes_box.get_children():
		_homes_box.remove_child(c)
		c.queue_free()
	var h: HousingSystem = _sim_world.housing
	var head: String = "%s people have no home" % UiTheme.number(h.homeless) if h.homeless > 0 else "Everyone has a home"
	_homes_box.add_child(UiTheme.label(head, UiTheme.FONT_TITLE_LARGE, UiTheme.BAD if h.share() > 0.02 else UiTheme.TEXT))
	if h.homeless > 0:
		_homes_box.add_child(_wrapped("%s can't pay the rent, %s have no work. Cheaper land, lower home taxes, the Rent Help rule and more jobs bring them back indoors." % [UiTheme.number(h.by_rent), UiTheme.number(h.by_work)], UiTheme.MUTED))
	var slums: SlumSystem = _sim_world.slums
	if not slums.homes.is_empty():
		_homes_box.add_child(_wrapped("%s of them have put up %d simple homes in slums near their work. Slums catch fire easily and bring crime and illness." % [UiTheme.number(slums.people()), slums.homes.size()]))
		var first: Vector2i = slums.homes.keys()[0]
		_homes_box.add_child(UiTheme.button("Show the slum", func() -> void: place_requested.emit(first)))
	if slums.burnt > 0:
		_homes_box.add_child(_wrapped("A fire destroyed %d slum homes last month. A fire station nearby prevents it." % slums.burnt, UiTheme.BAD))
	if h.rehoused + h.sheltered > 0:
		_homes_box.add_child(_wrapped("%s have been given a home, %s have a shelter bed." % [UiTheme.number(h.rehoused), UiTheme.number(h.sheltered)], UiTheme.GOOD))
	_add_ways()
	if h.housed > 0:
		_homes_box.add_child(_wrapped("Rent for one person: %s a month on average. Space for one person: %d m²." % [UiTheme.money(roundi(h.rent)), roundi(h.space)]))
		if h.crowded > 0:
			_homes_box.add_child(_wrapped("%s people live in cramped homes." % UiTheme.number(h.crowded), UiTheme.MUTED))
	for place: Dictionary in h.places:
		var tile: Vector2i = place["tile"] as Vector2i
		_homes_box.add_child(UiTheme.button("Show the home that lost %d people" % int(place["people"]), func() -> void: place_requested.emit(tile)))


## What the city can do about people without a home, each with its price.
func _add_ways() -> void:
	var w: SimWorld = _sim_world
	var h: HousingSystem = w.housing
	var slums: SlumSystem = w.slums
	if h.homeless > 0:
		_homes_box.add_child(_wrapped("Council Homes and Night Shelters (under Services) take people in. Job Training, Fair Pay and Rent Help (under Policies) stop more losing their homes.", UiTheme.MUTED))
	if not slums.homes.is_empty():
		var ready: int = slums.servable(w).size()
		var better: Button = UiTheme.button("Improve %d slum homes for %s" % [ready, UiTheme.money(HousingSystem.improve_price(w))] if ready > 0 else "Improve slum homes (needs a clinic near them)", func() -> void: _do("improve"))
		better.disabled = ready == 0 or w.funds < HousingSystem.improve_price(w)
		_homes_box.add_child(better)
		_homes_box.add_child(_wrapped("Water, power and paths turn them into ordinary homes that stay. Only homes a clinic reaches can be improved.", UiTheme.MUTED))
		var clear: Button = UiTheme.button("Clear the slums for %s" % UiTheme.money(HousingSystem.clear_price(w)), func() -> void: _do("clear"))
		clear.disabled = w.funds < HousingSystem.clear_price(w)
		_homes_box.add_child(clear)
		_homes_box.add_child(_wrapped("This only moves people on. Without homes of their own they build again.", UiTheme.MUTED))
	if h.homeless > 0 or h.next_door > 0:
		var cfg_step: int = int(HousingSystem.part(w, "next_door_step", 200))
		var cost: int = int(HousingSystem.part(w, "next_door_cost", 6))
		_homes_box.add_child(_wrapped("Homes next door: %s places rented in a neighbouring city, %s in use. Each person in one costs %s a month." % [UiTheme.number(h.next_door), UiTheme.number(h.next_door_used), UiTheme.money(cost)]))
		var more: Button = UiTheme.button("Rent %d more places" % cfg_step, func() -> void: _do("next_door", h.next_door + cfg_step))
		more.disabled = w.neighbours.connected.is_empty() or h.next_door >= int(HousingSystem.part(w, "next_door_most", 4000))
		_homes_box.add_child(more)
		if w.neighbours.connected.is_empty():
			_homes_box.add_child(_wrapped("Needs a road to a neighbouring city.", UiTheme.MUTED))
		if h.next_door > 0:
			_homes_box.add_child(UiTheme.button("Give back %d places" % mini(cfg_step, h.next_door), func() -> void: _do("next_door", h.next_door - cfg_step)))


func _do(what: String, places: int = 0) -> void:
	_sim_world.command_bus.homes_action(what, places)
	_refresh_homes()


## The mega projects: what each does, what it needs, how far it is, and the buttons for the next stage, pause and cancel.
func _refresh_projects() -> void:
	for c: Node in _projects_box.get_children():
		_projects_box.remove_child(c)
		c.queue_free()
	var w: SimWorld = _sim_world
	for id: String in MegaProjects.ids(w):
		var def: Dictionary = w.services.get_def(id)
		var list: Array = MegaProjects.stages(w, id)
		_projects_box.add_child(UiTheme.label(str(def["name"]), UiTheme.FONT_TITLE_SMALL))
		_projects_box.add_child(_wrapped(str(def["text"]), UiTheme.MUTED))
		_projects_box.add_child(_wrapped(MegaProjects.facts(w, id), UiTheme.MUTED))
		var site: Dictionary = MegaProjects.site(w, id)
		if site.is_empty():
			var why: String = MegaProjects.site_problem(w, id)
			var total: int = 0
			for stage: Dictionary in list:
				total += int(stage["cost"])
			_projects_box.add_child(_wrapped(why if why != "" else "Place its site from the %s menu (%s), then pay for %d stages, %s in all." % ["Future" if CityOptions.FUTURE_KEYS.has(id) else "Rewards", UiTheme.money(int(def["cost"])), list.size(), UiTheme.money(total)]))
		elif not site.has("unfinished"):
			_projects_box.add_child(_wrapped("Finished. It works at %d%% of its full effect." % roundi(MegaEffects.fit(site) * 100.0), UiTheme.GOOD))
			for line: String in MegaEffects.problems(w, site):
				_projects_box.add_child(_wrapped(line, UiTheme.BAD))
		else:
			var done: int = int(site["stage"])
			var stage: Dictionary = list[done] as Dictionary
			if int(site["months_left"]) > 0:
				var state: String = "paused, %d months still to go" % int(site["months_left"]) if bool(site.get("paused", false)) else "%d months to go" % int(site["months_left"])
				_projects_box.add_child(_wrapped("Stage %d of %d, %s: %s." % [done + 1, list.size(), str(stage["name"]).to_lower(), state]))
				var row: HBoxContainer = HBoxContainer.new()
				var chosen_run: String = id
				if bool(site.get("paused", false)):
					row.add_child(UiTheme.button("Resume work", func() -> void:
						_sim_world.command_bus.project_action(chosen_run, "resume")
						_refresh_projects()))
				else:
					row.add_child(UiTheme.button("Pause work", func() -> void:
						_sim_world.command_bus.project_action(chosen_run, "pause")
						_refresh_projects()))
				row.add_child(UiTheme.button("Cancel this stage (half the unused months back)", func() -> void:
					_sim_world.command_bus.project_action(chosen_run, "cancel")
					_refresh_projects()))
				_projects_box.add_child(row)
			else:
				var chosen: String = id
				var btn: Button = UiTheme.button("Start stage %d of %d, %s: %s, %d months" % [done + 1, list.size(), str(stage["name"]).to_lower(), UiTheme.money(MegaProjects.price(w, id)), int(stage["months"])], func() -> void:
					_sim_world.command_bus.start_stage(chosen)
					_refresh_projects())
				btn.disabled = w.funds < MegaProjects.price(w, id)
				_projects_box.add_child(btn)
			for line: String in MegaEffects.problems(w, site):
				_projects_box.add_child(_wrapped(line, UiTheme.BAD))
		_projects_box.add_child(_gap(8))


## The three goals open now, what each pays and how far it is.
func _refresh_goals() -> void:
	for c: Node in _goals_box.get_children():
		_goals_box.remove_child(c)
		c.queue_free()
	var w: SimWorld = _sim_world
	var goals: CityGoals = w.goals
	_add_missions()
	_goals_box.add_child(_gap(10))
	_goals_box.add_child(UiTheme.label("Goals", UiTheme.FONT_HEADING))
	_goals_box.add_child(_wrapped("The game has no end. There is always something next to aim for, if you like. %d reached so far." % goals.reached, UiTheme.MUTED))
	for kind: String in goals.open_goals(w):
		_goals_box.add_child(_gap(6))
		_goals_box.add_child(UiTheme.label(goals.title(kind), UiTheme.FONT_HEADING))
		var now: String = "Now: %s." % UiTheme.number(roundi(CityGoals.now_of(w, kind)))
		if CityGoals.is_hold(kind):
			now += " %d of %d months." % [int(goals.held.get(kind, 0)), CityGoals.HOLD]
		_goals_box.add_child(_wrapped("%s Prize: %s." % [now, UiTheme.money(goals.prize(w, kind))]))


## How happy each neighbourhood is, the unhappiest first. Only worked out while this page is the open one.
func _refresh_areas() -> void:
	for c: Node in _areas_box.get_children():
		_areas_box.remove_child(c)
		c.queue_free()
	if _tab != TABS.find("Areas"):
		return
	var areas: Array[Dictionary] = Neighbourhoods.report(_sim_world)
	_areas_box.add_child(_wrapped("How people feel in each part of town. Paint districts to name your own neighbourhoods." if not areas.is_empty() else "Nobody lives here yet.", UiTheme.MUTED))
	if not areas.is_empty():
		_areas_box.add_child(UiTheme.label("City age mix", UiTheme.FONT_SECTION))
		var mix: Dictionary = _sim_world.aging.city_mix()
		var civics: CivicsSystem = _sim_world.civics
		for group: String in AgingSystem.GROUPS:
			var count: int = int(mix[group])
			var line: String = "%s · %s" % [group.capitalize(), UiTheme.number(count)]
			if count > 0 and civics.age_need_shortfalls.has(group):
				var score: int = _sim_world.aging.happiness(civics.rating, float(civics.age_need_shortfalls[group]))
				line += " · %d of 100 happiness" % score
			_areas_box.add_child(_wrapped(line))
	for a: Dictionary in areas:
		_areas_box.add_child(_gap(6))
		var color: Color = UiTheme.GOOD if int(a["score"]) >= Neighbourhoods.HAPPY else (UiTheme.WARN if int(a["score"]) >= Neighbourhoods.CONTENT else UiTheme.BAD)
		_areas_box.add_child(UiTheme.label("%s: %s, %d of 100" % [str(a["name"]), str(a["word"]), int(a["score"])], UiTheme.FONT_SECTION, color))
		var mix: Dictionary = a["ages"]
		_areas_box.add_child(_wrapped("%s children · %s adults · %s elderly" % [
			UiTheme.number(int(mix["children"])), UiTheme.number(int(mix["adults"])), UiTheme.number(int(mix["elderly"]))], UiTheme.MUTED))
		var text: String = "%s people." % UiTheme.number(int(a["people"]))
		if str(a["likes"]) != "":
			text += " They like the %s." % str(a["likes"])
		if str(a["dislikes"]) != "":
			text += " Their biggest complaint is %s. %s" % [str(a["dislikes"]), str(a["help"])]
		if int(a["unpowered"]) > 0:
			text += " %s have no power." % UiTheme.number(int(a["unpowered"]))
		if int(a["dry"]) > 0:
			text += " %s have no water." % UiTheme.number(int(a["dry"]))
		_areas_box.add_child(_wrapped(text))


## The mission in hand, or the ones on offer, above the goals.
func _add_missions() -> void:
	var w: SimWorld = _sim_world
	var m: CityMissions = w.missions
	_goals_box.add_child(UiTheme.label("Missions", UiTheme.FONT_HEADING))
	var list: Array[Dictionary] = []
	if m.active.is_empty():
		list = m.offered(w)
		_goals_box.add_child(_wrapped("Take one if you like. You can always just build." if not list.is_empty() else "No mission on offer yet. More come as the city grows.", UiTheme.MUTED))
	else:
		list = [CityMissions.find(m.active)]
	for d: Dictionary in list:
		_goals_box.add_child(_gap(6))
		_goals_box.add_child(UiTheme.label(str(d["name"]), UiTheme.FONT_SECTION))
		var text: String = "%s Prize: %s." % [str(d["text"]), UiTheme.money(int(d["reward"]))]
		var left: int = m.months_left(w) if not m.active.is_empty() else int(d["months"])
		if int(d["months"]) > 0:
			text += " %d months%s." % [left, " left" if not m.active.is_empty() else " to do it"]
		_goals_box.add_child(_wrapped(text))
		for g_v: Variant in (d["goals"] as Array):
			var g: Dictionary = g_v as Dictionary
			var ok: bool = CityMissions.met(w, g)
			_goals_box.add_child(_wrapped(("Done: " if ok else "To do: ") + str(g["label"]), UiTheme.GOOD if ok else UiTheme.MUTED))
		var id: String = "" if not m.active.is_empty() else str(d["id"])
		var btn: Button = UiTheme.button("Drop mission" if id.is_empty() else "Take it on", func() -> void:
			w.command_bus.mission(id)
			_refresh_goals())
		btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_goals_box.add_child(btn)


## Festivals, concerts and matches: what each costs, who would come and what they would pay.
func _refresh_events() -> void:
	for c: Node in _events_box.get_children():
		_events_box.remove_child(c)
		c.queue_free()
	var w: SimWorld = _sim_world
	var events: CityEvents = w.events
	_events_box.add_child(_wrapped("Hold an event to cheer the city up and draw visitors. The takings come in at the end of the month.", UiTheme.MUTED))
	if events.planned != "":
		_events_box.add_child(_wrapped("Getting ready: %s." % str(CityEvents.find(events.planned)["name"]), UiTheme.GOOD))
	elif events.last_title != "":
		_events_box.add_child(_wrapped("Last: %s. %s" % [events.last_title, events.last_text]))
	for d: Dictionary in CityEvents.all():
		var id: String = str(d["id"])
		_events_box.add_child(_gap(6))
		_events_box.add_child(UiTheme.label(str(d["name"]), UiTheme.FONT_SECTION))
		var why: String = events.problem(w, id)
		var text: String = "%s Costs %s." % [str(d["text"]), UiTheme.money(int(d["cost"]))]
		if CityEvents.seats(w, id) > 0:
			text += " About %s would come and pay %s." % [UiTheme.number(events.crowd(w, id)), UiTheme.money(events.takings(w, id))]
		_events_box.add_child(_wrapped(text))
		if why != "":
			_events_box.add_child(_wrapped(why, UiTheme.MUTED))
		var btn: Button = UiTheme.button("Hold it", func() -> void:
			w.command_bus.hold_event(id)
			refresh())
		btn.disabled = why != ""
		btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_events_box.add_child(btn)


## Lending to neighbours and shares in the region, under the deals.
func _add_lending() -> void:
	var w: SimWorld = _sim_world
	var bank: Lending = w.lending
	_deals_box.add_child(_gap(10))
	_deals_box.add_child(UiTheme.label("Lend money", UiTheme.FONT_HEADING))
	_deals_box.add_child(_wrapped("They pay it back over %d years with %d%% on top. Now and then a month comes late." % [Lending.MONTHS / 12, roundi(Lending.INTEREST * 100.0)], UiTheme.MUTED))
	for l: Dictionary in bank.loans:
		_deals_box.add_child(_wrapped("%s owes %s a month for %d more months." % [str(l["to"]), UiTheme.money(int(l["monthly"])), int(l["left"])]))
	if bank.last_late != "":
		_deals_box.add_child(_wrapped("%s is late this month." % bank.last_late, UiTheme.WARN))
	for who: String in Lending.borrowers(w):
		var row: HBoxContainer = HBoxContainer.new()
		var name_label: Label = UiTheme.label(who, UiTheme.FONT_BODY)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		for size: int in Lending.SIZES:
			var city: String = who
			var lent: int = size
			var btn: Button = UiTheme.button("Lend %s" % UiTheme.money(size), func() -> void: _lend("lend", city, lent))
			btn.disabled = w.funds < size or bank.loans.size() >= Lending.MAX_LOANS
			row.add_child(btn)
		_deals_box.add_child(row)
	_deals_box.add_child(_gap(10))
	_deals_box.add_child(UiTheme.label("Invest in the region", UiTheme.FONT_HEADING))
	_deals_box.add_child(_wrapped("A share costs %s and pays between %s and %s a month. Selling it back returns %d%%." % [UiTheme.money(Lending.SHARE), UiTheme.money(roundi(Lending.SHARE * Lending.YIELD_LOW)), UiTheme.money(roundi(Lending.SHARE * Lending.YIELD_HIGH)), roundi(Lending.RESALE * 100.0)], UiTheme.MUTED))
	for id: String in Lending.VENTURES.keys():
		var row: HBoxContainer = HBoxContainer.new()
		var owned: int = int(bank.shares.get(id, 0))
		var title: Label = UiTheme.label("%s: you own %d" % [str(Lending.VENTURES[id]["name"]), owned], UiTheme.FONT_BODY)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		var venture: String = id
		var buy: Button = UiTheme.button("Buy a share", func() -> void: _lend("invest", venture, 0))
		buy.disabled = w.funds < Lending.SHARE or owned >= Lending.MAX_SHARES or w.neighbours.connected.is_empty()
		row.add_child(buy)
		var sell: Button = UiTheme.button("Sell one", func() -> void: _lend("sell", venture, 0))
		sell.disabled = owned <= 0
		row.add_child(sell)
		_deals_box.add_child(row)


func _lend(what: String, who: String, amount: int) -> void:
	_sim_world.command_bus.lend(what, who, amount)
	_refresh_deals()


## One button for each side of the map that can still grow, with the price or the reason.
func _refresh_land() -> void:
	for c: Node in _land_box.get_children():
		_land_box.remove_child(c)
		c.queue_free()
	var w: SimWorld = _sim_world
	var km: float = w.terrain.tile_size / 1000.0
	_land_box.add_child(_wrapped("Your map is %.0f x %.0f km. You can buy a strip 1 km deep along one side, up to %s. Roads, power lines and pipes that reach that edge carry on to the new one. Buying can't be undone." % [w.width * km, w.height * km, "6 km" if w.wide.land_from_region and w.wide.region_land_version == RegionLand.NATURAL_VERSION else "4 km"], UiTheme.MUTED))
	var region: RegionMap = RegionMap.load_or_create(w.wide.region_seed) if w.wide.land_from_region else null
	for info: Dictionary in MapGrowth.sides_summary(w, region):
		var side: String = str(info["side"])
		var why: String = str(info["reason"])
		var chosen: String = side
		var btn: Button = UiTheme.button("Buy land to the %s for %s" % [side, UiTheme.money(int(info["price"]))], func() -> void: land_requested.emit(chosen))
		btn.disabled = not bool(info["can_buy"])
		_land_box.add_child(btn)
		if why != "":
			var note: String = why
			if bool(info["blocked_by_city"]):
				note += ". Growth stops here — you can buy another highway or railway connection to the %s edge in World -> Region instead." % side
			_land_box.add_child(_wrapped(note, UiTheme.MUTED))


## The answer first: what last month brought. Under it what came in and what went out, with taxes beside it.
func _build_money(page: VBoxContainer) -> void:
	_result_caption = _money_label("Last month", 14, true)
	page.add_child(_result_caption)
	_result = UiTheme.label("", UiTheme.FONT_HERO)
	page.add_child(_result)
	_result_note = _money_label("", 14, true)
	page.add_child(_result_note)
	_cash_warning = _wrapped("", UiTheme.WARN)
	_cash_warning.add_theme_font_size_override("font_size", UiTheme.FONT_BODY)
	_cash_warning.visible = false
	page.add_child(_cash_warning)
	page.add_child(_gap(8))

	var breakdown := HBoxContainer.new()
	breakdown.add_theme_constant_override("separation", UiTheme.SPACE_18)
	page.add_child(breakdown)
	var overview := VBoxContainer.new()
	overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	breakdown.add_child(overview)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", UiTheme.SPACE_18)
	overview.add_child(columns)
	_income_rows = _money_column(columns, "Money in")
	_cost_rows = _money_column(columns, "Money out")
	var regular_income: Array[String] = ["Taxes", "Stamp duty", "Mines, factories and fuel", "Buses, trams and trains", "Highway tolls", "Specialities", "Mega projects", "Loans and shares"]
	for row_name: String in regular_income:
		_add_money_row(row_name, _income_rows)
	for row_name: String in ["Deals with neighbours", "Running costs of departments", "City staff", "Road repairs", "City rules", "Heritage buildings", "Loan repayments"]:
		_add_money_row(row_name, _cost_rows)
	_zero_income = _money_label("", 13, true)
	_income_rows.add_child(_zero_income)
	_zero_cost = _money_label("", 13, true)
	_cost_rows.add_child(_zero_cost)
	_build_taxes(breakdown)

	overview.add_child(_gap(16))
	overview.add_child(_money_label("Money in the bank over the next year", 17))
	_forecast_note = _money_label("", 13, true)
	overview.add_child(_forecast_note)
	_forecast = ForecastChart.new()
	_forecast.custom_minimum_size = Vector2(0, 76)
	overview.add_child(_forecast)


func _money_label(words: String, font_size: int, muted: bool = false) -> Label:
	var label: Label = UiTheme.label(words, font_size, UiTheme.MUTED if muted else UiTheme.TEXT)
	var labels: Array[Label] = _muted_money_labels if muted else _money_labels
	labels.append(label)
	return label


func _money_column(parent: Control, heading: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", UiTheme.SPACE_8)
	parent.add_child(column)
	column.add_child(_money_label(heading, 17))
	return column


func _add_money_row(row_name: String, column: VBoxContainer) -> void:
	var entry := VBoxContainer.new()
	entry.set_meta("income", column == _income_rows)
	column.add_child(entry)
	_money_rows[row_name] = entry
	var row := HBoxContainer.new()
	entry.add_child(row)
	var label: Label = _money_label(row_name, 13)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var amount: Label = UiTheme.label("", UiTheme.FONT_SMALL)
	row.add_child(amount)
	_amounts[row_name] = amount
	var bar := AmountBar.new()
	bar.custom_minimum_size = Vector2(0, 4)
	entry.add_child(bar)
	_amount_bars[row_name] = bar


func _build_taxes(parent: HBoxContainer) -> void:
	_tax_card = PanelContainer.new()
	_tax_card.custom_minimum_size.x = 282
	_tax_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	parent.add_child(_tax_card)
	var taxes := VBoxContainer.new()
	taxes.add_theme_constant_override("separation", UiTheme.SPACE_6)
	_tax_card.add_child(taxes)
	taxes.add_child(_money_label("Taxes", 17))
	taxes.add_child(_money_label("Choose income group", 13))
	_tax_group = OptionButton.new()
	_tax_group.name = "TaxIncomeGroup"
	_tax_group.custom_minimum_size.y = 38
	_tax_group.tooltip_text = "Choose a wealth group, then change its Homes, Shops or Industry rate."
	_tax_group.add_item("All income groups")
	for group: String in WEALTH:
		_tax_group.add_item(group)
	_tax_group.item_selected.connect(_show_tax_group)
	UiTheme.enable_keyboard(_tax_group)
	taxes.add_child(_tax_group)
	_tax_scope = _money_label("", 13, true)
	_tax_scope.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	taxes.add_child(_tax_scope)
	var advice: Label = _money_label("Up to 10% nobody minds. Every point above that empties about 1 in 30 buildings that pay it.", 13, true)
	advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	taxes.add_child(advice)
	for c: Dictionary in CATEGORIES:
		var cat: int = int(c["cat"])
		taxes.add_child(_gap(4))
		var head := HBoxContainer.new()
		var name_label: Label = _money_label(str(c["label"]), 14)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(name_label)
		var rate: Label = _money_label("", 18)
		head.add_child(rate)
		taxes.add_child(head)
		var slider := HSlider.new()
		slider.custom_minimum_size.y = 26
		slider.max_value = 20.0
		slider.step = 1.0
		slider.tooltip_text = "Sets the same rate for all three wealth levels"
		slider.value_changed.connect(_set_category_tax.bind(cat))
		UiTheme.enable_keyboard(slider)
		taxes.add_child(slider)
		_tax_totals.append({"category": cat, "rate": rate, "slider": slider})
		var earned: Label = _money_label("", 13, true)
		_tax_income_labels.append(earned)
		var wealth := VBoxContainer.new()
		wealth.visible = false
		_wealth_controls.append(wealth)
		taxes.add_child(wealth)
		for tier: int in range(1, 4):
			wealth.add_child(_make_tax_row(cat, tier))
		taxes.add_child(earned)
	var separate: Label = _money_label("Offices and farming have separate rates. Click the demand bars to change them.", 12, true)
	separate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	taxes.add_child(separate)
	_show_tax_group(0)


func _show_tax_group(group: int) -> void:
	if group < 0 or group > WEALTH.size():
		return
	_tax_group.select(group)
	_tax_scope.text = "Changing a slider sets all three wealth rates in that category." if group == 0 else "Editing %s only. Other wealth rates stay unchanged." % WEALTH[group - 1].to_lower()
	for i: int in range(_tax_totals.size()):
		var category: Dictionary = _tax_totals[i]
		(category["rate"] as Label).visible = group == 0
		(category["slider"] as HSlider).visible = group == 0
		var controls: VBoxContainer = _wealth_controls[i]
		controls.visible = group > 0
		for tier: int in range(1, controls.get_child_count() + 1):
			(controls.get_child(tier - 1) as Control).visible = tier == group


func _refresh_tax_totals() -> void:
	for total: Dictionary in _tax_totals:
		var cat: int = int(total["category"])
		var base: float = _sim_world.demand_model.get_tax_rate(cat, 2)
		var mixed: bool = not is_equal_approx(base, _sim_world.demand_model.get_tax_rate(cat, 1)) or not is_equal_approx(base, _sim_world.demand_model.get_tax_rate(cat, 3))
		(total["slider"] as HSlider).set_value_no_signal(base)
		(total["rate"] as Label).text = "Mixed" if mixed else "%d%%" % int(base)


func _set_category_tax(rate: float, cat: int) -> void:
	for tier: int in range(1, 4):
		_sim_world.command_bus.set_tax_rate(cat, tier, rate)
		var actual: float = _sim_world.demand_model.get_tax_rate(cat, tier)
		(_sliders[[cat, tier]] as HSlider).set_value_no_signal(actual)
		(_percents[[cat, tier]] as Label).text = "%d%%" % int(actual)
	_refresh_tax_totals()


func _gap(height: int) -> Control:
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func _build_departments(page: VBoxContainer) -> void:
	_utility_box = VBoxContainer.new()
	page.add_child(_utility_box)
	page.add_child(_wrapped("How much to spend on each department. Less money saves cash but weakens the service. More money makes it work a little better.", UiTheme.MUTED))
	for d: String in BudgetSystem.DEPARTMENTS:
		page.add_child(_gap(2))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", UiTheme.SPACE_12)
		page.add_child(row)
		var name_label: Label = UiTheme.label(str(DEPARTMENT_LABELS.get(d, d)), UiTheme.FONT_EMPHASIS)
		name_label.custom_minimum_size = Vector2(150, 0)
		row.add_child(name_label)
		var slider: HSlider = HSlider.new()
		slider.min_value = BudgetSystem.FUNDING_MIN * 100.0
		slider.max_value = BudgetSystem.FUNDING_MAX * 100.0
		slider.step = 5.0
		slider.custom_minimum_size = Vector2(200, 20)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.focus_mode = Control.FOCUS_NONE
		row.add_child(slider)
		var pct: Label = UiTheme.label("100%", UiTheme.FONT_BODY)
		pct.custom_minimum_size = Vector2(44, 0)
		row.add_child(pct)
		var cost: Label = UiTheme.label("", UiTheme.FONT_BODY, UiTheme.MUTED)
		cost.custom_minimum_size = Vector2(120, 0)
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(cost)
		var note: Label = UiTheme.label("", UiTheme.FONT_CAPTION, UiTheme.MUTED)
		page.add_child(note)
		var dept: String = d
		slider.value_changed.connect(func(v: float) -> void:
			pct.text = "%d%%" % roundi(v)
			if _sim_world != null:
				_sim_world.command_bus.set_funding(dept, v / 100.0)
				_show_note(note, dept, v / 100.0))
		_dept_rows[d] = {"slider": slider, "cost": cost, "pct": pct, "note": note}
	page.add_child(HSeparator.new())
	_response_box = VBoxContainer.new()
	page.add_child(_response_box)


## The words under a department: amber once the cut can be felt.
func _show_note(note: Label, department: String, level: float) -> void:
	note.text = _funding_note(department, level)
	note.visible = level < 0.95 or level >= 1.1
	note.add_theme_color_override("font_color", UiTheme.WARN if level < 0.95 else UiTheme.MUTED)


func _make_tax_row(cat: int, tier: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.SPACE_10)
	var slider: HSlider = HSlider.new()
	slider.custom_minimum_size = Vector2(120, 20)
	slider.tooltip_text = "%s: %s tax rate only" % [CATEGORIES[cat - 1]["label"], WEALTH[tier - 1]]
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.enable_keyboard(slider)
	slider.max_value = 20.0
	slider.step = 1.0
	var percent: Label = _money_label("", 14)
	percent.custom_minimum_size = Vector2(42, 0)
	slider.value_changed.connect(func(val: float) -> void:
		percent.text = "%d%%" % int(val)
		if _sim_world != null:
			_sim_world.command_bus.set_tax_rate(cat, tier, val)
			_refresh_tax_totals())
	row.add_child(slider)
	row.add_child(percent)
	_sliders[[cat, tier]] = slider
	_percents[[cat, tier]] = percent
	return row

## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel


func close() -> void:
	if _panel != null:
		_panel.visible = false


## How big one amount is, next to the biggest one.
class AmountBar extends Control:
	var amount: int = 0
	var most: int = 1

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.HAIRLINE)
		if amount != 0:
			draw_rect(Rect2(0, 0, maxf(2.0, size.x * absf(float(amount)) / float(most)), size.y), UiTheme.GOOD if amount > 0 else UiTheme.BAD)


## A line chart of the money in the bank for the next months.
class ForecastChart extends Control:
	var values: PackedInt32Array = PackedInt32Array()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.WELL)
		if values.size() < 2:
			return
		var lo: int = values[0]
		var hi: int = values[0]
		for v: int in values:
			lo = mini(lo, v)
			hi = maxi(hi, v)
		lo = mini(lo, 0)
		var span: float = maxf(1.0, float(hi - lo))
		var pad: float = 8.0
		var font: Font = UiTheme.FONT
		# The amounts stand left of the line, so that a flat line does not run through them.
		var left: float = pad * 2.0 + maxf(font.get_string_size(UiTheme.money(hi), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x, font.get_string_size(UiTheme.money(lo), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x)
		if lo < 0:
			var zero_y: float = size.y - pad - float(0 - lo) / span * (size.y - pad * 2.0)
			draw_line(Vector2(left, zero_y), Vector2(size.x, zero_y), Color(1, 0.4, 0.35, 0.5), 1.0)
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(values.size()):
			var x: float = left + float(i) / float(values.size() - 1) * (size.x - pad - left)
			var y: float = size.y - pad - float(values[i] - lo) / span * (size.y - pad * 2.0)
			pts.append(Vector2(x, y))
		var up: bool = values[values.size() - 1] >= values[0]
		draw_polyline(pts, UiTheme.GOOD if up else UiTheme.BAD, 2.0, true)
		draw_string(font, Vector2(pad, 14), UiTheme.money(hi), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiTheme.MUTED)
		draw_string(font, Vector2(pad, size.y - 3), UiTheme.money(lo), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiTheme.MUTED)


## Plain farming summary under the Specialities list. Data: FarmReport.describe().
func _refresh_farm() -> void:
	if _farm_box == null or _sim_world == null:
		return
	for c: Node in _farm_box.get_children():
		_farm_box.remove_child(c)
		c.queue_free()
	var r: Dictionary = FarmReport.describe(_sim_world)
	_farm_box.add_child(UiTheme.label("Farming town", UiTheme.FONT_SECTION, UiTheme.TEXT))
	var inc: Dictionary = r["income"] as Dictionary
	var lines: Array[String] = [
		"%d farms on %d tiles, %d farm jobs" % [r["farms"], r["farm_tiles"], r["jobs"]],
		"Crops grown %d, packed %d, eaten here %d, sold out of town %d (crates a month)" % [roundi(r["crops"]), roundi(r["packed"]), roundi(r["eaten_here"]), roundi(r["sold_out"])],
		"Townsfolk fed from local food: %d%% (need %d crates)" % [roundi(float(r["fed_share"]) * 100.0), roundi(r["need"])],
		"Farm money: %s from farmland, %s from food sales (%d%% of income)" % [UiTheme.money(float(inc["farm_land"])), UiTheme.money(float(inc["food_sales"])), roundi(float(r["income_share"]) * 100.0)],
	]
	for l: String in lines:
		var lab: Label = UiTheme.label(l, UiTheme.FONT_BODY, UiTheme.TEXT)
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_farm_box.add_child(lab)
	var p: String = str(r["problem"])
	if p != "":
		var pl: Label = UiTheme.label("Problem: " + p, UiTheme.FONT_BODY, UiTheme.BAD)
		pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_farm_box.add_child(pl)
	var n: Label = UiTheme.label("Next: " + str(r["next_step"]), UiTheme.FONT_BODY, UiTheme.MUTED)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_farm_box.add_child(n)
	_farm_box.add_child(HSeparator.new())
