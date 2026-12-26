extends SceneTree
## Does a ferry carry real riders? Builds a town split by a lake whose only road link is a far bridge, then compares the commute with and
## without a ferry. Run: godot --headless --path . --script res://tools/ferry_check.gd

func _init() -> void:
	call_deferred("_run")


func _town() -> SimWorld:
	var w: SimWorld = SimWorld.new(9, 96, 64)
	w.milestones.unlock_all()
	w.terrain.heights.fill(2.0)
	w.funds = 50000000
	for x: int in range(0, 97):
		for y: int in range(28, 35):
			w.terrain.set_corner_height(x, y, -10.0)
	w.command_bus.place_road(Vector2i(4, 20), Vector2i(88, 20), "road")
	w.command_bus.place_road(Vector2i(4, 42), Vector2i(88, 42), "road")
	print("[FERRY] bridge built: ", w.command_bus.place_shaped_road(Vector2i(88, 20), Vector2i(88, 42), "road", "straight", false, "bridge"), " ", w.last_action_error)
	w.command_bus.zone_area(Rect2i(4, 40, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	w.command_bus.zone_area(Rect2i(4, 18, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var home: int = w.spawn_building(int(w.lot_subdivider.get_lot_at(4, 40)["id"]), w.building_registry.get_def("res_l_t1_2x2"), false)
	var work: int = w.spawn_building(int(w.lot_subdivider.get_lot_at(4, 18)["id"]), w.building_registry.get_def("ind_l_t1_2x2"), false)
	w.aging.set_mix(w.buildings[home], w.aging.split_residents(800))
	(w.buildings[work] as Dictionary)["jobs"] = 900
	return w


func _run() -> void:
	var plain: SimWorld = _town()
	for i: int in range(3):
		plain.traffic.step(plain)
	var car_peak: float = 0.0
	for v: Variant in plain.traffic.edge_volumes.values():
		car_peak = maxf(car_peak, float(v))
	print("[FERRY] without a ferry: busiest road carries ", roundi(car_peak), " cars, trips with a path=", plain.traffic.trip_paths.size())
	var w: SimWorld = _town()
	var ok: bool = w.command_bus.build_transit_line("ferry", [Vector2i(6, 35), Vector2i(6, 26)], 3)
	print("[FERRY] ferry built: ", ok, " ", w.last_action_error)
	for i: int in range(3):
		w.traffic.step(w)
	var riders: float = 0.0
	for l_v: Variant in w.transit.lines.values():
		var l: Dictionary = l_v as Dictionary
		riders += float(l["daily_riders"])
		print("[FERRY] line ", l["name"], " mode=", l["mode"], " riders/day=", roundi(float(l["daily_riders"])), " path tiles=", (l["path"] as Array).size())
	var peak2: float = 0.0
	for v: Variant in w.traffic.edge_volumes.values():
		peak2 = maxf(peak2, float(v))
	print("[FERRY] with the ferry: busiest road carries ", roundi(peak2), " cars; ferry riders/day=", roundi(riders))
	quit()
