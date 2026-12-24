class_name Lending
extends RefCounted
## Money working away from home (V3-214): loans to neighbouring cities, which now and then pay late, and shares in
## ventures of the region, which pay more in good months than in bad. Both need a road to another city.

const SIZES: Array[int] = [100000, 500000, 2000000]
const MONTHS: int = 60
## What the borrower pays on top, over the whole loan.
const INTEREST: float = 0.25
const MAX_LOANS: int = 6
const LATE_CHANCE: float = 0.02
## Charged once on a month paid late.
const LATE_FEE: float = 0.05
const VENTURES: Dictionary = {
	"rail": {"name": "Regional Railway", "text": "Trains between the cities."},
	"harbour": {"name": "Harbour Company", "text": "Docks and warehouses on the coast."},
	"wind": {"name": "Wind Cooperative", "text": "Turbines on the hills."},
}
const SHARE: int = 250000
const MAX_SHARES: int = 20
## A share pays between these each month.
const YIELD_LOW: float = 0.004
const YIELD_HIGH: float = 0.012
## Selling a share back returns this much of it.
const RESALE: float = 0.9

## {"to": city, "amount": lent, "monthly": due, "left": payments still to come, "late": months paid late}
@export var loans: Array[Dictionary] = []
@export var shares: Dictionary = {} # venture id -> count
var last_income: int = 0
var last_late: String = ""


static func monthly_of(amount: int) -> int:
	return ceili(float(amount) * (1.0 + INTEREST) / float(MONTHS))


func lent_out() -> int:
	var n: int = 0
	for l: Dictionary in loans:
		n += int(l["monthly"]) * int(l["left"])
	return n


## Cities that would borrow: those a road reaches.
static func borrowers(world: SimWorld) -> Array[String]:
	var out: Array[String] = []
	for side: String in world.neighbours.connected:
		out.append(str(world.neighbours.city_names.get(side, side)))
	return out


## Lends, buys or sells a share. Returns why it can't, or "".
func act(world: SimWorld, what: String, who: String, amount: int = 0) -> String:
	if what == "sell":
		if int(shares.get(who, 0)) <= 0:
			return "You own no share of it"
		shares[who] = int(shares[who]) - 1
		world.funds += roundi(float(SHARE) * RESALE)
		return ""
	if world.neighbours.connected.is_empty():
		return "Build a road to a neighbouring city first"
	if what == "lend":
		if not SIZES.has(amount) or not borrowers(world).has(who):
			return "They are not asking for that"
		if loans.size() >= MAX_LOANS:
			return "%d loans at a time are enough" % MAX_LOANS
		if world.funds < amount:
			return "Not enough money"
		world.funds -= amount
		loans.append({"to": who, "amount": amount, "monthly": monthly_of(amount), "left": MONTHS, "late": 0})
		return ""
	if what == "invest":
		if not VENTURES.has(who):
			return "Unknown venture"
		if int(shares.get(who, 0)) >= MAX_SHARES:
			return "No more shares for sale"
		if world.funds < SHARE:
			return "Not enough money"
		world.funds -= SHARE
		shares[who] = int(shares.get(who, 0)) + 1
		return ""
	return "Unknown action"


## One month of repayments and earnings. Returns the money that came in.
func step_month(world: SimWorld) -> int:
	var income: int = 0
	last_late = ""
	for i: int in range(loans.size() - 1, -1, -1):
		var l: Dictionary = loans[i]
		if world.rng.randf() < LATE_CHANCE:
			# The payment comes a month later, with something on top.
			l["late"] = int(l["late"]) + 1
			l["monthly_extra"] = int(l.get("monthly_extra", 0)) + ceili(float(l["monthly"]) * LATE_FEE)
			last_late = str(l["to"])
			continue
		income += int(l["monthly"])
		l["left"] = int(l["left"]) - 1
		if int(l["left"]) <= 0:
			income += int(l.get("monthly_extra", 0))
			loans.remove_at(i)
	for id: String in VENTURES.keys():
		var n: int = int(shares.get(id, 0))
		if n > 0:
			income += roundi(float(n * SHARE) * world.rng.randf_range(YIELD_LOW, YIELD_HIGH))
	last_income = income
	return income
