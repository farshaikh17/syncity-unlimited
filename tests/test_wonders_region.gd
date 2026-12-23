class_name TestWondersRegion
extends RefCounted
## Tourism wonders (V3-216): one of each in the region, and they bring visitors, cars and jobs.


static func _place_by_road(w: SimWorld, id: String) -> bool:
	for y: int in range(2, w.height - 8):
		for x: int in range(2, w.width - 8):
			if w.traffic.road_beside(w, Vector2i(x, y), Vector2i(5, 5)).x >= 0 and w.get_placement_problem(id, Vector2i(x, y)).is_empty():
				return w.command_bus.place_service(Vector2i(x, y), id)
	return false


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	w.funds = 10000000
	w.milestones.enforce_unlocks = false
	check.call(MegaProjects.region_unique(w).has("sun_pyramid") and MegaProjects.region_unique(w).has("sky_tether"), "Wonders: they are one of a kind in a region")
	var jobs: float = w.services.sum_bonus("landmark_jobs")
	check.call(_place_by_road(w, "sun_pyramid"), "Wonders: the Sun Pyramid can be built")
	check.call(MegaProjects.wonders(w).size() == 1 and w.services.sum_bonus("landmark_jobs") == jobs + 300.0, "Wonders: they bring jobs")
	w.specialisations.amounts["tourism"] = 2000.0
	w.neighbours.roads_out = 1
	w.neighbours.connected.append("west")
	var trips: Array[Dictionary] = Travellers.trips(w).filter(func(t: Dictionary) -> bool: return (t["dst"] as Vector2i) == w.traffic.road_beside(w, MegaProjects.wonders(w)[0]["origin"] as Vector2i, MegaProjects.wonders(w)[0]["size"] as Vector2i))
	var gates: Array[Vector2i] = Freight.ways_out(w)
	check.call(not gates.is_empty() and (trips.size() == 1 and float(trips[0]["trucks"]) == 500.0), "Wonders: visitors drive to them (%d ways out, %d trips)" % [gates.size(), trips.size()])
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	w.wide.plot_id = 0
	region.record_world(w, "user://none.city")
	var other: SimWorld = TestMapGrowth._town()
	other.funds = 10000000
	other.milestones.enforce_unlocks = false
	other.wide.plot_id = 1
	region.apply_to_world(other)
	check.call(MegaProjects.site_problem(other, "sun_pyramid").contains("already") and not TestMegaProjects._place(other, "sun_pyramid"), "Wonders: a second city can't build the same one")
	check.call(MegaProjects.shared_attraction(other) == 0.0, "Wonders: and its visitors stay where it stands")
	check.call(SightsPage.effect_lines(w.services.get_def("sun_pyramid")).has("A wonder: only one in the whole region"), "Wonders: the Sights page says so")
