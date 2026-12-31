extends RefCounted
## Tests that monthly resource exports travel via TradeTraffic so jams cost money and saves stay compatible.


static func run(assert_fn: Callable) -> void:
	# 1. Clear roads: exports move by truck with zero jam loss.
	var clear_w: SimWorld = SimWorld.new(42, 48, 48)
	clear_w.deposits.stock["coal"] = 900
	clear_w.wide.market_capacity["coal"] = 1000
	clear_w.deposits.set_sell_mode("coal", "all")
	clear_w.traffic.freight_late = 0.0
	clear_w.deposits.settle_month(clear_w)
	var clear_income: int = clear_w.deposits.income_last
	assert_fn.call(clear_income > 0, "Trade live: clear-road export earns income")
	assert_fn.call(clear_w.deposits.trade_truck_trips_last > 0, "Trade live: clear-road export counts truck trips")
	assert_fn.call(clear_w.deposits.trade_jam_loss_last == 0, "Trade live: clear-road export has zero jam loss")
	assert_fn.call(clear_w.deposits.trade_blockers_last.is_empty(), "Trade live: clear-road export has no blockers")

	# 2. Jammed roads: exports lose money and report a blocker sentence.
	var jam_w: SimWorld = SimWorld.new(42, 48, 48)
	jam_w.deposits.stock["coal"] = 900
	jam_w.wide.market_capacity["coal"] = 1000
	jam_w.deposits.set_sell_mode("coal", "all")
	jam_w.traffic.freight_late = 0.9
	jam_w.deposits.settle_month(jam_w)
	assert_fn.call(jam_w.deposits.trade_jam_loss_last > 0, "Trade live: jammed road causes export money loss")
	assert_fn.call(jam_w.deposits.income_last < clear_income, "Trade live: jammed export earns less than clear road")
	assert_fn.call(not jam_w.deposits.trade_blockers_last.is_empty(), "Trade live: jammed export records blocker details")
	var first_blocker: Dictionary = jam_w.deposits.trade_blockers_last[0] as Dictionary
	assert_fn.call(str(first_blocker.get("sentence", "")).find("Fix:") != -1, "Trade live: blocker sentence suggests a fix")

	# 3. Perishable crops lose a larger share than bulk coal in the same traffic jam.
	var crop_w: SimWorld = SimWorld.new(42, 48, 48)
	crop_w.deposits.stock["farmland"] = 900
	crop_w.wide.market_capacity["farmland"] = 1000
	crop_w.deposits.set_sell_mode("farmland", "all")
	crop_w.traffic.freight_late = 0.9
	crop_w.deposits.settle_month(crop_w)
	var coal_loss_ratio: float = float(jam_w.deposits.trade_jam_loss_last) / float(maxi(1, jam_w.deposits.income_last + jam_w.deposits.trade_jam_loss_last))
	var crop_loss_ratio: float = float(crop_w.deposits.trade_jam_loss_last) / float(maxi(1, crop_w.deposits.income_last + crop_w.deposits.trade_jam_loss_last))
	assert_fn.call(crop_loss_ratio > coal_loss_ratio, "Trade live: perishable crops suffer more from jams than bulk coal")

	# 4. Save/load round-trip preserves trade traffic summary fields.
	var saved: Dictionary = jam_w.deposits.to_dict()
	var loaded: ResourceSystem = ResourceSystem.new()
	loaded.setup(SimWorld.new(42, 48, 48))
	loaded.from_dict(saved)
	assert_fn.call(loaded.trade_jam_loss_last == jam_w.deposits.trade_jam_loss_last, "Trade live: save keeps jam loss")
	assert_fn.call(loaded.trade_truck_trips_last == jam_w.deposits.trade_truck_trips_last, "Trade live: save keeps truck trips")
	assert_fn.call(loaded.trade_blockers_last.size() == jam_w.deposits.trade_blockers_last.size(), "Trade live: save keeps blockers")

	# 5. Old saves without the new keys load cleanly with safe defaults.
	var old_save: Dictionary = saved.duplicate()
	old_save.erase("trade_jam_loss")
	old_save.erase("trade_truck_trips")
	old_save.erase("trade_train_trips")
	old_save.erase("trade_blockers")
	var old_loaded: ResourceSystem = ResourceSystem.new()
	old_loaded.setup(SimWorld.new(42, 48, 48))
	old_loaded.from_dict(old_save)
	assert_fn.call(old_loaded.trade_jam_loss_last == 0 and old_loaded.trade_truck_trips_last == 0 and old_loaded.trade_train_trips_last == 0 and old_loaded.trade_blockers_last.is_empty(), "Trade live: old save loads with default trade traffic fields")
