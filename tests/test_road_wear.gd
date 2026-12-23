extends RefCounted
## Road wear, accidents, their off switch, and one ticket price for a kind of transport.


static func run(assert_fn: Callable) -> void:
	var world := SimWorld.new(1, 64, 64)
	world.terrain.heights.fill(10.0)
	world.milestones.enforce_unlocks = false
	world.funds = 1000000
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(30, 20), "road")
	var rg: RoadGraph = world.road_graph
	var at := Vector2i(20, 20)
	var eid: int = rg.get_edge_for_tile(at)
	var free_minutes: float = rg.get_edge_minutes(eid, 0.0)
	var wear: RoadWear = world.road_wear
	wear.worn[at] = 0
	wear.accidents[at] = 2
	wear.apply(rg)
	assert_fn.call(rg.get_edge_minutes(eid, 0.0) > free_minutes + RoadWear.ACCIDENT_MINUTES, "A worn road with an accident is slow")
	wear.step_day(world)
	wear.step_day(world)
	assert_fn.call(wear.accidents.is_empty() and rg.get_edge_minutes(eid, 0.0) < free_minutes + RoadWear.ACCIDENT_MINUTES, "An accident is cleared after its days")
	SaveLoad.save_to_file(world, "user://wear_test.city")
	assert_fn.call(SaveLoad.load_from_file("user://wear_test.city").road_wear.worn.has(at), "Worn roads are saved")
	var cost: int = wear.step_month(world)
	assert_fn.call(cost > 0 and wear.worn.is_empty() and is_equal_approx(rg.get_edge_minutes(eid, 0.0), free_minutes), "Crews repair it and it costs money")
	wear.worn[at] = 0
	CityOptions.set_value(world, "road_wear", false)
	assert_fn.call(wear.worn.is_empty() and wear.step_month(world) == 0, "The switch turns it all off")

	world.command_bus.set_ticket_price("bus", 1.25)
	assert_fn.call(world.command_bus.build_transit_line("bus", [Vector2i(12, 20), Vector2i(28, 20)]), "A bus line")
	var line: Dictionary = world.transit.lines.values()[0]
	assert_fn.call(is_equal_approx(float(line["fare"]), 1.25), "A new line charges the price set for its kind")
	world.command_bus.set_ticket_price("bus", 0.5)
	assert_fn.call(is_equal_approx(float(line["fare"]), 0.5), "Changing the price changes every line of the kind")
