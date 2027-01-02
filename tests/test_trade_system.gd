# NOT RUN — statically verified against branch claude/final; not executed in Godot.
# Project path: res://tests/test_trade_system.gd
extends RefCounted
## Tests Worker 5 JOB TRADE extensions:
## 1. TradePrices history, trends, regional shocks, and old-save compatibility.
## 2. TradeDeals fixed contract pricing and traffic-throttled delivery ratios.
## 3. NeighbourSystem deterministic monthly offer generation, expiry, and locked deals.
## 4. Freight real truck routes and rail freight dispatches for active neighbour trade deals.


static func run(assert_fn: Callable) -> void:
	_test_prices_history_and_shocks(assert_fn)
	_test_deals_locked_price_and_traffic(assert_fn)
	_test_neighbour_offers_and_freight(assert_fn)
	_test_save_load_compatibility(assert_fn)


static func _test_prices_history_and_shocks(assert_fn: Callable) -> void:
	var tp: TradePrices = TradePrices.new()
	assert_fn.call(tp.history("coal").size() == 1 and tp.trend("coal") == "steady", "TradePrices starts with 1 history point and steady trend")
	assert_fn.call(tp.apply_market_shock("coal", 0.12, 3, "Regional coal shortage"), "Valid market shock is accepted")
	assert_fn.call(not tp.apply_market_shock("diamonds", 0.10, 2), "Unknown good market shock is rejected")
	var coal_before: float = tp.price("coal")
	tp.step_month({}, {})
	assert_fn.call(tp.price("coal") > coal_before, "Positive market shock lifts coal price")
	assert_fn.call(tp.trend("coal") == "rising", "Rising coal price reports rising trend")
	assert_fn.call(tp.history("coal").size() == 2, "History grows each month")
	for _i: int in range(15):
		tp.step_month({}, {})
	assert_fn.call(tp.history("coal").size() == TradePrices.HISTORY_MONTHS, "History caps at HISTORY_MONTHS (12)")
	assert_fn.call(tp.get_active_shocks().is_empty(), "Market shock expires after its duration")
	var snap: Dictionary = tp.market_snapshot()
	assert_fn.call(snap.has("coal") and (snap["coal"] as Dictionary).has("trend"), "market_snapshot includes per-good trend and history")

	# Old save without history/shocks loads cleanly.
	var old_dict: Dictionary = {"base_prices": {"coal": 12.0}, "multipliers": {"coal": 1.10}, "last_deltas": {"coal": 0.01}, "months_elapsed": 5}
	var restored: TradePrices = TradePrices.from_dict(old_dict)
	assert_fn.call(absf(restored.multiplier("coal") - 1.10) < 0.0001 and restored.history("coal").size() == 1 and restored.get_active_shocks().is_empty(), "TradePrices old save loads cleanly")


static func _test_deals_locked_price_and_traffic(assert_fn: Callable) -> void:
	var td: TradeDeals = TradeDeals.new()
	var d_fixed: String = td.create_deal("player", "north", "coal", 100, 0, 15)
	var d_float: String = td.create_deal("player", "east", "oil", 100, 0, 0)
	var stocks: Dictionary = {"player": {"coal": 500, "oil": 500}, "north": {"coal": 0}, "east": {"oil": 0}}
	var money: Dictionary = {"player": 0, "north": 10000, "east": 10000}
	var rep: Dictionary = td.step_month(stocks, money, {"coal": 8.0, "oil": 20.0})
	assert_fn.call(int(td.get_deal(d_fixed)["last_paid"]) == 1500, "Fixed-price deal pays locked_price (15) even when spot is 8")
	assert_fn.call(int(td.get_deal(d_float)["last_paid"]) == 2000, "Floating deal pays market price (20)")
	assert_fn.call(int(rep["total_money_transferred"]) == 3500, "Total money transferred matches fixed + floating")

	# Traffic jam throttles delivery below 50% and emits a traffic_jam warning.
	var jam_rep: Dictionary = td.step_month(stocks, money, {"coal": 8.0, "oil": 20.0}, {d_fixed: 0.30, d_float: 1.0})
	assert_fn.call(int(td.get_deal(d_fixed)["last_delivered"]) == 30, "Traffic ratio 0.30 caps delivery at 30 units")
	assert_fn.call(str(td.get_deal(d_fixed)["status"]) == TradeDeals.STATUS_WARNING, "Traffic-throttled deal enters warning state")
	var warns: Array = jam_rep["warnings"] as Array
	assert_fn.call(warns.size() == 1 and str((warns[0] as Dictionary)["reason"]) == "traffic_jam", "Traffic shortfall records reason = traffic_jam")
	var summary: Dictionary = td.get_deal_summary("player")
	assert_fn.call(int(summary["active_count"]) == 2 and int(summary["fixed_price_count"]) == 1, "get_deal_summary reports active and fixed counts")


static func _test_neighbour_offers_and_freight(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(91, 64, 64)
	w.milestones.enforce_unlocks = false
	w.terrain.heights.fill(2.0)
	w.funds = 200000
	# Build road to west edge and place an industrial building beside it.
	w.command_bus.place_road(Vector2i(0, 20), Vector2i(40, 20), "road")
	w.command_bus.zone_area(Rect2i(20, 18, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var lot_id: int = int(w.lot_subdivider.get_lot_at(20, 18)["id"])
	var bid: int = w.spawn_building(lot_id, w.building_registry.get_def("ind_l_t1_2x2"), false)
	(w.buildings[bid] as Dictionary)["jobs"] = 50
	w.neighbours.refresh_connections(w)
	w.deposits.stock["coal"] = 500
	w.deposits.stock["oil"] = 500

	# Deterministic monthly offers are generated for connected west neighbour.
	var generated: Array[Dictionary] = w.neighbours.generate_monthly_offers(w)
	assert_fn.call(not generated.is_empty(), "generate_monthly_offers creates offers for connected neighbours")

	# Accept a locked sell deal on west side and verify Freight.plan + Freight.rail_plan.
	var oid: String = w.neighbours.offer_trade_deal("west", "sell", "coal", 300, 14, w, true, w.month_count + 4)
	var did: String = w.neighbours.accept_trade_deal(oid, w)
	assert_fn.call(did != "", "Accepted locked trade deal returns valid deal_id")
	var routes: Array[Dictionary] = Freight.trade_deal_routes(w)
	assert_fn.call(routes.size() == 1 and str(routes[0]["trade_deal_id"]) == did, "Freight.trade_deal_routes dispatches real truck route for active deal")
	var full_plan: Array[Dictionary] = Freight.plan(w)
	var has_deal_route: bool = false
	for r: Dictionary in full_plan:
		if str(r.get("trade_deal_id", "")) == did:
			has_deal_route = true
	assert_fn.call(has_deal_route, "Freight.plan includes neighbour trade deal trucks")

	# Add external rail on west edge and verify Freight.rail_plan shifts cargo to trains.
	w.transit.add_external_rail("west", [Vector2i(0, 10), Vector2i(10, 10)], false)
	var rplan: Array[Dictionary] = Freight.rail_plan(w)
	assert_fn.call(rplan.size() == 1 and int(rplan[0]["trains_per_day"]) >= 1, "Freight.rail_plan dispatches freight trains when rail border exists")

	# Settle month and verify locked price + stock movement.
	var coal_before: int = int(w.deposits.stock["coal"])
	var net: int = w.neighbours.settle_month(w)
	assert_fn.call(net > 0 and int(w.deposits.stock["coal"]) < coal_before, "Monthly settlement earns money and ships coal")
	assert_fn.call(not w.neighbours.last_trade_deal_deliveries.is_empty(), "Monthly settlement records detailed deliveries")


static func _test_save_load_compatibility(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(91, 48, 48)
	w.neighbours.connected.append("north")
	var oid: String = w.neighbours.offer_trade_deal("north", "sell", "coal", 100, 16, w, true, 12)
	w.neighbours.accept_trade_deal(oid, w)
	var saved: Dictionary = SaveLoad.save_to_dict(w)
	var loaded: SimWorld = SaveLoad.load_from_dict(saved)
	var active: Array[Dictionary] = loaded.neighbours.active_trade_deals()
	assert_fn.call(active.size() == 1 and int(active[0]["locked_price"]) == 16, "SaveLoad preserves locked_price on active trade deals")
	# Strip new fields to simulate an old save.
	var old_saved: Dictionary = saved.duplicate(true)
	var rt: Dictionary = old_saved.get("runtime", {}) as Dictionary
	var nb: Dictionary = rt.get("neighbours", {}) as Dictionary
	nb.erase("last_trade_deal_deliveries")
	nb.erase("last_trade_traffic_report")
	var old_loaded: SimWorld = SaveLoad.load_from_dict(old_saved)
	assert_fn.call(old_loaded.neighbours.last_trade_deal_deliveries.is_empty() and old_loaded.neighbours.last_trade_traffic_report.is_empty(), "Old save without new NeighbourSystem fields loads cleanly")
