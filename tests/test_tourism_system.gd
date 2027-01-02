class_name TestTourismSystem
extends RefCounted
## JOB 21 (Tourism): landmarks, hotels, airport, and cruise port bring visitors who spend money and use public transport.


static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(11, 64, 64)
	w.terrain.heights.fill(2.0)
	w.milestones.enforce_unlocks = false
	w.funds = 500000
	w.month_count = 6 # July (summer)

	# 1. Cruise port definition exists in services.json and unlocks tourism access
	var cp_def: Dictionary = w.services.get_def("cruise_port")
	check.call(not cp_def.is_empty() and float(cp_def.get("attraction", 0.0)) > 0.0, "Tourism: cruise_port def loaded with positive attraction")

	# 2. Road to border + landmark brings visitors and earns visitor income
	w.command_bus.place_road(Vector2i(0, 30), Vector2i(40, 30), "avenue")
	w.neighbours.refresh_connections(w)
	var base_access: float = Specialisations.access(w)
	check.call(w.command_bus.place_service(Vector2i(10, 27), "museum"), "Tourism: museum placed beside avenue")
	var net_landmark: int = w.specialisations.step_month(w)
	var vis_landmark: float = float(w.specialisations.amounts.get("tourism", 0.0))
	check.call(vis_landmark > 0.0 and net_landmark > 0, "Tourism: landmark brings visitors (%.1f) and income ($%d)" % [vis_landmark, net_landmark])
	check.call(float(w.specialisations.tourism_breakdown.get("landmarks", 0.0)) > 0.0, "Tourism: breakdown records landmark visitors")

	# 3. Adding a hotel turns visitors into overnight guests and increases tourism revenue
	var inc_no_hotel: float = float(w.specialisations.incomes.get("tourism", 0.0))
	check.call(w.command_bus.place_service(Vector2i(16, 28), "hotel"), "Tourism: hotel placed beside avenue")
	w.specialisations.step_month(w)
	var inc_with_hotel: float = float(w.specialisations.incomes.get("tourism", 0.0))
	check.call(w.specialisations.guests(w) > 0.0, "Tourism: hotel accommodates overnight guests")
	check.call(inc_with_hotel > inc_no_hotel, "Tourism: overnight hotel guests increase revenue (%.1f > %.1f)" % [inc_with_hotel, inc_no_hotel])
	check.call(Hotels.hotel_tiles(w).size() >= 1, "Tourism: Hotels.hotel_tiles finds placed hotel road tile")

	# 4. Adding an airport raises access and brings direct airport arrivals
	check.call(w.command_bus.place_service(Vector2i(20, 31), "airport"), "Tourism: airport placed beside avenue")
	var access_air: float = Specialisations.access(w)
	check.call(access_air > base_access + 0.45, "Tourism: airport boosts access (%.2f > %.2f)" % [access_air, base_access])
	w.specialisations.step_month(w)
	var vis_air: float = float(w.specialisations.amounts.get("tourism", 0.0))
	check.call(vis_air > vis_landmark, "Tourism: airport raises total visitors (%.1f > %.1f)" % [vis_air, vis_landmark])
	check.call(float(w.specialisations.tourism_breakdown.get("airport", 0.0)) > 0.0, "Tourism: breakdown records airport arrivals")

	# 5. Adding a cruise port on water raises access and adds cruise arrivals
	for y: int in range(0, 6):
		for x: int in range(0, 20):
			w.terrain.heights[y * w.width + x] = -2.0
	w.command_bus.place_road(Vector2i(4, 12), Vector2i(20, 12), "avenue")
	w.command_bus.place_road(Vector2i(10, 12), Vector2i(10, 30), "avenue")
	check.call(w.command_bus.place_service(Vector2i(5, 6), "cruise_port"), "Tourism: cruise_port placed beside water and avenue")
	var access_cp: float = Specialisations.access(w)
	check.call(access_cp > access_air + 0.40, "Tourism: cruise port boosts access (%.2f > %.2f)" % [access_cp, access_air])
	check.call(Hotels.near_sight(w, Vector2i(12, 13)), "Tourism: hotels recognize cruise port as a magnet")
	w.specialisations.step_month(w)
	check.call(float(w.specialisations.tourism_breakdown.get("cruise_port", 0.0)) > 0.0, "Tourism: breakdown records cruise port arrivals")

	# 6. Visitor trips include gateway-to-sight, gateway-to-hotel, and hotel-to-sight routes
	var trips: Array[Dictionary] = Travellers.trips(w)
	var visit_trips: int = 0
	for t: Dictionary in trips:
		if str(t.get("kind", "")) == Travellers.KIND:
			visit_trips += 1
	check.call(visit_trips >= 2, "Tourism: Travellers emits gateway/hotel/sight visit trips (%d)" % visit_trips)

	# 7. Save/load round-trip and old-save backward compatibility
	var saved: Dictionary = SaveLoad.save_to_dict(w)
	var loaded: SimWorld = SaveLoad.load_from_dict(saved)
	check.call(loaded.specialisations.tourism_breakdown.has("airport"), "Tourism: tourism_breakdown survives save/load")
	var old_save: Dictionary = saved.duplicate(true)
	if old_save.has("runtime") and (old_save["runtime"] as Dictionary).has("specialisations"):
		(old_save["runtime"]["specialisations"] as Dictionary).erase("tourism_breakdown")
	var from_old: SimWorld = SaveLoad.load_from_dict(old_save)
	check.call(from_old.specialisations.tourism_breakdown.is_empty(), "Tourism: old saves without tourism_breakdown load cleanly")
