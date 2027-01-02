class_name CashWarning
extends RefCounted
## A live estimate, not a promise: uses the same forecast as City Hall.
## Recommendations are based on current costs, actual income and available loan terms.

static func describe(world: SimWorld) -> Dictionary:
	var b: BudgetSystem = world.budget
	var months: int = b.cash_months(world)
	if months < 0:
		return {}
	var title: String = "The city is in debt" if world.funds < 0 else ("No money left" if months == 0 else "Money may run out in %d month%s" % [months, "" if months == 1 else "s"])
	var actions: Array[String] = best_actions(world, months)
	var text: String = "%s in the bank. Last month: %s. Forecast includes scheduled loan payments." % [UiTheme.money(world.funds), UiTheme.money(b.last_net)]
	if months == 0:
		text = "There are 0 months of cash left."
	for i: int in actions.size():
		text += "\n%d. %s" % [i + 1, actions[i]]
	return {"id": "debt" if world.funds < 0 else "money", "title": title, "text": text, "months": months, "actions": actions, "level": BudgetSystem.cash_risk_level(months)}


## First reduce recurring costs; then improve income; then protect remaining cash.
## Do not pretend that cutting a department or raising a tax will have a known total effect.
static func best_actions(world: SimWorld, months: int) -> Array[String]:
	var b: BudgetSystem = world.budget
	var out: Array[String] = []
	var cost: int = 0
	var policy_name: String = ""
	for id: String in world.policies.active:
		var def: Dictionary = world.policies.get_def(id)
		var price: int = PolicySystem.monthly_cost_of(def, world.demand_model.pop_total)
		if price > cost:
			cost = price
			policy_name = str(def.get("label", def.get("name", id.capitalize())))
	var dept: String = ""
	var saving: int = 0
	var new_funding: float = 0.0
	for id: String in BudgetSystem.DEPARTMENTS:
		var level: float = b.get_funding(id)
		var reduced: float = maxf(BudgetSystem.FUNDING_MIN, level - 0.1)
		var difference: int = b.department_cost(world, id) - b.department_cost(world, id, reduced)
		if difference > saving:
			dept = id
			saving = difference
			new_funding = reduced
	if not policy_name.is_empty() and cost >= saving:
		out.append("Review %s in City Hall Policies (%s/month); switch it off if its benefits are not needed." % [policy_name, UiTheme.money(cost)])
	elif not dept.is_empty():
		out.append("Review %s funding in City Hall: %d%% to %d%% saves %s/month at today's assets. Check coverage before cutting." % [dept, roundi(b.get_funding(dept) * 100), roundi(new_funding * 100), UiTheme.money(saving)])
	else:
		out.append("Avoid adding new services with running costs until the budget recovers.")
	var largest: int = 0
	var cat: int = -1
	for i: int in b.last_tax_by_cat.size():
		var can_raise: bool = false
		for tier: int in range(1, 4):
			can_raise = can_raise or world.demand_model.get_tax_rate(i + 1, tier) < 20.0
		if can_raise and b.last_tax_by_cat[i] > largest:
			largest = b.last_tax_by_cat[i]
			cat = i
	if cat >= 0:
		out.append("Review %s tax in City Hall (%s collected last month); raise it a little only if demand can bear it." % [["home", "shop", "industry"][cat], UiTheme.money(largest)])
	else:
		out.append("Grow the tax base: zone homes and jobs beside existing roads and available utilities before expanding the network.")
	if months <= 3 and not b.bankruptcy_triggered and b.loans.size() < BudgetSystem.MAX_LOANS:
		var amount: int = BudgetSystem.LOAN_SIZES[0]
		out.append("If cash is urgent, a %s loan is available in City Hall Loans (%s/month repayment); use only as a bridge." % [UiTheme.money(amount), UiTheme.money(BudgetSystem.loan_monthly(amount, b.next_interest()))])
	else:
		out.append("Pause optional construction and land purchases until monthly income covers running costs.")
	# Second-stage help from DebtMarket: cheaper bonds for a big city, and one long loan instead of many when in trouble.
	if DebtMarket.restructure_refusal(world).is_empty():
		out.append("The bank will combine your debts into one long loan with a smaller monthly bill (City Hall, Loans, Restructure debt); it takes a small fee.")
	elif months <= 6 and world.demand_model.pop_total >= DebtMarket.BOND_MIN_PEOPLE and DebtMarket.bond_refusal(world, DebtMarket.BOND_SIZES[0]).is_empty():
		out.append("A city bond raises money more cheaply than a loan (City Hall, Loans, Bonds).")
	return out
