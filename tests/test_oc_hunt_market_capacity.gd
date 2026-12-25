class_name TestOCHuntMarketCapacity
extends RefCounted
## Hunting fault: selling goods to computer-run neighbour towns must never exceed
## the data-driven cap, even when no neighbour town has a computed capacity
## (V3-901).

static func run(assert_fn: Callable) -> void:
	_test_market_room_uses_data_cap_when_no_neighbours(assert_fn)
	_test_sell_respects_market_capacity(assert_fn)


## When there are no neighbouring towns with people, market_capacity is empty
## and market_room must fall back to the data-driven cap from data/tuning.json,
## never return an unlimited value.
static func _test_market_room_uses_data_cap_when_no_neighbours(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(1, 128, 128)
	w.terrain.heights.fill(2.0)
	w.funds = 1000000
	assert_fn.call(w.wide.market_capacity.is_empty(), "Market capacity is empty when there are no neighbours")
	for k: String in ResourceSystem.STOCKS + ["food", "chips"]:
		var room: int = w.deposits.market_room(w, k)
		assert_fn.call(room < (1 << 30), "Market room for %s is capped, not unlimited (%d)" % [k, room])
		assert_fn.call(room > 0, "Market room for %s is positive (%d)" % [k, room])


## When goods are sold, the amount sold must never exceed the market capacity,
## even when there is plenty of stock and shipping capacity.
static func _test_sell_respects_market_capacity(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(1, 128, 128)
	w.terrain.heights.fill(2.0)
	w.funds = 1000000
	w.wide.market_capacity = {"coal": 50, "oil": 30, "ore": 20, "farmland": 100, "gas": 50,
		"steel": 20, "plastics": 20, "electronics": 10, "fuel": 50, "food": 100, "chips": 10}
	w.deposits.stock["coal"] = 10000
	w.deposits.stock["oil"] = 10000
	w.deposits.sell_mode["coal"] = "all"
	w.deposits.sell_mode["oil"] = "all"
	w.deposits.settle_month(w)
	assert_fn.call(int(w.deposits.sold_last["coal"]) <= 50, "Market: coal sold does not exceed capacity (%d <= 50)" % int(w.deposits.sold_last["coal"]))
	assert_fn.call(int(w.deposits.sold_last["oil"]) <= 30, "Market: oil sold does not exceed capacity (%d <= 30)" % int(w.deposits.sold_last["oil"]))
