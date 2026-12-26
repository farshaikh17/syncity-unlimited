extends RefCounted


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(32, 48, 48)
	world.terrain.heights.fill(3.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	world.command_bus.place_road(Vector2i(0, 20), Vector2i(47, 20), "road")
	world.neighbours.refresh_connections(world)
	world.wide.visitor_pool = -1
	world.wide.commute_out = 2
	world.wide.commute_in = 2
	world.traffic.unemployed_workers = 90
	world.wide.neighbour_openings = 50
	world.wide.neighbour_seekers = 30
	check.call(Travellers.going_out(world) == 50.0, "Outbound commuters are capped by jobs next door")
	check.call(Travellers.coming_in(world) == 30.0, "Inbound commuters are capped by available neighbour workers")
	check.call(Travellers.trips(world).is_empty(), "Without homes and workplaces no routes are created")
	world.buildings[1] = {"origin": Vector2i(7, 19), "zone_cat": Zones.Category.RESIDENTIAL, "residents": 80}
	world.buildings[2] = {"origin": Vector2i(40, 19), "zone_cat": Zones.Category.INDUSTRIAL, "jobs": 100}
	var trips: Array[Dictionary] = Travellers.trips(world)
	check.call(trips.size() == 2, "One occupied home and one workplace produce two directions of travel")
	if trips.size() == 2:
		check.call(trips[0]["dst"] == Vector2i(0, 20) and is_equal_approx(float(trips[0]["trucks"]), 30.0),
			"Fifty outbound commuters use thirty cars and the closer west exit")
		check.call(trips[1]["src"] == Vector2i(47, 20) and is_equal_approx(float(trips[1]["trucks"]), 18.0),
			"Thirty inbound commuters use eighteen cars and the closer east entrance")
	else:
		check.call(false, "Both the inbound and outbound routes must exist")
	world.buildings[1]["abandoned"] = true
	trips = Travellers.trips(world)
	check.call(trips.size() == 1 and trips[0]["src"] == Vector2i(47, 20), "An abandoned home stops generating outbound traffic")
	world.traffic.unemployed_workers = 10
	check.call(Travellers.going_out(world) == 10.0, "The mayor cannot send more workers out than are available locally")
