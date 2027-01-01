class_name TestDebtMarket
extends RefCounted
## Bonds, early repayment, restructuring and the tax table by zone and wealth.


static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(42, 32, 32)
	var b: BudgetSystem = w.budget
	w.funds = 1000
	check.call(not w.command_bus.debt("bond", 100000), "Bonds: a tiny city can't sell any")
	check.call(w.last_action_error.contains("1000 people"), "Bonds: the refusal says why")
	w.demand_model.pop_total = 5000
	check.call(w.command_bus.debt("bond", 250000) and w.funds == 251000 and b.bonds.size() == 1, "Bonds: the money comes in")
	var monthly: int = int(b.bonds[0]["monthly"])
	check.call(monthly == ceili(250000.0 * 1.2 / 240.0), "Bonds: 20%% over twenty years (%d a month)" % monthly)
	check.call(b.debt_left() == monthly * 240, "Bonds count in the debt left")
	check.call(DebtMarket.describe(w)["bonds"].size() == 1, "Bonds: the screen data lists it")
	# The monthly bill includes the bond, and the forecast knows it.
	var fc_before: PackedInt32Array = b.forecast(w, 3)
	b.step_month(w)
	check.call(b.last_loan_cost >= monthly and b.bonds[0]["months_left"] == 239, "Bonds: paid every month")
	check.call(b.forecast(w, 3).size() == 3 and fc_before.size() == 3, "Bonds: forecast still works")
	# Early repayment.
	var cost: int = DebtMarket.payoff_cost(b.bonds[0], DebtMarket.BOND_INTEREST)
	w.funds = cost - 1
	check.call(not w.command_bus.debt("repay_bond", 0), "Repay: not without the money")
	w.funds = cost + 5
	check.call(w.command_bus.debt("repay_bond", 0) and b.bonds.is_empty() and w.funds == 5, "Repay: a bond can be paid off (%d)" % cost)
	check.call(cost < monthly * 239, "Repay: cheaper than paying on")
	# Loans, trouble, restructuring.
	w.funds = 0
	b.take_loan(w, 60000)
	b.take_loan(w, 60000)
	check.call(not w.command_bus.debt("restructure"), "Restructure: not while all is well")
	w.funds = -5000
	b.months_in_bankruptcy = 8
	var owed: int = b.debt_left()
	check.call(DebtMarket.describe(w)["can_restructure"], "Restructure: offered in trouble")
	check.call(w.command_bus.debt("restructure") and b.loans.size() == 1 and b.bonds.is_empty(), "Restructure: one loan instead")
	check.call(b.debt_left() >= owed and b.debt_left() <= int(owed * 1.04) + 240, "Restructure: the bank takes a small fee (%d to %d)" % [owed, b.debt_left()])
	check.call(b.months_in_bankruptcy == 4, "Restructure: the state forgives half the bad months")
	check.call(int(b.loans[0]["monthly"]) < 2 * BudgetSystem.loan_monthly(60000, 0.4), "Restructure: the monthly bill is lower")
	check.call(not w.command_bus.debt("restructure"), "Restructure: not again at once")
	# Tax table by zone and wealth.
	var tw: SimWorld = TestMapGrowth._town()
	tw.budget.step_month(tw)
	var table: Array[Dictionary] = tw.budget.income_table()
	var sum: int = 0
	for row: Dictionary in table:
		sum += int(row["amount"])
	check.call(table.size() == 9 and absi(sum - tw.budget.last_tax_income) <= 9, "Income table adds up to the tax income (%d of %d)" % [sum, tw.budget.last_tax_income])
	# Saved and reloaded, old saves without the new fields load.
	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(again.budget.loans.size() == 1 and again.budget.last_restructure_month == w.budget.last_restructure_month, "Debt: saved")
	var d: Dictionary = SaveLoad.save_to_dict(w)
	(d["runtime"]["budget"] as Dictionary).erase("bonds")
	(d["runtime"]["budget"] as Dictionary).erase("last_tax_grid")
	var old: SimWorld = SaveLoad.load_from_dict(d)
	check.call(old.budget.bonds.is_empty() and old.budget.last_tax_grid.size() == 9, "Debt: an old save without bonds loads")
