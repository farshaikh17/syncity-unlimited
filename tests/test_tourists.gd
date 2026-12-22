class_name TestTourists
extends RefCounted
## Visitors spend money and ask for shops and hotels; the people next door shop here too.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(3, 128, 128)
	w._update_demand_mods()
	w.demand_model.recompute(w.buildings, w.tuning)
	var base_c: float = w.demand_model.raw_c
	w.specialisations.amounts["tourism"] = 700.0
	w._update_demand_mods()
	w.demand_model.recompute(w.buildings, w.tuning)
	assert_fn.call(w.demand_model.raw_c > base_c, "Tourists: visitors raise the wish for shops and hotels (%.1f against %.1f)" % [w.demand_model.raw_c, base_c])
	assert_fn.call(absf(w.specialisations.tourist_commerce() - 700.0 * 0.8) < 0.01, "Tourists: 0.8 shop and hotel jobs per visitor")
	w.specialisations.amounts["tourism"] = 0.0
	w.wide.visitor_pool = 20000
	assert_fn.call(w.shoppers_next_door() == 0.0, "Tourists: with no road to next door nobody comes to shop")
	w.milestones.unlock_all()
	w.funds = 100000
	w.command_bus.place_road(Vector2i(0, 60), Vector2i(10, 60), "road")
	w.neighbours.refresh_connections(w)
	assert_fn.call(absf(w.shoppers_next_door() - 60.0) < 0.01, "Tourists: with a road, 20,000 people next door ask for about 60 shop jobs")
	w._update_demand_mods()
	assert_fn.call(w.specialisations.last_shoppers == 60, "Tourists: the speciality page can show the neighbours' shoppers")
	run_trade_lines(assert_fn)


static func run_trade_lines(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(3, 128, 128)
	w.milestones.unlock_all()
	w.funds = 100000
	assert_fn.call(w.wide.trade_lines(w).is_empty(), "Trade lines: nothing to say without a road to next door")
	w.command_bus.place_road(Vector2i(0, 60), Vector2i(10, 60), "road")
	w.neighbours.refresh_connections(w)
	w.neighbours.set_deal("buy_power", 2, w)
	w.wide.set_commuters(w, 1, 2)
	w.deposits.sold_last["coal"] = 120
	var lines: Array[String] = w.wide.trade_lines(w)
	var all: String = "\n".join(lines)
	assert_fn.call(all.contains("sells you 200 power") and all.contains("100 of your workers") and all.contains("200 people") and all.contains("120 coal"), "Trade lines: power, workers and coal are named (%s)" % all.replace("\n", " | "))
