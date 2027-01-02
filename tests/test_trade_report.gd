class_name TestTradeReport
extends RefCounted
## Goods prices and standing deals with a neighbour: make one, see it, money and stock move, end it.


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	w.milestones.enforce_unlocks = false
	w.neighbours.connected.clear()
	var lone: Dictionary = TradeReport.describe(w)
	check.call(not bool(lone["can_deal"]) and (lone["connected"] as Array).is_empty(), "Trade: with no road to a neighbour there is nothing to deal")
	check.call((lone["prices"] as Array).size() == 4, "Trade: prices are listed for coal, oil, ore and food")
	check.call(TradeReport.act(w, "make", {"side": "east", "direction": "sell", "good": "coal", "amount": 100}).contains("No road"), "Trade: a deal with nobody is refused in plain words")
	w.neighbours.connected.append("east")
	w.neighbours.city_names["east"] = "Eastwick"
	w.deposits.ensure()
	w.deposits.stock["coal"] = 3000
	var rep: Dictionary = TradeReport.describe(w)
	check.call(bool(rep["can_deal"]), "Trade: with a connection a deal can be made")
	var ok: bool = w.command_bus.trade_deal("make", {"side": "east", "direction": "sell", "good": "coal", "amount": 100})
	var after: Dictionary = TradeReport.describe(w)
	var deals: Array = after["deals"] as Array
	check.call(ok and deals.size() == 1 and str((deals[0] as Dictionary)["direction"]) == "sell" and int((deals[0] as Dictionary)["value"]) > 0, "Trade: the sell deal is listed with what it earns")
	w.neighbours.settle_month(w)
	check.call(int(w.deposits.stock["coal"]) == 2900 and w.neighbours.last_trade_deal_net > 0, "Trade: a month later 100 coal has left (3000 to 2900) and money came in (net %d)" % w.neighbours.last_trade_deal_net)
	check.call(w.command_bus.trade_deal("make", {"side": "east", "direction": "buy", "good": "food", "amount": 100}) and TradeReport.describe(w)["deals"].size() == 2, "Trade: a buy deal can be added")
	var id: String = str((TradeReport.describe(w)["deals"] as Array)[0]["id"])
	check.call(w.command_bus.trade_deal("cancel", {"id": id}) and TradeReport.describe(w)["deals"].size() == 1, "Trade: a deal can be ended")
	check.call(not w.command_bus.trade_deal("cancel", {"id": id}), "Trade: ending it twice is refused")
	check.call(not w.command_bus.trade_deal("make", {"side": "east", "direction": "sell", "good": "steel", "amount": 100}), "Trade: goods that cannot be dealt are refused")
