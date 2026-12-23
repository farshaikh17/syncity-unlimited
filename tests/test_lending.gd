class_name TestLending
extends RefCounted
## Lending to other cities and investing in the region (V3-214).


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	w.funds = 5000000
	w.neighbours.connected.clear()
	check.call(not w.command_bus.lend("invest", "rail"), "Lending: needs a road to another city")
	w.neighbours.city_names["west"] = "Millbrook"
	w.neighbours.connected.append("west")
	check.call(not w.command_bus.lend("lend", "Nowhere", 100000), "Lending: only to a city a road reaches")
	check.call(w.command_bus.lend("lend", "Millbrook", 500000) and w.funds == 4500000, "Lending: the money goes out")
	var got: int = 0
	var late: int = 0
	var months: int = 0
	while not w.lending.loans.is_empty() and months < 200:
		got += w.lending.step_month(w)
		late += 1 if w.lending.last_late != "" else 0
		months += 1
	check.call(months == 60 + late, "Lending: repaid in five years, plus a month for each late one (%d months, %d late)" % [months, late])
	check.call(got >= Lending.monthly_of(500000) * 60 and got >= 625000, "Lending: comes back with interest (%d)" % got)
	var seen_late: bool = false
	for i: int in range(6):
		w.command_bus.lend("lend", "Millbrook", 100000)
	for i: int in range(55):
		w.lending.step_month(w)
		seen_late = seen_late or w.lending.last_late != ""
	check.call(seen_late, "Lending: now and then a payment is late")
	check.call(not w.command_bus.lend("lend", "Millbrook", 100000), "Lending: not more than six at a time")
	var before: int = w.funds
	check.call(w.command_bus.lend("invest", "harbour") and w.funds == before - Lending.SHARE, "Lending: a share is bought")
	w.lending.loans.clear()
	var earned: int = w.lending.step_month(w)
	check.call(earned >= 1000 and earned <= 3000, "Lending: a share pays each month (%d)" % earned)
	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(again.lending.shares == w.lending.shares, "Lending: saved")
	before = w.funds
	check.call(w.command_bus.lend("sell", "harbour") and w.funds == before + 225000, "Lending: and can be sold back")
	check.call(not w.command_bus.lend("sell", "harbour"), "Lending: only what you own")
