class_name TestFreightSystem
extends RefCounted
## Tests for freight hubs (stations, seaport, airport) moving goods and earning freight income (Job 15).


static func run(assert_fn: Callable) -> void:
	_test_freight_hubs_ways_out(assert_fn)
	_test_hub_naming(assert_fn)
	_test_freight_income_and_budget(assert_fn)
	_test_trade_without_border_road(assert_fn)
	_test_freight_station_road_share(assert_fn)
	_test_inactive_hubs(assert_fn)


static func _test_freight_hubs_ways_out(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 48)
	world.milestones.enforce_unlocks = false
	world.funds = 1000000

	# Road that does not reach map borders (from x=10 to x=40, y=20)
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(40, 20), "road")

	# With no edge road and no hubs, ways_out is empty
	assert_fn.call(Freight.ways_out(world).is_empty(), "No ways out when road does not touch border")

	# Place freight station service building adjacent to road at (20, 21)
	world.services.service_buildings[1] = {
		"def_id": "freight_station",
		"origin": Vector2i(20, 21),
		"size": Vector2i(4, 3)
	}

	var ways: Array[Vector2i] = Freight.ways_out(world)
	assert_fn.call(not ways.is_empty(), "Freight station provides a freight way out of the city")
	assert_fn.call(ways.has(Vector2i(20, 20)), "Freight station connects to road tile at (20, 20)")

	# Place an airport
	world.services.service_buildings[2] = {
		"def_id": "airport",
		"origin": Vector2i(30, 21),
		"size": Vector2i(6, 6)
	}
	ways = Freight.ways_out(world)
	assert_fn.call(ways.has(Vector2i(30, 20)), "Airport connects to road tile at (30, 20)")


static func _test_hub_naming(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 48)
	world.services.service_buildings[1] = {"def_id": "freight_station", "origin": Vector2i(10, 10), "size": Vector2i(4, 3)}
	world.services.service_buildings[2] = {"def_id": "seaport", "origin": Vector2i(20, 10), "size": Vector2i(5, 4)}
	world.services.service_buildings[3] = {"def_id": "airport", "origin": Vector2i(30, 10), "size": Vector2i(6, 6)}
	world.services.service_buildings[4] = {"def_id": "trade_depot", "origin": Vector2i(40, 10), "size": Vector2i(4, 4)}

	# Border tile
	assert_fn.call(Freight.hub_kind(world, Vector2i(0, 10)) == "border", "Edge tile is border kind")
	assert_fn.call(Freight.hub_name(world, Vector2i(0, 10)) == "the road out of the city", "Border hub name is correct")

	# Adjacent tiles
	assert_fn.call(Freight.hub_kind(world, Vector2i(10, 9)) == "station", "Tile next to freight station is station kind")
	assert_fn.call(Freight.hub_name(world, Vector2i(10, 9)) == "the freight rail station", "Station hub name is correct")

	assert_fn.call(Freight.hub_kind(world, Vector2i(20, 9)) == "port", "Tile next to seaport is port kind")
	assert_fn.call(Freight.hub_name(world, Vector2i(20, 9)) == "the seaport", "Port hub name is correct")

	assert_fn.call(Freight.hub_kind(world, Vector2i(30, 9)) == "airport", "Tile next to airport is airport kind")
	assert_fn.call(Freight.hub_name(world, Vector2i(30, 9)) == "the airport", "Airport hub name is correct")

	assert_fn.call(Freight.hub_kind(world, Vector2i(40, 9)) == "depot", "Tile next to trade depot is depot kind")
	assert_fn.call(Freight.hub_name(world, Vector2i(40, 9)) == "the trade depot", "Trade depot hub name is correct")


static func _test_freight_income_and_budget(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 48)
	world.milestones.enforce_unlocks = false
	world.funds = 100000

	# Place internal road and seaport
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(40, 20), "road")
	world.services.service_buildings[1] = {"def_id": "seaport", "origin": Vector2i(15, 21), "size": Vector2i(5, 4)}

	# Add factory
	world.command_bus.zone_area(Rect2i(30, 18, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(30, 18)
	var bid: int = world.spawn_building(int(lot["id"]), world.building_registry.get_def("ind_l_t1_2x2"), false)
	(world.buildings[bid] as Dictionary)["jobs"] = 100

	# Step traffic so trucks move goods to port
	world.traffic.step(world)
	var report: Dictionary = Freight.monthly_report(world)
	assert_fn.call(int(report.get("goods_port", 0)) > 0 or float(report.get("moved_total", 0)) > 0.0, "Goods moved through port recorded in report")

	var income: int = Freight.monthly_income(world)
	assert_fn.call(income > 0, "Seaport earns freight handling income from moved cargo")

	var initial_funds: int = world.funds
	var summary: Dictionary = world.budget.step_month(world)
	assert_fn.call(int(summary.get("freight_income", 0)) == income, "Budget monthly summary contains freight income")
	assert_fn.call(world.budget.last_freight_income == income, "Budget last_freight_income matches")


static func _test_trade_without_border_road(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 48)
	world.milestones.enforce_unlocks = false
	# No border roads (roads_out == 0)
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(30, 20), "road")

	# With no port/airport/rail, specialisation trade is unlinked
	world.specialisations.step_month(world)
	var chains: Dictionary = world.specialisations.supply_chains()
	assert_fn.call(not bool(chains.get("linked", false)), "City without ports or border roads cannot trade")

	# Add seaport
	world.services.service_buildings[1] = {"def_id": "seaport", "origin": Vector2i(12, 21), "size": Vector2i(5, 4)}
	world.specialisations.step_month(world)
	chains = world.specialisations.supply_chains()
	assert_fn.call(bool(chains.get("linked", false)), "Seaport links city to outside trade even without border road")


static func _test_freight_station_road_share(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 48)
	world.milestones.enforce_unlocks = false
	assert_fn.call(is_equal_approx(Freight.road_share(world), 1.0), "Road share is 1.0 without rail freight")

	world.services.service_buildings[1] = {"def_id": "freight_station", "origin": Vector2i(10, 10), "size": Vector2i(4, 3)}
	assert_fn.call(is_equal_approx(Freight.road_share(world), 0.7), "Freight station moves 30% of goods off roads onto rail")


static func _test_inactive_hubs(check: Callable) -> void:
	var world := SimWorld.new(42, 64, 48)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(40, 20), "road")
	for state: String in ["unfinished", "broken", "finished"]:
		world.services.service_buildings.clear()
		var hub: Dictionary = {"def_id": "freight_station", "origin": Vector2i(20, 21), "size": Vector2i(4, 3)}
		if state != "finished":
			hub[state] = true
		world.services.service_buildings[1] = hub
		var ready: bool = state == "finished"
		check.call(Freight.ways_out(world).has(Vector2i(20, 20)) == ready, state + ": freight exit requires an operational hub")
		check.call((Freight.hub_kind(world, Vector2i(20, 20)) == "station") == ready, state + ": freight classification requires an operational hub")
		check.call(is_equal_approx(Freight.road_share(world), 0.7 if ready else 1.0), state + ": rail share requires operational station")
