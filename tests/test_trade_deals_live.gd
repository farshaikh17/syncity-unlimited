extends RefCounted
## Tests neighbour trade deals: offer, accept, decline, cancel, monthly money, and save/load compatibility.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(77, 48, 48)
	w.funds = 50000
	w.deposits.stock["coal"] = 200
	w.deposits.stock["farmland"] = 10

	# 1. Cannot offer without a connected neighbour.
	assert_fn.call(w.neighbours.offer_trade_deal("north", "sell", "coal", 50, 0, w) == "", "Trade deals live: rejects offer without connected neighbour")

	# Connect north neighbour.
	w.neighbours.connected.append("north")
	w.neighbours.roads_out = 1

	# 2. Invalid offers are rejected.
	assert_fn.call(w.neighbours.offer_trade_deal("north", "swap", "coal", 50, 0, w) == "", "Trade deals live: rejects bad direction")
	assert_fn.call(w.neighbours.offer_trade_deal("north", "sell", "diamonds", 50, 0, w) == "", "Trade deals live: rejects unknown good")
	assert_fn.call(w.neighbours.offer_trade_deal("north", "sell", "coal", 0, 0, w) == "", "Trade deals live: rejects zero amount")

	# 3. Offer + decline works cleanly.
	var declined_id: String = w.neighbours.offer_trade_deal("north", "buy", "ore", 20, 10, w)
	assert_fn.call(declined_id != "" and w.neighbours.offered_deals.size() == 1, "Trade deals live: offer recorded")
	assert_fn.call(w.neighbours.decline_trade_deal(declined_id) and w.neighbours.offered_deals.is_empty(), "Trade deals live: decline removes offer")

	# 4. Offer + accept creates active sell deal; monthly settlement earns money and moves coal.
	var sell_offer: String = w.neighbours.offer_trade_deal("north", "sell", "coal", 40, 0, w)
	var sell_deal: String = w.neighbours.accept_trade_deal(sell_offer, w)
	assert_fn.call(sell_deal != "" and w.neighbours.active_trade_deals().size() == 1, "Trade deals live: accepted sell offer becomes active")
	var net_sell: int = w.neighbours.settle_month(w)
	assert_fn.call(net_sell > 0 and w.neighbours.last_trade_deal_net == net_sell, "Trade deals live: selling coal earns monthly money")
	assert_fn.call(int(w.deposits.stock["coal"]) == 160, "Trade deals live: selling coal deducts stock")

	# 5. Offer + accept buy food deal maps to farmland stock and spends money.
	var buy_offer: String = w.neighbours.offer_trade_deal("north", "buy", "food", 25, 0, w)
	var buy_deal: String = w.neighbours.accept_trade_deal(buy_offer, w)
	assert_fn.call(buy_deal != "" and w.neighbours.active_trade_deals().size() == 2, "Trade deals live: accepted buy offer becomes active")
	w.neighbours.cancel_trade_deal(sell_deal)
	assert_fn.call(w.neighbours.active_trade_deals().size() == 1, "Trade deals live: cancel removes deal from active list")
	var net_buy: int = w.neighbours.settle_month(w)
	assert_fn.call(net_buy < 0, "Trade deals live: buying food costs monthly money")
	assert_fn.call(int(w.deposits.stock["farmland"]) == 35, "Trade deals live: buying food adds farmland stock")
	assert_fn.call(int(w.deposits.stock["coal"]) == 160, "Trade deals live: cancelled coal deal stops transferring")

	# 6. Save/load round-trip preserves pending offers and active deals.
	var pending_offer: String = w.neighbours.offer_trade_deal("north", "sell", "oil", 10, 15, w)
	var saved: Dictionary = SaveLoad.save_to_dict(w)
	var loaded: SimWorld = SaveLoad.load_from_dict(saved)
	assert_fn.call(loaded.neighbours.offered_deals.size() == 1 and str((loaded.neighbours.offered_deals[0] as Dictionary)["offer_id"]) == pending_offer, "Trade deals live: save keeps pending offers")
	assert_fn.call(loaded.neighbours.active_trade_deals().size() == 1, "Trade deals live: save keeps active deals")
	assert_fn.call(loaded.neighbours.last_trade_deal_net == net_buy, "Trade deals live: save keeps last monthly net")

	# 7. Old saves without the new neighbour keys load cleanly.
	var old_saved: Dictionary = saved.duplicate(true)
	var rt: Dictionary = old_saved.get("runtime", {}) as Dictionary
	var nb: Dictionary = rt.get("neighbours", {}) as Dictionary
	nb.erase("offered_deals")
	nb.erase("trade_deals_state")
	nb.erase("last_trade_deal_net")
	nb.erase("last_trade_deal_warnings")
	nb.erase("last_trade_deal_ended")
	nb.erase("_next_offer_id")
	var old_loaded: SimWorld = SaveLoad.load_from_dict(old_saved)
	assert_fn.call(old_loaded.neighbours.offered_deals.is_empty() and old_loaded.neighbours.active_trade_deals().is_empty() and old_loaded.neighbours.last_trade_deal_net == 0, "Trade deals live: old save loads cleanly")
