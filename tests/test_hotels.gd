class_name TestHotels
extends RefCounted
## Hotels give visitors a bed, and visitors who stay the night spend more.


static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(5, 128, 128)
	w.terrain.heights.fill(2.0)
	w.cheats.set_flag(w, "unlimited_money", true)
	w.milestones.enforce_unlocks = false
	w.command_bus.place_road(Vector2i(0, 40), Vector2i(100, 40), "road")
	var s: Specialisations = w.specialisations
	s.amounts["tourism"] = 1000.0
	check.call(s.guests(w) == 0.0, "Hotels: nobody stays without beds")
	check.call(w.command_bus.place_service(Vector2i(10, 38), "hotel") and w.command_bus.place_service(Vector2i(20, 37), "grand_hotel"), "Hotels: both can be built")
	check.call(s.guests(w) == 600.0, "Hotels: up to six in ten visitors stay (%d)" % roundi(s.guests(w)))
	check.call(w.command_bus.extend(Vector2i(10, 38), "hotel_wing") and w.services.sum_bonus("hotel_beds") == 810.0, "Hotels: extra floors add beds (%d)" % roundi(w.services.sum_bonus("hotel_beds")))
	for id: String in ["hotel", "grand_hotel"]:
		check.call(LandmarkBuilder.get_mesh(id, Vector2i(3, 3), 8.0).get_surface_count() > 0, "Hotels: %s has a model" % id)
