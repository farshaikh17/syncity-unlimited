extends RefCounted

static func _sum_good(city_stocks: Dictionary, good: String) -> int:
	var total: int = 0
	for city: Variant in city_stocks.keys():
		var s: Variant = city_stocks[city]
		if s is Dictionary:
			total += int((s as Dictionary).get(good, 0))
	return total

static func _sum_money(city_money: Dictionary) -> int:
	var total: int = 0
	for city: Variant in city_money.keys():
		total += int(city_money[city])
	return total

static func run(assert_fn: Callable) -> void:
	_test_actual_delivery_rows(assert_fn)
	_test_deals_tick_prices_once(assert_fn)
	var td: TradeDeals = TradeDeals.new()
	assert_fn.call(td.create_deal("A", "A", "power", 100) == "", "self-trade rejected")
	assert_fn.call(td.create_deal("", "B", "power", 100) == "", "empty seller rejected")
	assert_fn.call(td.create_deal("A", "B", "gold", 100) == "", "unknown good rejected")
	assert_fn.call(td.create_deal("A", "B", "power", 0) == "", "zero amount rejected")
	assert_fn.call(td.create_deal("A", "B", "power", -50) == "", "negative amount rejected")
	assert_fn.call(td.create_deal("A", "B", "power", 2000000000) == "", "above MAX_DEAL_AMOUNT rejected")

	var d1: String = td.create_deal("A", "B", "power", 100, 0)
	var d2: String = td.create_deal("A", "C", "power", 100, 0)
	var d3: String = td.create_deal("A", "D", "power", 60, 5)
	assert_fn.call(not d1.is_empty() and not d2.is_empty() and not d3.is_empty(), "valid deals created")
	assert_fn.call(td.get_city_deals("A").size() == 3 and td.get_city_deals("B").size() == 1, "get_city_deals filters correctly")

	var stocks: Dictionary = {"A": {"power": 150}, "B": {"power": 0}, "C": {"power": 0}, "D": {"power": 0}}
	var money: Dictionary = {"A": 1000, "B": 5000, "C": 5000, "D": 5000}
	var prices: Dictionary = {"power": 10.0}
	var p_before: int = _sum_good(stocks, "power")
	var m_before: int = _sum_money(money)
	var rep1: Dictionary = td.step_month(stocks, money, prices)
	assert_fn.call(int((stocks["D"] as Dictionary)["power"]) == 60 and int((stocks["B"] as Dictionary)["power"]) == 90 and int((stocks["C"] as Dictionary)["power"]) == 0, "priority then FCFS allocation")
	assert_fn.call(int((stocks["A"] as Dictionary)["power"]) == 0 and int(money["A"]) == 2500, "seller stock and payment exact")
	assert_fn.call(_sum_good(stocks, "power") == p_before and _sum_money(money) == m_before, "strict conservation on partial shortfall")
	assert_fn.call(str(td.get_deal(d2)["status"]) == TradeDeals.STATUS_WARNING and (rep1["warnings"] as Array).size() == 1, "shortfall triggers warning")

	assert_fn.call(td.modify_deal_amount(d1, 80) and int(td.get_deal(d1)["amount"]) == 80, "modify_deal_amount updates active deal")
	assert_fn.call(not td.modify_deal_amount(d1, 0), "modify_deal_amount rejects 0")

	td.step_month(stocks, money, prices)
	td.step_month(stocks, money, prices)
	assert_fn.call(str(td.get_deal(d2)["status"]) == TradeDeals.STATUS_ENDED and str(td.get_deal(d2)["end_reason"]) == "seller_shortfall", "deal breaks on month 3")
	assert_fn.call(not td.modify_deal_amount(d2, 50), "cannot modify ended deal")

	var td_both: TradeDeals = TradeDeals.new()
	td_both.create_deal("S", "B", "coal", 100)
	var st_b: Dictionary = {"S": {"coal": 10}, "B": {"coal": 0}}
	var mn_b: Dictionary = {"S": 0, "B": 20}
	var rep_b: Dictionary = td_both.step_month(st_b, mn_b, {"coal": 10.0})
	assert_fn.call(str((rep_b["warnings"] as Array)[0]["reason"]) == "both_shortfall", "diagnoses both_shortfall when both fail")

	var td_free: TradeDeals = TradeDeals.new()
	td_free.create_deal("Helper", "Neighbor", "food", 50)
	var st_f: Dictionary = {"Helper": {"food": 50}, "Neighbor": {"food": 0}}
	var mn_f: Dictionary = {"Helper": 100, "Neighbor": 0}
	var gbf: int = _sum_good(st_f, "food")
	var mbf: int = _sum_money(mn_f)
	td_free.step_month(st_f, mn_f, {"food": 0.0})
	assert_fn.call(int((st_f["Neighbor"] as Dictionary)["food"]) == 50 and _sum_good(st_f, "food") == gbf and _sum_money(mn_f) == mbf, "zero-price transfer conserves goods and money")

	var td_cash: TradeDeals = TradeDeals.new()
	td_cash.create_deal("S1", "Buyer", "power", 10, 0)
	td_cash.create_deal("S2", "Buyer", "water", 10, 5)
	var st_c: Dictionary = {"S1": {"power": 10}, "S2": {"water": 10}, "Buyer": {"power": 0, "water": 0}}
	var mn_c: Dictionary = {"S1": 0, "S2": 0, "Buyer": 100}
	var m_c_before: int = _sum_money(mn_c)
	td_cash.step_month(st_c, mn_c, {"power": 10.0, "water": 10.0})
	assert_fn.call(int((st_c["Buyer"] as Dictionary)["water"]) == 10 and int((st_c["Buyer"] as Dictionary)["power"]) == 0, "buyer cash pays highest-priority contract first")
	assert_fn.call(_sum_money(mn_c) == m_c_before, "multi-deal cash contention strictly conserved")

	var td_edge: TradeDeals = TradeDeals.new()
	var dh: String = td_edge.create_deal("Rich", "Huge", "ore", 100000000)
	var dn: String = td_edge.create_deal("NegS", "NegB", "food", 50)
	var st_e: Dictionary = {"Rich": {"ore": 100000000}, "Huge": {"ore": 0}, "NegS": {"food": -10}, "NegB": {"food": 0}}
	var mn_e: Dictionary = {"Rich": 0, "Huge": 100000000000000, "NegS": 0, "NegB": -500}
	var ore_e: int = _sum_good(st_e, "ore")
	var m_e: int = _sum_money(mn_e)
	td_edge.step_month(st_e, mn_e, {"ore": 1000000.0, "food": 9.0})
	assert_fn.call(int((st_e["Huge"] as Dictionary)["ore"]) == 100000000 and int(mn_e["Rich"]) == 100000000000000, "huge trade transfers without overflow")
	assert_fn.call(int((st_e["NegB"] as Dictionary)["food"]) == 0 and int(mn_e["NegB"]) == -500, "negative stock and money yield 0 delivery")
	assert_fn.call(_sum_good(st_e, "ore") == ore_e and _sum_money(mn_e) == m_e, "conservation holds for huge and negative values")

	var saved: Dictionary = td_edge.to_dict()
	saved["next_id"] = 1
	var rt: TradeDeals = TradeDeals.from_dict(saved)
	var new_id: String = rt.create_deal("Rich", "Huge", "water", 10)
	assert_fn.call(new_id != dh and new_id != dn, "from_dict repairs stale next_id to prevent deal_id collision")


static func _test_actual_delivery_rows(check: Callable) -> void:
	var neighbours := NeighbourSystem.new()
	neighbours.city_names["east"] = "Eastmere"
	check.call(neighbours.resource_delivery_rows().is_empty(), "Before settlement, delivery quantities are unknown rather than invented")
	var td := TradeDeals.new()
	td.create_deal(NeighbourSystem.CITY_ID, "east", "coal", 20, 0, 3)
	td.create_deal("east", NeighbourSystem.CITY_ID, "food", 10)
	var stocks: Dictionary = {NeighbourSystem.CITY_ID: {"coal": 12, "food": 0}, "east": {"coal": 0, "food": 10}}
	var money: Dictionary = {NeighbourSystem.CITY_ID: 1000, "east": 1000}
	var report: Dictionary = td.step_month(stocks, money, {"coal": 5, "food": 4})
	neighbours.last_trade_deal_deliveries = report["deliveries"]
	var rows: Array[Dictionary] = neighbours.resource_delivery_rows()
	check.call(rows.size() == 2, "Trade page includes both settled contracts")
	for row: Dictionary in rows:
		check.call(row["neighbour"] == "Eastmere", "Trade page names the actual neighbour")
		if row["direction"] == "Export":
			check.call(row["delivered"] == 12 and row["contracted"] == 20 and row["unit_cost"] == 3 and row["paid"] == 36, "Trade page uses real partial export and fixed price")
		else:
			check.call(row["direction"] == "Import" and row["delivered"] == 10 and row["unit_cost"] == 4 and row["paid"] == 40, "Trade page uses real import and market price")


static func _test_deals_tick_prices_once(check: Callable) -> void:
	var world := SimWorld.new(42, 32, 32)
	world.neighbours.connected.append("east")
	world.deposits.stock["coal"] = 100
	world.deposits.sold_last["coal"] = 20
	var td := TradeDeals.new()
	td.create_deal(NeighbourSystem.CITY_ID, "east", "coal", 10, 0, 3)
	world.neighbours.trade_deals_state = td.to_dict()
	var before: int = world.deposits.drift.get_months_elapsed()
	world.neighbours._settle_resource_deals(world)
	var deliveries: Array[Dictionary] = world.neighbours.resource_delivery_rows()
	check.call(deliveries.size() == 1 and int(deliveries[0]["delivered"]) > 0, "Standing resource deal delivers goods")
	var delivered: int = int(deliveries[0]["delivered"]) if not deliveries.is_empty() else 0
	check.call(world.deposits.drift.get_months_elapsed() == before, "Deal delivery queues volume without advancing market time")
	var expected := TradePrices.from_dict(world.deposits.drift.to_dict())
	expected.step_month({"coal": 20 + delivered}, {"coal": world.deposits.market_room(world, "coal") / 2})
	world.deposits._drift_prices(world)
	check.call(world.deposits.drift.get_months_elapsed() == before + 1 and world.deposits.drift.history("coal") == expected.history("coal"), "One combined monthly market tick includes ordinary sales and delivered deals")
	check.call(world.deposits._pending_deal_sold.is_empty() and world.deposits._pending_deal_wanted.is_empty(), "Deal volumes consumed exactly once")
