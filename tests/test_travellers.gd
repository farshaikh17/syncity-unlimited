class_name TestTravellers
extends RefCounted
## People who cross the edge of the city drive on its roads: commuters both ways and visitors to sights.


static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(5, 128, 128)
	w.terrain.heights.fill(2.0)
	w.cheats.set_flag(w, "unlimited_money", true)
	w.milestones.enforce_unlocks = false
	w.command_bus.place_road(Vector2i(0, 40), Vector2i(60, 40), "road")
	w.command_bus.place_service(Vector2i(30, 35), "great_arena")
	w.neighbours.refresh_connections(w)
	check.call(Travellers.trips(w).is_empty(), "Travellers: nobody comes before there are visitors or commuters")
	w.specialisations.amounts["tourism"] = 400.0
	var trips: Array[Dictionary] = Travellers.trips(w)
	check.call(trips.size() == 1 and (trips[0]["src"] as Vector2i).x == 0 and float(trips[0]["trucks"]) == 100.0, "Travellers: visitors drive in from the edge to a sight %s" % str(trips))
	w.wide.commute_in = 2
	w.wide.neighbour_seekers = -1
	check.call(Travellers.coming_in(w) == 200.0, "Travellers: the commuters set are the ones who drive")
	var town: SimWorld = TestMapGrowth._town()
	var home: Dictionary = {}
	for b_v: Variant in town.buildings.values():
		home = b_v as Dictionary
		break
	var street: Vector2i = town.road_graph.nearest_road_tile(home["origin"] as Vector2i)
	town.command_bus.place_road(street, Vector2i(0, street.y), "road")
	town.neighbours.connected.append("west")
	town.wide.commute_out = 0
	var cars := func() -> float:
		var n: float = 0.0
		for t: Dictionary in Travellers.trips(town):
			n += float(t["trucks"])
		return n
	var before: float = cars.call()
	town.wide.commute_in = 2
	town.wide.neighbour_seekers = -1
	var after: float = cars.call()
	check.call(after > before, "Travellers: commuters drive in from next door (%d then %d cars, %d ways in)" % [before, after, town.neighbours.gate_tiles(town).size()])
	town.tick(town.ticks_per_month * 2)
