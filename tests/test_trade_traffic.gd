extends RefCounted
## Checks written by Gemini for sim/trade_traffic.gd.



static func run(assert_fn: Callable) -> void:
	var s1: String = TradeTraffic.format_blocker_sentence("R_RAIL_E", "missing_track", 1, 27000.0)
	assert_fn.call(s1.find("1 daily trade trip,") != -1, "singular grammar")
	var s2: String = TradeTraffic.format_blocker_sentence("R_HWY", "traffic_jam", 4, 15000.0)
	assert_fn.call(s2.find("4 daily trade trips,") != -1 and s2.find("Fix:") != -1, "plural grammar + fix")
	var s3: String = TradeTraffic.format_blocker_sentence("R_RAIL_E", "missing_track_fallback_truck", 2, 6750.0)
	assert_fn.call(s3.find("diverts 2 daily trade trips to trucks") != -1, "fallback sentence")

	var roads: Array = [{"id": "R1", "congestion": 1.25, "is_broken": false, "has_rail_track": false}]
	var borders: Array = [{"id": "B1", "mode": "truck", "road_id": "R1", "connected": true, "has_track": false}]
	var blds: Array = [{"id": "X1", "zone_type": "industrial", "capacity_units_per_day": 100, "connected_road_id": "R1"}]

	var r_bulk: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "D1", "cargo_type": "bulk", "monthly_units": 300.0, "unit_price": 10.0, "mode": "truck"}], blds, borders, roads, {})
	var r_std: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "D1", "cargo_type": "standard", "monthly_units": 300.0, "unit_price": 10.0, "mode": "truck"}], blds, borders, roads, {})
	var r_per: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "D1", "cargo_type": "perishable", "monthly_units": 300.0, "unit_price": 10.0, "mode": "truck"}], blds, borders, roads, {})
	assert_fn.call(float(r_bulk["earned_monthly_money"]) > float(r_std["earned_monthly_money"]), "bulk > standard")
	assert_fn.call(float(r_std["earned_monthly_money"]) > float(r_per["earned_monthly_money"]), "standard > perishable")

	var r_zero: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "DZ", "monthly_units": 0.0, "unit_price": 50.0, "mode": "truck"}], blds, borders, roads, {})
	assert_fn.call(float(r_zero["planned_monthly_money"]) == 0.0, "zero planned")
	var r_neg: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "DN", "monthly_units": -500.0, "unit_price": -20.0, "mode": "truck"}], blds, borders, roads, {})
	assert_fn.call(float(r_neg["earned_monthly_money"]) == 0.0, "neg clamped")
	var r_huge: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "DH", "monthly_units": 10000000000.0, "unit_price": 100.0, "mode": "truck"}], blds, borders, [{"id": "R1", "congestion": 0.2, "is_broken": false, "has_rail_track": false}], {})
	assert_fn.call(int(r_huge["daily_truck_trips"]) == TradeTraffic.MAX_TRIPS_PER_LINK_CAP, "huge capped")

	var r_broken: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "D1", "monthly_units": 300.0, "unit_price": 10.0, "mode": "truck"}], blds, borders, [{"id": "R1", "congestion": 0.1, "is_broken": true, "has_rail_track": false}], {})
	assert_fn.call(float(r_broken["earned_monthly_money"]) == 0.0, "broken blocked")
	var r_disc: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "D1", "monthly_units": 300.0, "unit_price": 10.0, "mode": "truck"}], blds, [{"id": "B1", "mode": "truck", "road_id": "R1", "connected": false}], roads, {})
	assert_fn.call(float(r_disc["earned_monthly_money"]) == 0.0, "disconnected blocked")

	var fb_roads: Array = [
		{"id": "R_T", "congestion": 0.2, "is_broken": false, "has_rail_track": false},
		{"id": "R_R", "congestion": 0.2, "is_broken": false, "has_rail_track": false},
	]
	var fb_borders: Array = [
		{"id": "BT", "mode": "truck", "road_id": "R_T", "connected": true, "has_track": false},
		{"id": "BR", "mode": "train", "road_id": "R_R", "connected": true, "has_track": true},
	]
	var fb_blds: Array = [{"id": "F1", "zone_type": "industrial", "capacity_units_per_day": 100, "connected_road_id": "R_T", "connected_station_id": "R_R"}]
	var fb_on: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "DM", "monthly_units": 900.0, "unit_price": 30.0, "mode": "train", "preferred_border_id": "BR"}], fb_blds, fb_borders, fb_roads, {}, true)
	var fb_off: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "DM", "monthly_units": 900.0, "unit_price": 30.0, "mode": "train", "preferred_border_id": "BR"}], fb_blds, fb_borders, fb_roads, {}, false)
	assert_fn.call(float(fb_on["earned_monthly_money"]) > float(fb_off["earned_monthly_money"]), "fallback preserves revenue")
	assert_fn.call(float(fb_off["earned_monthly_money"]) == 0.0, "no fallback earns 0")

	var m_roads: Array = [{"id": "R1", "congestion": 0.75, "is_broken": false, "has_rail_track": false}]
	var m_curve: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "D1", "monthly_units": 300.0, "unit_price": 10.0, "mode": "truck"}], blds, borders, m_roads, {}, true, true)
	var m_flat: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "D1", "monthly_units": 300.0, "unit_price": 10.0, "mode": "truck"}], blds, borders, m_roads, {}, true, false)
	assert_fn.call(float(m_curve["lost_monthly_money"]) > float(m_flat["lost_monthly_money"]), "hourly curve vs flat")

	var det1: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "D1", "monthly_units": 300.0, "unit_price": 10.0, "mode": "truck"}], blds, borders, roads, {})
	var det2: Dictionary = TradeTraffic.simulate_trade_traffic_improved([{"id": "D1", "monthly_units": 300.0, "unit_price": 10.0, "mode": "truck"}], blds, borders, roads, {})
	assert_fn.call(float(det1["earned_monthly_money"]) == float(det2["earned_monthly_money"]), "deterministic")
	assert_fn.call((det1["building_breakdown"] as Array).size() == 1, "building breakdown size")
