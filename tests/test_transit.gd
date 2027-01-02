class_name TestTransit
extends RefCounted
## Bus, tram, metro, train and ferry lines: building them, who rides, what they cost and earn, and keeping them in a save.


static func run(assert_fn: Callable) -> void:
	_test_building(assert_fn)
	_test_removed_stop_state(assert_fn)
	_test_partial_card_refresh(assert_fn)
	_test_riders_and_money(assert_fn)
	_test_historic_rail_cost(assert_fn)
	_test_other_modes(assert_fn)
	_test_save_and_removal(assert_fn)
	_test_changing_lines(assert_fn)
	_test_shoppers_and_pupils(assert_fn)
	_test_next_door(assert_fn)
	assert_fn.call(TransitPanel.coverage_tip(0).contains("several lines") and TransitPanel.coverage_tip(2).contains("2 lines") and TransitPanel.coverage_tip(1).contains("1 line so far"), "The transit panel explains that a town needs several lines")


static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(9, 96, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	return world


## A town along one road with homes at the west end and jobs at the east end.
static func _town(world: SimWorld) -> Array[int]:
	world.command_bus.place_road(Vector2i(4, 20), Vector2i(80, 20), "road")
	world.command_bus.zone_area(Rect2i(4, 18, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(76, 18, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var home: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(4, 18)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	var work: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(76, 18)["id"]), world.building_registry.get_def("ind_l_t1_2x2"), false)
	world.aging.set_mix(world.buildings[home], world.aging.split_residents(800))
	(world.buildings[work] as Dictionary)["jobs"] = 900
	return [home, work]


static func _test_building(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	_town(world)
	var before: int = world.funds
	assert_fn.call(not world.command_bus.build_transit_line("bus", [Vector2i(10, 21), Vector2i(60, 20)]), "A bus stop off the road is refused")
	assert_fn.call(not world.command_bus.build_transit_line("bus", [Vector2i(10, 20)]), "A line needs at least two stops")
	assert_fn.call(world.funds == before, "A refused line costs nothing")
	var ok: bool = world.command_bus.build_transit_line("bus", [Vector2i(8, 20), Vector2i(70, 20)], 3)
	assert_fn.call(ok and world.transit.lines.size() == 1, "A bus line can be built on a road")
	var spent: int = before - world.funds
	assert_fn.call(spent == 2 * 150 + 3 * 6000, "A bus line costs its stops plus its buses (%d)" % spent)
	var info: Dictionary = world.transit.plan(world, "tram", [Vector2i(8, 20), Vector2i(70, 20)], 2)
	assert_fn.call(bool(info["ok"]) and int(info["cost"]) > spent, "A tram line costs more than a bus line, because of the rails")
	assert_fn.call(world.command_bus.set_transit_line(1, {"vehicles": 5, "fare": 0.35}), "Vehicles and fare can be changed")
	var line: Dictionary = world.transit.lines[1] as Dictionary
	assert_fn.call(int(line["vehicles"]) == 5 and is_equal_approx(float(line["fare"]), 0.35), "The new vehicles and fare stick")
	assert_fn.call(float(line["headway"]) < float(line["round_trip"]), "More vehicles mean shorter waits")


static func _test_riders_and_money(assert_fn: Callable) -> void:
	var plain: SimWorld = _world()
	_town(plain)
	plain.traffic.step(plain)
	var car_only: float = 0.0
	for v: Variant in plain.traffic.edge_volumes.values():
		car_only = maxf(car_only, float(v))
	var world: SimWorld = _world()
	_town(world)
	world.command_bus.build_transit_line("bus", [Vector2i(6, 20), Vector2i(40, 20), Vector2i(77, 20)], 4)
	world.traffic.step(world)
	var line: Dictionary = world.transit.lines[1] as Dictionary
	assert_fn.call(float(line["daily_riders"]) > 50.0, "People ride the bus (%d a day)" % roundi(float(line["daily_riders"])))
	# Use the actual traffic simulation on two copies of the same city,
	# not the separate experimental ticket-price model or invented riders.
	var original_fare: float = world.transit.ticket_price("bus")
	var original_funds: int = world.funds
	var original_daily: float = float(line["daily_riders"])
	var snapshot: Dictionary = SaveLoad.save_to_dict(world)
	var low: Dictionary = TransitSystem.forecast_ticket_price(snapshot.duplicate(true), "bus", 0.0)
	var high: Dictionary = TransitSystem.forecast_ticket_price(snapshot.duplicate(true), "bus", 2.0)
	assert_fn.call(float(low["daily"]) > float(high["daily"]) and int(low["income"]) == 0, "Fare preview: real traffic assignment predicts fewer boardings for expensive fares")
	assert_fn.call(int(high["income"]) == roundi(float(high["daily"]) * float(world.transit.cfg["workdays_per_month"]) * 2.0), "Fare preview uses actual budget fare accounting")
	assert_fn.call(is_equal_approx(world.transit.ticket_price("bus"), original_fare) and world.funds == original_funds and is_equal_approx(float(line["daily_riders"]), original_daily), "Fare estimates never apply the proposal or change live traffic or funds")
	var with_bus: float = 0.0
	for v: Variant in world.traffic.edge_volumes.values():
		with_bus = maxf(with_bus, float(v))
	assert_fn.call(with_bus < car_only, "Riders come off the road (%.0f cars against %.0f)" % [with_bus, car_only])
	var stop_riders: Array = line["stop_riders"] as Array
	assert_fn.call(stop_riders.size() == 3 and float(stop_riders[0]) > 0.0 and float(stop_riders[2]) > 0.0, "Both end stops see people get on and off")
	var funds_before: int = world.funds
	world.tick(30)
	assert_fn.call(int(line["income"]) > 0 and int(line["cost"]) > 0, "The line collects fares (%d) and has running costs (%d)" % [int(line["income"]), int(line["cost"])])
	assert_fn.call(world.budget.last_transit_income == int(line["income"]), "Fares reach the city budget")
	assert_fn.call(world.budget.last_department_cost.get("transit", 0) == world.transit.upkeep(), "Running costs are in the budget")
	assert_fn.call(world.funds != funds_before, "Funds move with the month")
	# A very dear ticket empties the bus.
	world.command_bus.set_transit_line(1, {"fare": 2.0})
	var cheap_riders: float = float(line["daily_riders"])
	world.traffic.step(world)
	assert_fn.call(float(line["daily_riders"]) < cheap_riders, "A higher fare means fewer riders")
	world.command_bus.set_transit_line(1, {"fare": 0.0, "vehicles": 1})
	world.traffic.step(world)
	assert_fn.call(float(line["load"]) >= 0.0, "The line reports how full it gets")


static func _test_other_modes(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	assert_fn.call(world.command_bus.build_transit_line("metro", [Vector2i(10, 30), Vector2i(40, 30), Vector2i(70, 40)]), "A metro line can be built across land")
	assert_fn.call(world.command_bus.build_transit_line("train", [Vector2i(10, 50), Vector2i(80, 50)]), "A train line can be built across land")
	assert_fn.call(not world.command_bus.build_transit_line("ferry", [Vector2i(10, 5), Vector2i(30, 5)]), "A ferry needs water between its docks")
	# A strip of water across the middle of the map.
	for x: int in range(0, 97):
		for y: int in range(8, 13):
			world.terrain.set_corner_height(x, y, -10.0)
	assert_fn.call(world.command_bus.build_transit_line("ferry", [Vector2i(30, 6), Vector2i(30, 13)]), "A ferry crosses the water between two shores")
	var dry: Dictionary = world.transit.plan(world, "train", [Vector2i(60, 30), Vector2i(60, 43)], 2)
	var wet: Dictionary = world.transit.plan(world, "train", [Vector2i(30, 3), Vector2i(30, 16)], 2)
	assert_fn.call(bool(wet["ok"]) and int(wet["cost"]) > int(dry["cost"]), "A train crosses water on a rail bridge, which costs more")
	assert_fn.call(bool(world.transit.plan(world, "metro", [Vector2i(30, 3), Vector2i(30, 16)], 2)["ok"]), "The metro runs under water")
	assert_fn.call(not world.command_bus.build_transit_line("ferry", [Vector2i(30, 9), Vector2i(30, 13)]), "A ferry dock cannot be in the water")
	var ferry: Dictionary = {}
	for l_v: Variant in world.transit.lines.values():
		if str((l_v as Dictionary)["mode"]) == "ferry":
			ferry = l_v as Dictionary
	assert_fn.call(not ferry.is_empty() and (ferry["path"] as Array).size() >= 8, "The ferry route runs across the water")


static func _test_save_and_removal(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	_town(world)
	world.command_bus.build_transit_line("bus", [Vector2i(6, 20), Vector2i(77, 20)], 2, "Harbour Line")
	world.command_bus.build_transit_line("metro", [Vector2i(10, 40), Vector2i(60, 40)])
	world.tick(30)
	var path: String = "user://test_transit.save"
	assert_fn.call(SaveLoad.save_to_file(world, path), "A city with transit lines saves")
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null and loaded.transit.lines.size() == 2, "Transit lines survive a save")
	if loaded != null:
		assert_fn.call(str((loaded.transit.lines[1] as Dictionary)["name"]) == "Harbour Line", "Line names survive a save")
		assert_fn.call(loaded.transit.next_line_id == 3, "New lines carry on numbering after a load")
		loaded.command_bus.bulldoze(Rect2i(60, 40, 1, 1))
		assert_fn.call(loaded.transit.lines.size() == 1, "Bulldozing a line's stop removes a line left with one stop")
		loaded.command_bus.bulldoze(Rect2i(30, 20, 3, 1))
		assert_fn.call(bool((loaded.transit.lines[1] as Dictionary)["broken"]), "Cutting the road breaks the bus line")
		loaded.command_bus.place_road(Vector2i(30, 20), Vector2i(32, 20), "road")
		assert_fn.call(not bool((loaded.transit.lines[1] as Dictionary)["broken"]), "Mending the road mends the line")
		assert_fn.call(loaded.command_bus.remove_transit_line(1) and loaded.transit.lines.is_empty(), "A line can be removed")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Homes in the west have a bus to the middle, jobs in the east have a tram from there.
static func _test_changing_lines(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	_town(world)
	world.command_bus.build_transit_line("bus", [Vector2i(6, 20), Vector2i(38, 20)], 8)
	assert_fn.call(world.transit.consider(world, Vector2i(5, 20), Vector2i(77, 20), 20.0).is_empty(), "One line that stops halfway takes nobody to work")
	world.command_bus.build_transit_line("tram", [Vector2i(41, 20), Vector2i(77, 20)], 8)
	var trip: Dictionary = world.transit.consider(world, Vector2i(5, 20), Vector2i(77, 20), 20.0)
	assert_fn.call((trip.get("rides", []) as Array).size() == 2, "Two lines that meet do, with one change")
	world.traffic.step(world)
	var bus: float = float((world.transit.lines[1] as Dictionary)["daily_riders"])
	var tram: float = float((world.transit.lines[2] as Dictionary)["daily_riders"])
	assert_fn.call(bus > 50.0 and absf(bus - tram) < 1.0, "The same people ride both lines (%d and %d)" % [roundi(bus), roundi(tram)])
	assert_fn.call(absf(world.transit.total_daily_riders - bus) < 1.0, "The city counts them once")
	world.command_bus.build_transit_line("bus", [Vector2i(6, 20), Vector2i(77, 20)], 16)
	assert_fn.call((world.transit.consider(world, Vector2i(5, 20), Vector2i(77, 20), 20.0)["rides"] as Array).size() == 1, "Nobody changes when a direct line is quicker")
	world.command_bus.remove_transit_line(3)
	world.command_bus.remove_transit_line(2)
	world.command_bus.build_transit_line("tram", [Vector2i(48, 20), Vector2i(77, 20)], 8)
	assert_fn.call(world.transit.consider(world, Vector2i(5, 20), Vector2i(77, 20), 20.0).is_empty(), "Stops ten tiles apart are too far to change")


static func _test_shoppers_and_pupils(assert_fn: Callable) -> void:
	for kind: String in ["shop", "school"]:
		var world: SimWorld = _world()
		_town(world)
		world.command_bus.build_transit_line("bus", [Vector2i(6, 20), Vector2i(77, 20)], 12)
		var cars: Array[float] = []
		for on: bool in [false, true]:
			world.traffic._prepare_step_state(world)
			world.traffic._transit_on = on
			world.traffic._st_edge_volumes.clear()
			world.traffic._process_delivery({"src": Vector2i(6, 20), "dst": Vector2i(77, 20), "trucks": 100.0, "kind": kind}, world.road_graph)
			cars.append(float(world.traffic._st_edge_volumes.values().max()))
		assert_fn.call(cars[1] < cars[0] * 0.95, "A bus takes %s trips off the road (%.0f cars, was %.0f)" % [kind, cars[1], cars[0]])
		world.transit.finish_traffic_step(world)
		assert_fn.call(float((world.transit.lines[1] as Dictionary)["daily_riders"]) > 1.0, "And the line counts them")


static func _test_next_door(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_road(Vector2i(0, 20), Vector2i(80, 20), "road")
	world.demand_model.pop_total = 10000
	world.command_bus.build_transit_line("bus", [Vector2i(5, 20), Vector2i(40, 20)], 8)
	assert_fn.call(world.transit.sides_reached(world) == 0, "A line that stops short of the edge does not reach the city next door")
	var before: float = Specialisations.access(world)
	world.command_bus.build_transit_line("bus", [Vector2i(1, 20), Vector2i(40, 20), Vector2i(60, 20)], 8)
	assert_fn.call(str((world.transit.lines_next_door(world)[2] as Dictionary)["side"]) == "west", "A stop at the edge does")
	assert_fn.call(Specialisations.access(world) > before, "Visitors reach the city more easily")
	world.transit.finish_traffic_step(world)
	var riders: float = float((world.transit.lines[2] as Dictionary)["daily_riders"])
	assert_fn.call(riders > 10.0 and riders <= 45.0 and float((world.transit.lines[1] as Dictionary)["daily_riders"]) == 0.0, "And people travel to and from it (%.0f a day)" % riders)
	world.command_bus.set_transit_line(2, {"fare": 2.0})
	world.transit.finish_traffic_step(world)
	assert_fn.call(float((world.transit.lines[2] as Dictionary)["daily_riders"]) < riders, "A dear ticket keeps them away")
	world.wide.empty_sides = ["west"] as Array[String]
	assert_fn.call(world.transit.lines_next_door(world).is_empty(), "With the neighbours switched off nobody lives there")


static func _test_partial_card_refresh(check: Callable) -> void:
	var world := _world()
	_town(world)
	world.command_bus.build_transit_line("bus", [Vector2i(8, 20), Vector2i(70, 20)], 3)
	var panel := TransitPanel.new()
	panel._world = world
	panel._list = VBoxContainer.new()
	panel._summary = Label.new()
	panel.add_child(panel._list)
	panel.add_child(panel._summary)
	var card := VBoxContainer.new()
	card.name = "Line1"
	panel._list.add_child(card)
	var count := Label.new()
	count.name = "Count"
	card.add_child(count)
	panel._update_numbers()
	check.call(count.text.strip_edges() == "3", "Transit refresh updates surviving controls even when Stats and Load are absent")
	panel.free()


static func _test_historic_rail_cost(check: Callable) -> void:
	var world := _world()
	var transit: TransitSystem = world.transit
	var a := Vector2i(2, 2)
	var b := Vector2i(3, 2)
	var c := Vector2i(4, 2)
	var line: Dictionary = {"mode": "train", "stops": [a, c], "path": [a, b, c], "vehicles": 1}
	transit.lines[1] = line
	transit.tracks["train"] = {a: 1, b: 1, c: 1}
	var full_cost: int = transit.line_upkeep(line)
	transit.historic_rail[a] = true
	transit.historic_rail[b] = true
	var reduced: int = transit.line_upkeep(line)
	check.call(reduced < full_cost, "Historic rail does not incur per-line track upkeep")
	check.call(reduced == transit.upkeep(), "Single train line expense agrees with actual network budget charge")


static func _test_removed_stop_state(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	_town(world)
	var built: bool = world.command_bus.build_transit_line("bus", [Vector2i(8, 20), Vector2i(40, 20), Vector2i(70, 20)], 2)
	assert_fn.call(built, "Stop removal regression: three-stop line built")
	if not built:
		return
	var line: Dictionary = world.transit.lines[1]
	line["broken"] = true
	line["stop_riders"] = [12, 34, 56]
	world.transit._acc[1] = {}
	assert_fn.call(world.transit.remove_stops_in(world, Rect2i(40, 20, 1, 1)), "Removing middle bus stop changes the line")
	assert_fn.call(world.transit.lines.has(1) and not bool(line["broken"]) and (line["stops"] as Array).size() == 2 and (line["stop_riders"] as Array).is_empty() and not world.transit._acc.has(1), "Rerouted bus line clears old broken and stop rider state")
