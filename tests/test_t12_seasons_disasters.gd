extends RefCounted
## V3-881 T12: plan for a hot season, then lose and recover one source during a disaster.


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(45, 48, 48)
	world.terrain.heights.fill(12.0)
	world.funds = 500000
	world.milestones.enforce_unlocks = false
	world.wide.set_climate("hot")
	var bus: CommandBus = world.command_bus
	var tower: Vector2i = Vector2i(12, 19)
	var backup: Vector2i = Vector2i(42, 19)
	var home: Vector2i = Vector2i(28, 21)
	bus.place_road(Vector2i(4, 20), Vector2i(45, 20), "road")
	bus.place_service(Vector2i(34, 21), "gas_plant")
	check.call(bus.place_service(tower, "water_tower"), "T12: the city starts with one tower")
	bus.zone_area(Rect2i(home, Vector2i(3, 3)), Zones.Type.RESIDENTIAL_HIGH)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(home.x, home.y)
	var fixture: Dictionary = world.building_registry.get_def("res_h_t1_2x2").duplicate()
	# A fixed residential load isolates the seasonal balance from how quickly zoning grows.
	fixture["residents"] = 600
	fixture["water_use"] = 87
	# Not a tower: a tower on a plain road declines and empties, and this load has to stay.
	fixture["density"] = 1
	world.spawn_building(int(lot["id"]), fixture)

	world.tick(world.ticks_per_month)
	var winter: Dictionary = world.utilities.get_balance(world, "water_source")
	check.call(world.demand_model.pop_total >= 400 and int(winter["use"]) < int(winter["supply"]),
		"T12: the single tower meets present demand in the cooler month")
	check.call(world.wide.season_warning.contains("water"), "T12: the monthly forecast warns that hotter weather will exceed the tower capacity")
	check.call(bus.place_service(backup, "water_tower"), "T12: the city adds a spare tower before the hot season")
	world.tick(world.ticks_per_month * 3)
	var summer: Dictionary = world.utilities.get_balance(world, "water_source")
	check.call(int(summer["use"]) > int(winter["use"]) and int(summer["supply"]) > int(summer["use"])
		and world.wide.season_warning.is_empty(), "T12: usage rises but the extra tower prevents the predicted shortage")

	check.call(world.wide.disasters.schedule(world, "meteor", tower), "T12: a meteor warning is issued for the first tower")
	world.tick(1)
	world = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	var event: Dictionary = world.wide.disasters.active_event()
	check.call(world.wide.climate == "hot" and event.get("phase") == "warning" and int(event.get("warn_days", -1)) == 1,
		"T12: a reload preserves the climate and the last day of the warning")
	world.tick(1)
	var impact: Dictionary = world.utilities.get_balance(world, "water_source")
	check.call(int(impact["supply"]) == 100 and world.wide.disasters.repairs.jobs.size() > 0,
		"T12: the impact disables one tower while the second remains in service")
	world.tick(45)
	var repaired: Dictionary = world.utilities.get_balance(world, "water_source")
	check.call(int(repaired["supply"]) == int(summer["supply"]) and world.wide.disasters.repairs.jobs.is_empty(),
		"T12: repairs restore both towers")
	check.call(world.road_graph.has_road(Vector2i(12, 20)) and world.lot_has_water(home),
		"T12: after repairs the main road and residential water service are both working")
