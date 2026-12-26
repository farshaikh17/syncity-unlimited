extends SceneTree
## Busy traffic through an interchange: commuters from two feeder streets west and east of a highway to jobs on the road north and
## south of it, with an avenue crossing at lights, a diamond and a cloverleaf. Run: godot --headless --path . --script res://tools/interchange_flow.gd

func _init() -> void:
	call_deferred("_run")


func _world(kind: String) -> SimWorld:
	var w: SimWorld = SimWorld.new(9, 64, 64)
	w.milestones.unlock_all()
	w.terrain.heights.fill(2.0)
	w.funds = 50000000
	var c: Vector2i = Vector2i(32, 32)
	w.command_bus.place_road(Vector2i(32, 6), Vector2i(32, 58), "road")
	var west_end: int
	var east_end: int
	if kind == "avenue":
		w.command_bus.place_road(Vector2i(8, 32), Vector2i(56, 32), "avenue")
		west_end = 8
		east_end = 56
	else:
		if kind == "cloverleaf":
			w.command_bus.place_interchange(c, 0, "cloverleaf")
			west_end = 24
			east_end = 40
		else:
			w.command_bus.place_interchange(c, 0)
			west_end = 28
			east_end = 36
		w.road_graph.place_ramp(Vector2i(west_end, 32))
		w.road_graph.place_ramp(Vector2i(east_end, 32))
		w.command_bus.place_road(Vector2i(8, 32), Vector2i(west_end - 1, 32), "road")
		w.command_bus.place_road(Vector2i(east_end + 1, 32), Vector2i(56, 32), "road")
	w.command_bus.zone_area(Rect2i(9, 30, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	w.command_bus.zone_area(Rect2i(53, 30, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	w.command_bus.zone_area(Rect2i(30, 7, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	w.command_bus.zone_area(Rect2i(30, 55, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	for p: Vector2i in [Vector2i(9, 30), Vector2i(53, 30)]:
		var h: int = w.spawn_building(int(w.lot_subdivider.get_lot_at(p.x, p.y)["id"]), w.building_registry.get_def("res_l_t1_2x2"), false)
		w.aging.set_mix(w.buildings[h], w.aging.split_residents(3000))
	for p: Vector2i in [Vector2i(30, 7), Vector2i(30, 55)]:
		var j: int = w.spawn_building(int(w.lot_subdivider.get_lot_at(p.x, p.y)["id"]), w.building_registry.get_def("ind_l_t1_2x2"), false)
		(w.buildings[j] as Dictionary)["jobs"] = 3000
	return w


func _run() -> void:
	for kind: String in ["avenue", "diamond", "cloverleaf"]:
		var w: SimWorld = _world(kind)
		for i: int in range(4):
			w.traffic.step(w)
		var mins: float = 0.0
		var n: int = 0
		for b_v: Variant in w.buildings.values():
			var b: Dictionary = b_v as Dictionary
			if int(b.get("residents", 0)) > 0:
				mins += float(b.get("last_commute_minutes", 0.0))
				n += 1
		var worst: float = 0.0
		var worst_what: String = ""
		for e: Dictionary in w.road_graph.edges:
			var vol: float = float(w.traffic.edge_volumes.get(int(e["id"]), 0.0))
			var ratio: float = vol / maxf(1.0, float(e["capacity"]))
			if ratio > worst:
				worst = ratio
				worst_what = "%s %s" % [e["road_type"], (e["tiles"] as Array)[0]]
		var box_worst: float = 0.0
		var box_what: String = ""
		for e: Dictionary in w.road_graph.edges:
			var inside: bool = false
			for t_v: Variant in (e["tiles"] as Array):
				var t: Vector2i = t_v as Vector2i
				if absi(t.x - 32) <= 8 and absi(t.y - 32) <= 8:
					inside = true
			if not inside:
				continue
			var ratio2: float = float(w.traffic.edge_volumes.get(int(e["id"]), 0.0)) / maxf(1.0, float(e["capacity"]))
			if ratio2 > box_worst:
				box_worst = ratio2
				box_what = "%s %s" % [e["road_type"], (e["tiles"] as Array)[0]]
		print("[FLOW]   inside the interchange the busiest piece is at ", snappedf(box_worst * 100.0, 1.0), "% of capacity (", box_what, ")")
		var turns: String = ""
		var ends_w: Vector2i = Vector2i(10, 32)
		var ends_e: Vector2i = Vector2i(54, 32)
		for a: Vector2i in [ends_w, ends_e]:
			for b: Vector2i in [Vector2i(32, 10), Vector2i(32, 54)]:
				var r1: Dictionary = w.road_graph.find_shortest_path(a, b)
				var r2: Dictionary = w.road_graph.find_shortest_path(b, a)
				turns += " %s->%s %.2f/%.2f" % [a, b, float(r1["minutes"]), float(r2["minutes"])]
		print("[FLOW]   free-flow minutes there/back:", turns)
		var ones: int = w.road_graph.extras.one_way.size()
		print("[FLOW] ", kind, ": homes=", n, " average commute minutes=", snappedf(mins / maxf(1.0, float(n)), 0.1), " busiest road is at ", snappedf(worst * 100.0, 1.0), "% of capacity (", worst_what, ") one-way tiles=", ones)
	quit()
