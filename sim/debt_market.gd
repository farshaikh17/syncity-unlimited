class_name DebtMarket
extends RefCounted
## Money in depth, part two: city bonds, paying debt back early, and a way out of a debt spiral.
## Bonds are cheaper and longer than the City Hall loans, but a city has to be big enough to sell them.
## Screens: describe(world) gives everything to show; act(world, what, value) does it (or CommandBus.debt).

const BOND_SIZES: Array[int] = [100000, 250000, 500000]
const BOND_MONTHS: int = 240
const BOND_INTEREST: float = 0.20
const MAX_BONDS: int = 3
## A city must have this many people to sell any bond, and can owe at most this much per person in bonds.
const BOND_MIN_PEOPLE: int = 1000
const BOND_PER_PERSON: int = 150
## Restructuring: every loan and bond becomes one long loan. The bank takes this share of the debt as a fee.
const RESTRUCTURE_FEE: float = 0.03
const RESTRUCTURE_MONTHS: int = 240
const RESTRUCTURE_COOLDOWN: int = 36
## Paying off early costs the money still to be repaid, less the interest not yet earned by the bank.


static func bond_principal(b: BudgetSystem) -> int:
	var n: int = 0
	for bond: Dictionary in b.bonds:
		n += int(bond["amount"])
	return n


## Why no bond of this size can be sold now, or "".
static func bond_refusal(world: SimWorld, amount: int) -> String:
	var b: BudgetSystem = world.budget
	if b.bankruptcy_triggered:
		return "No one buys bonds from a city the state has given up on"
	if not BOND_SIZES.has(amount):
		return "No such bond"
	if b.bonds.size() >= MAX_BONDS:
		return "%d bonds at a time are enough" % MAX_BONDS
	if world.demand_model.pop_total < BOND_MIN_PEOPLE:
		return "Investors want a city of %d people before they buy bonds" % BOND_MIN_PEOPLE
	if bond_principal(b) + amount > world.demand_model.pop_total * BOND_PER_PERSON:
		return "The city is too small for that much more bond debt"
	return ""


## What paying a loan or bond off today costs.
static func payoff_cost(debt: Dictionary, default_rate: float) -> int:
	var rate: float = float(debt.get("rate", default_rate))
	return ceili(float(int(debt["monthly"]) * int(debt["months_left"])) / (1.0 + rate))


## Why the city can't restructure now, or "".
static func restructure_refusal(world: SimWorld) -> String:
	var b: BudgetSystem = world.budget
	if b.loans.size() + b.bonds.size() < 2 and not (b.loans.size() + b.bonds.size() == 1 and b.months_in_bankruptcy > 0):
		return "There is nothing to combine"
	var months: int = b.cash_months(world)
	var in_trouble: bool = b.months_in_bankruptcy > 0 or (months >= 0 and months <= 3)
	if not in_trouble:
		return "The bank only talks to a city that is in trouble"
	if world.month_count - b.last_restructure_month < RESTRUCTURE_COOLDOWN:
		return "The bank agreed to this recently; try again in %d months" % (RESTRUCTURE_COOLDOWN - (world.month_count - b.last_restructure_month))
	return ""


## Everything a screen needs: {"bonds": [...], "loans": [...], "can_restructure": bool, "restructure_note": String,
## "bond_offers": [{"amount", "monthly", "refusal"}], "restructure_monthly": int, "debt_total": int}.
static func describe(world: SimWorld) -> Dictionary:
	var b: BudgetSystem = world.budget
	var offers: Array[Dictionary] = []
	for amount: int in BOND_SIZES:
		offers.append({"amount": amount, "monthly": monthly_of(amount, BOND_INTEREST, BOND_MONTHS), "refusal": bond_refusal(world, amount)})
	var rows_l: Array[Dictionary] = []
	for i: int in b.loans.size():
		var l: Dictionary = b.loans[i]
		rows_l.append({"index": i, "amount": int(l["amount"]), "monthly": int(l["monthly"]), "months_left": int(l["months_left"]), "payoff": payoff_cost(l, BudgetSystem.LOAN_INTEREST)})
	var rows_b: Array[Dictionary] = []
	for i: int in b.bonds.size():
		var d: Dictionary = b.bonds[i]
		rows_b.append({"index": i, "amount": int(d["amount"]), "monthly": int(d["monthly"]), "months_left": int(d["months_left"]), "payoff": payoff_cost(d, BOND_INTEREST)})
	var why: String = restructure_refusal(world)
	var total: int = b.debt_left()
	return {"bonds": rows_b, "loans": rows_l, "bond_offers": offers, "can_restructure": why.is_empty(), "restructure_note": why,
		"restructure_monthly": ceili(float(total) * (1.0 + RESTRUCTURE_FEE) / float(RESTRUCTURE_MONTHS)), "debt_total": total}


static func monthly_of(amount: int, interest: float, months: int) -> int:
	return ceili(float(amount) * (1.0 + interest) / float(months))


## Does one action. Returns why it can't, or "".
static func act(world: SimWorld, what: String, value: int = 0) -> String:
	var b: BudgetSystem = world.budget
	match what:
		"bond":
			var why: String = bond_refusal(world, value)
			if not why.is_empty():
				return why
			b.bonds.append({"amount": value, "monthly": monthly_of(value, BOND_INTEREST, BOND_MONTHS), "months_left": BOND_MONTHS, "rate": BOND_INTEREST})
			world.funds += value
			return ""
		"repay_loan", "repay_bond":
			var list: Array[Dictionary] = b.loans if what == "repay_loan" else b.bonds
			if value < 0 or value >= list.size():
				return "No such debt"
			var cost: int = payoff_cost(list[value], BudgetSystem.LOAN_INTEREST if what == "repay_loan" else BOND_INTEREST)
			if world.funds < cost:
				return "Paying this off costs %d" % cost
			world.funds -= cost
			list.remove_at(value)
			return ""
		"restructure":
			var refusal: String = restructure_refusal(world)
			if not refusal.is_empty():
				return refusal
			var owed: int = ceili(float(b.debt_left()) * (1.0 + RESTRUCTURE_FEE))
			b.loans.clear()
			b.bonds.clear()
			b.loans.append({"amount": owed, "monthly": ceili(float(owed) / float(RESTRUCTURE_MONTHS)), "months_left": RESTRUCTURE_MONTHS, "rate": 0.0})
			b.last_restructure_month = world.month_count
			# The state sees a plan: half the bad months are forgiven.
			b.months_in_bankruptcy = b.months_in_bankruptcy / 2
			b.bankruptcy_triggered = false
			return ""
	return "Unknown action"
