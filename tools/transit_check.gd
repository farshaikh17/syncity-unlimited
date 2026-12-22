extends SceneTree
## Why do so few trips use transit? Loads the city saved by tools/playtest.gd, builds lines along its longest roads and counts, for the
## trips cars make today, how many have a stop near both ends on the same line and what share of those would ride.
## Run: godot --headless --path . --script res://tools/transit_check.gd -- [mode] [lines]

func _init() -> void:
	call_deferred("_run")


func _stops_along(w: SimWorld, edge: Dictionary, every: int) -> Array:
	var tl: Array = edge["tiles"] as Array
	var out: Array = []
	var i: int = 0
	while i < tl.size():
		out.append(tl[i])
		i += every
	if out[out.size() - 1] != tl[tl.size() - 1]:
		out.append(tl[tl.size() - 1])
	return out


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var mode: String = args[0] if args.size() > 0 else "bus"
	var n_lines: int = int(args[1]) if args.size() > 1 else 1
	var w: SimWorld = SaveLoad.load_from_file("/tmp/played_city.json")
	w.milestones.enforce_unlocks = false
	w.funds = 100000000
	w.traffic.step(w)
	var edges: Array = w.road_graph.edges.duplicate()
	edges.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["tiles"] as Array).size() > (b["tiles"] as Array).size())
	var built: int = 0
	if mode == "train" or mode == "ferry":
		# These need empty land or a shore, so the stops go on the nearest valid tile to spread-out trip ends.
		var ends: Array = []
		for p_v: Variant in w.traffic.trip_paths:
			var tl0: Array = (p_v as Dictionary)["tiles"] as Array
			if tl0.size() >= 2 and not (p_v as Dictionary).has("truck"):
				ends.append(tl0[0])
				ends.append(tl0[tl0.size() - 1])
		ends.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x + a.y < b.x + b.y)
		var picks: Array = []
		for k: int in range(6):
			var target: Vector2i = ends[int(float(ends.size() - 1) * float(k) / 5.0)] as Vector2i
			var found: Vector2i = Vector2i(-1, -1)
			for r: int in range(0, 40):
				for dy: int in range(-r, r + 1):
					for dx: int in range(-r, r + 1):
						if maxi(absi(dx), absi(dy)) != r or found.x >= 0:
							continue
						var t: Vector2i = target + Vector2i(dx, dy)
						if w.transit._stop_problem(w, mode, t) == "" and not picks.has(t):
							found = t
				if found.x >= 0:
					break
			if found.x >= 0:
				picks.append(found)
		print("[TRANSIT] picked stops ", picks)
		if picks.size() >= 2:
			var plan: Dictionary = w.transit.plan(w, mode, picks, 6)
			print("[TRANSIT] plan ok=", plan["ok"], " problem=", plan["problem"])
			if bool(plan["ok"]) and w.command_bus.build_transit_line(mode, picks, 6):
				built = 1
		n_lines = 0
	for e_v: Variant in edges:
		if built >= n_lines:
			break
		var e: Dictionary = e_v as Dictionary
		var stops: Array = _stops_along(w, e, 6)
		if stops.size() >= 2 and w.command_bus.build_transit_line(mode, stops, 6):
			built += 1
	print("[TRANSIT] mode=", mode, " lines built=", built, " of ", n_lines)
	var no_home: int = 0
	var no_job: int = 0
	var no_shared: int = 0
	var ok: int = 0
	var share_sum: float = 0.0
	var minutes_gap: float = 0.0
	var total: int = 0
	for p_v: Variant in w.traffic.trip_paths:
		var p: Dictionary = p_v as Dictionary
		if p.has("truck") or str(p.get("kind", "")) != "":
			continue
		var tl: Array = p["tiles"] as Array
		if tl.size() < 2:
			continue
		var home: Vector2i = tl[0]
		var job: Vector2i = tl[tl.size() - 1]
		var car_min: float = float(tl.size()) * 8.0 / 1000.0 / 30.0 * 60.0
		total += 1
		var here: Array = w.transit.nearby(w, home)
		var there: Array = w.transit.nearby(w, job)
		if here.is_empty():
			no_home += 1
			continue
		if there.is_empty():
			no_job += 1
			continue
		var r: Dictionary = w.transit.consider(w, home, job, car_min)
		if r.is_empty():
			no_shared += 1
			continue
		ok += 1
		share_sum += float(r["share"])
		minutes_gap += float(r["minutes"]) - (car_min + 4.0)
	print("[TRANSIT] sampled trips=", total, " no stop near home=", no_home, " no stop near job=", no_job, " no shared line=", no_shared, " could ride=", ok)
	if ok > 0:
		print("[TRANSIT] among those: average share who ride=", snappedf(share_sum / ok, 0.01), " transit minus car minutes=", snappedf(minutes_gap / ok, 0.1))
	print("[TRANSIT] share of all sampled trips that ride = ", snappedf(share_sum / maxf(1.0, float(total)), 0.01))
	for i: int in range(3):
		w.traffic.step(w)
	var riders: float = 0.0
	for l_v: Variant in w.transit.lines.values():
		var l: Dictionary = l_v as Dictionary
		riders += float(l["daily_riders"])
		print("[TRANSIT] line ", l["name"], " (", l["mode"], ") stops=", (l["stops"] as Array).size(), " riders/day=", roundi(float(l["daily_riders"])), " income/month=", l["income"])
	print("[TRANSIT] after real traffic steps: total riders/day=", roundi(riders))
	quit()
