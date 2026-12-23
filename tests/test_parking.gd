class_name TestParking
extends RefCounted
## With the Parking switch on, businesses that cannot fit their cars need car parks, garages or public transport.


static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(5, 128, 128)
	w.terrain.heights.fill(2.0)
	w.cheats.set_flag(w, "unlimited_money", true)
	w.milestones.enforce_unlocks = false
	w.command_bus.place_road(Vector2i(20, 40), Vector2i(60, 40), "road")
	w.buildings[9001] = {"id": 9001, "origin": Vector2i(30, 38), "size": Vector2i(2, 2), "zone_cat": Zones.Category.COMMERCIAL, "jobs": 200}
	w.parking.step(w)
	check.call(not w.options.parking and w.parking.earnings() == 1.0, "Parking: off in a new city, and costs nothing")
	CityOptions.set_value(w, "parking", true)
	check.call(w.parking.need == 76.0 and w.parking.missing == 76.0 and w.parking.short_at(Vector2i(30, 38)), "Parking: an office fits some cars and is short of the rest (%d)" % roundi(w.parking.missing))
	check.call(w.parking.earnings() < 0.95, "Parking: and earns less")
	check.call(w.command_bus.place_service(Vector2i(34, 38), "car_park"), "Parking: a car park can be built")
	w.parking.step(w)
	check.call(w.parking.missing == 0.0 and w.parking.earnings() == 1.0, "Parking: with 80 spaces nothing is missing")
	w.command_bus.bulldoze(Rect2i(34, 38, 2, 2))
	for x: int in range(30, 40):
		w.road_graph.extras.middle[Vector2i(x, 40)] = "parking"
	w.parking.step(w)
	check.call(w.parking.missing == 0.0, "Parking: parking lanes and space under flyovers count too")
	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(again.options.parking, "Parking: the switch is saved")
	for id: String in ["car_park", "parking_garage"]:
		check.call(LandmarkBuilder.get_mesh(id, Vector2i(2, 2), 8.0).get_surface_count() > 0, "Parking: %s has a model" % id)
