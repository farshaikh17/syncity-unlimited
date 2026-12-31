class_name TestPublicTransport
extends RefCounted
## Comprehensive unit tests for Job 14: Public transport as one system
## Buses, trams, metro and rail with stops, routes, transfers, ridership and ticket income.


static func run(assert_fn: Callable) -> void:
	_test_core_modes_and_aliasing(assert_fn)
	_test_stops_interchanges_and_hubs(assert_fn)
	_test_route_summary(assert_fn)
	_test_transfers_and_ridership(assert_fn)
	_test_integrated_ticketing_and_finances(assert_fn)
	_test_system_summary(assert_fn)
	_test_save_load_compatibility(assert_fn)


static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 96, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 10000000
	return world


static func _test_core_modes_and_aliasing(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	# Lay road grid
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(60, 20), "avenue")

	# Check CORE_MODES
	assert_fn.call(TransitSystem.CORE_MODES.has("bus"), "Core modes include bus")
	assert_fn.call(TransitSystem.CORE_MODES.has("tram"), "Core modes include tram")
	assert_fn.call(TransitSystem.CORE_MODES.has("metro"), "Core modes include metro")
	assert_fn.call(TransitSystem.CORE_MODES.has("train"), "Core modes include train")

	# 1. Bus on road
	var ok_bus: bool = world.command_bus.build_transit_line("bus", [Vector2i(10, 20), Vector2i(30, 20)], 3, "Downtown Bus")
	assert_fn.call(ok_bus, "Bus line builds on road")

	# 2. Tram on road
	var ok_tram: bool = world.command_bus.build_transit_line("tram", [Vector2i(30, 20), Vector2i(50, 20)], 3, "Central Tram")
	assert_fn.call(ok_tram, "Tram line builds on road")

	# 3. Metro underground
	var ok_metro: bool = world.command_bus.build_transit_line("metro", [Vector2i(30, 20), Vector2i(30, 45)], 4, "Cross Metro")
	assert_fn.call(ok_metro, "Metro line builds underground")

	# 4. Rail with "rail" alias mapping to "train"
	assert_fn.call(TransitSystem.normalize_mode("rail") == "train", "normalize_mode maps rail to train")
	var ok_rail: bool = world.command_bus.build_transit_line("rail", [Vector2i(10, 50), Vector2i(70, 50)], 4, "Regional Rail")
	assert_fn.call(ok_rail, "Rail line builds using 'rail' alias")
	var rail_line: Dictionary = world.transit.lines[4] as Dictionary
	assert_fn.call(str(rail_line["mode"]) == "train", "Rail line is registered with mode 'train'")

	assert_fn.call(world.transit.lines.size() == 4, "All four core modes built as one system")


static func _test_stops_interchanges_and_hubs(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(60, 20), "avenue")

	# Bus stops at 10,20 and 30,20
	world.command_bus.build_transit_line("bus", [Vector2i(10, 20), Vector2i(30, 20)], 2, "Line 1")
	# Tram stops at 30,20 and 50,20
	world.command_bus.build_transit_line("tram", [Vector2i(30, 20), Vector2i(50, 20)], 2, "Line 2")
	# Metro stops at 30,20 and 30,40
	world.command_bus.build_transit_line("metro", [Vector2i(30, 20), Vector2i(30, 40)], 2, "Line 3")

	# Inspect stop at (30, 20) where all 3 meet
	var hub_stop: Dictionary = world.transit.get_stop(Vector2i(30, 20))
	assert_fn.call(not hub_stop.is_empty(), "get_stop returns valid stop dictionary")
	assert_fn.call(bool(hub_stop["is_interchange"]), "Stop (30, 20) is detected as an interchange")
	assert_fn.call(bool(hub_stop["is_multimodal"]), "Stop (30, 20) is detected as multimodal")
	var modes: Array = hub_stop["modes"] as Array
	assert_fn.call(modes.has("bus") and modes.has("tram") and modes.has("metro"), "Stop (30, 20) serves bus, tram, and metro")
	assert_fn.call((hub_stop["line_ids"] as Array).size() == 3, "Stop (30, 20) serves all 3 lines")

	# Single stop at (10, 20)
	var single_stop: Dictionary = world.transit.get_stop(Vector2i(10, 20))
	assert_fn.call(not bool(single_stop["is_interchange"]), "Stop (10, 20) is not an interchange")
	assert_fn.call(not bool(single_stop["is_multimodal"]), "Stop (10, 20) is not multimodal")

	# all_stops()
	var all_st: Array[Dictionary] = world.transit.all_stops()
	assert_fn.call(all_st.size() == 4, "all_stops returns 4 unique stop locations across the 3 lines")

	# interchanges()
	var ics: Array[Dictionary] = world.transit.interchanges()
	assert_fn.call(ics.size() >= 1, "interchanges() returns at least 1 interchange")
	assert_fn.call(ics[0]["tile"] == Vector2i(30, 20), "Primary interchange is at (30, 20)")

	# multimodal_hubs()
	var hubs: Array[Dictionary] = world.transit.multimodal_hubs(2)
	assert_fn.call(hubs.size() >= 1, "multimodal_hubs returns the transit hub")
	assert_fn.call(hubs[0]["center"] == Vector2i(30, 20), "Hub center is at (30, 20)")
	assert_fn.call(bool(hubs[0]["is_multimodal"]), "Hub is multimodal")


static func _test_route_summary(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(60, 20), "avenue")
	world.command_bus.build_transit_line("bus", [Vector2i(10, 20), Vector2i(30, 20), Vector2i(50, 20)], 4, "Express 100")

	var route: Dictionary = world.transit.route_summary(1)
	assert_fn.call(not route.is_empty(), "route_summary returns non-empty dict for valid line")
	assert_fn.call(int(route["id"]) == 1, "route_summary returns correct line ID")
	assert_fn.call(str(route["name"]) == "Express 100", "route_summary returns correct name")
	assert_fn.call(str(route["mode"]) == "bus", "route_summary returns correct mode")
	assert_fn.call(int(route["stop_count"]) == 3, "route_summary returns 3 stops")
	assert_fn.call(int(route["vehicles"]) == 4, "route_summary returns 4 vehicles")
	assert_fn.call(float(route["headway_minutes"]) > 0.0, "route_summary returns positive headway")
	assert_fn.call(float(route["round_trip_minutes"]) > 0.0, "route_summary returns positive round trip")

	# Invalid line
	assert_fn.call(world.transit.route_summary(999).is_empty(), "route_summary returns empty dict for unknown line")


static func _test_transfers_and_ridership(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(60, 20), "avenue")
	world.command_bus.build_transit_line("bus", [Vector2i(10, 20), Vector2i(30, 20)], 4, "Line A")
	world.command_bus.build_transit_line("metro", [Vector2i(30, 20), Vector2i(30, 50)], 4, "Line B")

	# Record a multi-leg journey transferring from bus (Line 1) to metro (Line 2)
	# 150 daily travellers take Leg 1 on Line 1 (stop 0 to stop 1) and Leg 2 on Line 2 (stop 0 to stop 1)
	world.transit.record_journey([[1, 0, 1], [2, 0, 1]], 150.0)
	world.transit.finish_traffic_step(world)

	assert_fn.call(is_equal_approx(world.transit.total_daily_riders, 150.0), "total_daily_riders counts linked passengers once (150)")
	assert_fn.call(is_equal_approx(world.transit.total_daily_transfers, 150.0), "total_daily_transfers counts 150 transfers")
	assert_fn.call(is_equal_approx(world.transit.total_daily_boardings, 300.0), "total_daily_boardings counts 300 total boardings")
	assert_fn.call(is_equal_approx(world.transit.transfer_rate, 1.0), "transfer_rate is 1.0 (1 transfer per journey)")

	# Transfers by line
	var tf_line1: Dictionary = world.transit.transfers_by_line.get(1, {}) as Dictionary
	var tf_line2: Dictionary = world.transit.transfers_by_line.get(2, {}) as Dictionary
	assert_fn.call(is_equal_approx(float(tf_line1.get("out", 0.0)), 150.0), "Line 1 records 150 transfers out")
	assert_fn.call(is_equal_approx(float(tf_line2.get("in", 0.0)), 150.0), "Line 2 records 150 transfers in")

	# Transfers by mode pair
	var tf_mode: float = float(world.transit.transfers_by_mode.get("bus_to_metro", 0.0))
	assert_fn.call(is_equal_approx(tf_mode, 150.0), "transfers_by_mode records 150 bus_to_metro transfers")

	# Transfers by stop
	var tf_stop: float = float(world.transit.transfers_by_stop.get(Vector2i(30, 20), 0.0))
	assert_fn.call(tf_stop > 0.0, "transfers_by_stop records transfers at hub (30, 20)")

	# Riders by mode
	assert_fn.call(is_equal_approx(float(world.transit.daily_riders_by_mode.get("bus", 0.0)), 150.0), "bus daily riders recorded")
	assert_fn.call(is_equal_approx(float(world.transit.daily_riders_by_mode.get("metro", 0.0)), 150.0), "metro daily riders recorded")


static func _test_integrated_ticketing_and_finances(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(60, 20), "avenue")
	world.command_bus.build_transit_line("bus", [Vector2i(10, 20), Vector2i(30, 20)], 4)
	world.command_bus.build_transit_line("metro", [Vector2i(30, 20), Vector2i(30, 50)], 4)

	# Test set_transfer_discount command
	assert_fn.call(world.command_bus.set_transfer_discount(0.4), "set_transfer_discount command accepted")
	assert_fn.call(is_equal_approx(world.transit.transfer_discount, 0.4), "transfer_discount set to 40%")

	# Test ticket pricing with alias
	assert_fn.call(world.command_bus.set_ticket_price("rail", 0.85), "set_ticket_price with 'rail' alias accepted")
	assert_fn.call(is_equal_approx(world.transit.ticket_price("train"), 0.85), "train ticket price updated via rail alias")
	assert_fn.call(is_equal_approx(world.transit.ticket_price("rail"), 0.85), "rail ticket price returns 0.85")

	# Record traffic and step month
	world.transit.record_journey([[1, 0, 1], [2, 0, 1]], 100.0)
	world.transit.finish_traffic_step(world)

	var income: int = world.transit.step_month(world)
	assert_fn.call(income > 0, "Monthly fare income collected (> 0)")
	assert_fn.call(world.transit.last_income == income, "last_income matches step_month return")
	assert_fn.call(world.transit.last_cost > 0, "Transit operating upkeep recorded")
	assert_fn.call(world.transit.farebox_recovery > 0.0, "farebox_recovery ratio calculated")

	# Check mode breakdown
	assert_fn.call(int(world.transit.month_income_by_mode.get("bus", 0)) > 0, "Bus monthly income recorded")
	assert_fn.call(int(world.transit.month_income_by_mode.get("metro", 0)) > 0, "Metro monthly income recorded")
	assert_fn.call(int(world.transit.month_cost_by_mode.get("bus", 0)) > 0, "Bus monthly upkeep recorded")
	assert_fn.call(int(world.transit.month_cost_by_mode.get("metro", 0)) > 0, "Metro monthly upkeep recorded")


static func _test_system_summary(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(60, 20), "avenue")
	world.command_bus.build_transit_line("bus", [Vector2i(10, 20), Vector2i(30, 20)], 2, "Bus A")
	world.command_bus.build_transit_line("tram", [Vector2i(30, 20), Vector2i(50, 20)], 3, "Tram B")
	world.command_bus.build_transit_line("metro", [Vector2i(30, 20), Vector2i(30, 45)], 4, "Metro C")

	world.transit.record_journey([[1, 0, 1], [2, 0, 1]], 80.0)
	world.transit.finish_traffic_step(world)
	world.transit.step_month(world)

	var summary: Dictionary = world.transit.system_summary()
	assert_fn.call(not summary.is_empty(), "system_summary returns non-empty dict")
	assert_fn.call(int(summary["total_lines"]) == 3, "system_summary reports 3 total lines")
	assert_fn.call(int(summary["total_vehicles"]) == 9, "system_summary reports 9 total vehicles")
	assert_fn.call(int(summary["total_stops"]) >= 4, "system_summary reports stops")
	assert_fn.call(int(summary["total_interchanges"]) >= 1, "system_summary reports at least 1 interchange")
	assert_fn.call(is_equal_approx(float(summary["daily_riders"]), 80.0), "system_summary reports 80 daily riders")
	assert_fn.call(is_equal_approx(float(summary["daily_transfers"]), 80.0), "system_summary reports 80 daily transfers")
	assert_fn.call(int(summary["month_income"]) > 0, "system_summary reports positive month income")
	assert_fn.call(int(summary["month_cost"]) > 0, "system_summary reports positive month cost")

	var modes: Dictionary = summary["modes"] as Dictionary
	assert_fn.call(modes.has("bus") and modes.has("tram") and modes.has("metro") and modes.has("train"), "system_summary modes contains all core modes")
	assert_fn.call((summary["interchanges"] as Array).size() >= 1, "system_summary lists interchanges")
	assert_fn.call((summary["busiest_lines"] as Array).size() >= 1, "system_summary lists busiest lines")


static func _test_save_load_compatibility(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(60, 20), "avenue")
	world.command_bus.build_transit_line("bus", [Vector2i(10, 20), Vector2i(30, 20)], 3, "East Bus")
	world.command_bus.build_transit_line("metro", [Vector2i(30, 20), Vector2i(30, 45)], 4, "North Metro")
	world.command_bus.set_transfer_discount(0.5)
	world.command_bus.set_ticket_price("bus", 0.25)
	world.transit.record_journey([[1, 0, 1], [2, 0, 1]], 50.0)
	world.transit.finish_traffic_step(world)
	world.transit.step_month(world)

	var path: String = "user://test_public_transport.save"
	assert_fn.call(SaveLoad.save_to_file(world, path), "Save city with public transport system")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "Loaded city is not null")
	if loaded != null:
		assert_fn.call(loaded.transit.lines.size() == 2, "Loaded city has 2 transit lines")
		assert_fn.call(is_equal_approx(loaded.transit.transfer_discount, 0.5), "transfer_discount survives save/load")
		assert_fn.call(is_equal_approx(loaded.transit.ticket_price("bus"), 0.25), "bus ticket price survives save/load")
		assert_fn.call(loaded.transit.total_daily_transfers >= 0.0, "total_daily_transfers is valid in loaded world")

		var summary: Dictionary = loaded.transit.system_summary()
		assert_fn.call(int(summary["total_lines"]) == 2, "system_summary works cleanly after load")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
