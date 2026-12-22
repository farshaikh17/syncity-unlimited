class_name TestRoadGraphIncremental
extends RefCounted
## The quick road graph update must give the same road network as rebuilding it from scratch.


static func run(assert_fn: Callable) -> void:
	_test_random_edits(assert_fn)
	_test_timing(assert_fn)
	test_furniture(assert_fn)


static func _canonical(rg: RoadGraph) -> Dictionary:
	var edge_keys: Array[String] = []
	var tile_key: Dictionary = {}
	var node_edges: Dictionary = {}
	for e_v: Variant in rg.edges:
		var e: Dictionary = e_v as Dictionary
		var tiles: Array[Vector2i] = e["tiles"] as Array[Vector2i]
		var fwd: String = _path_text(tiles)
		var rev_tiles: Array[Vector2i] = tiles.duplicate()
		rev_tiles.reverse()
		var back: String = _path_text(rev_tiles)
		var flow: int = int(e["flow"])
		var path_text: String = fwd
		var ends: Array[float] = [float(e["jf_base"]), float(e["jf_cap"]), float(e["jt_base"]), float(e["jt_cap"])]
		if back < fwd:
			path_text = back
			flow = -flow
			ends = [ends[2], ends[3], ends[0], ends[1]]
		var key: String = "%s|%s|f%d|l%d|r%s|j%.2f|a%.2f,%.1f|b%.2f,%.1f|s%.1f|c%.1f|m%.1f" % [path_text, e["road_type"], flow, int(e["level"]), str(e["roundabout"]), float(e["junction"]), ends[0], ends[1], ends[2], ends[3], float(e["speed_kph"]), float(e["capacity"]), float(e["length_m"])]
		edge_keys.append(key)
		for k: int in range(1, tiles.size() - 1):
			tile_key[tiles[k]] = key
		for p: Vector2i in [e["from"] as Vector2i, e["to"] as Vector2i]:
			var list: Array = node_edges.get(p, []) as Array
			list.append(key)
			node_edges[p] = list
	var ordered: Array[String] = []
	var order_adj: Array[String] = []
	for e_v2: Variant in rg.edges:
		var e4: Dictionary = e_v2 as Dictionary
		ordered.append("%d|%s|%s|%d" % [int(e4["id"]), _path_text(e4["tiles"] as Array[Vector2i]), str(e4["from"]) + str(e4["to"]), int(e4["flow"])])
	for n_v2: Variant in rg.adjacency.keys():
		order_adj.append("%s=%s" % [str(n_v2), str(rg.adjacency[n_v2])])
	order_adj.sort()
	edge_keys.sort()
	var node_text: Array[String] = []
	for p_v: Variant in rg.nodes.keys():
		var p2: Vector2i = p_v as Vector2i
		var l2: Array = (rg.adjacency[p2] as Array).map(func(eid: Variant) -> String:
			var ed: Dictionary = rg.edges[int(eid)]
			return str(ed["tiles"][0]) + str(ed["tiles"][ed["tiles"].size() - 1]))
		l2.sort()
		node_text.append("%s:%d" % [str(p2), l2.size()])
	node_text.sort()
	var tile_text: Array[String] = []
	for t_v: Variant in tile_key.keys():
		tile_text.append("%s=%s" % [str(t_v), tile_key[t_v]])
	tile_text.sort()
	return {"edges": edge_keys, "nodes": node_text, "tiles": tile_text, "ordered": ordered, "adj": order_adj}


static func _path_text(tiles: Array[Vector2i]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for t: Vector2i in tiles:
		parts.append("%d,%d" % [t.x, t.y])
	return " ".join(parts)


static func _same(a: Dictionary, b: Dictionary) -> bool:
	return a["edges"] == b["edges"] and a["nodes"] == b["nodes"] and a["tiles"] == b["tiles"] and a["ordered"] == b["ordered"] and a["adj"] == b["adj"]


static func _test_random_edits(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(3, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1.0e9
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	var rg: RoadGraph = world.road_graph
	var mismatches: int = 0
	var first_bad: String = ""
	var kinds: Array[String] = ["street", "street", "avenue", "highway"]
	for step: int in range(160):
		var action: int = rng.randi_range(0, 9)
		var a: Vector2i = Vector2i(rng.randi_range(3, 44), rng.randi_range(3, 44))
		var label: String = ""
		if action <= 5:
			var horizontal: bool = rng.randi_range(0, 1) == 0
			var len: int = rng.randi_range(1, 14)
			var b: Vector2i = Vector2i(mini(46, a.x + len), a.y) if horizontal else Vector2i(a.x, mini(46, a.y + len))
			label = "road %s to %s" % [str(a), str(b)]
			world.command_bus.place_road(a, b, kinds[rng.randi_range(0, kinds.size() - 1)])
		elif action <= 7:
			label = "bulldoze at %s" % str(a)
			rg.remove_rect(Rect2i(a.x, a.y, rng.randi_range(1, 3), rng.randi_range(1, 3)))
		elif action == 8:
			var b2: Vector2i = Vector2i(mini(46, a.x + rng.randi_range(3, 10)), a.y)
			label = "one-way %s to %s" % [str(a), str(b2)]
			world.command_bus.place_shaped_road(a, b2, "street", "straight", true, "ground")
		else:
			label = "curve from %s" % str(a)
			world.command_bus.place_shaped_road(a, Vector2i(mini(46, a.x + 7), mini(46, a.y + 5)), "street", "curve", false, "ground")
		var quick: Dictionary = _canonical(rg)
		rg.rebuild_graph()
		var full: Dictionary = _canonical(rg)
		if not _same(quick, full):
			mismatches += 1
			if first_bad.is_empty():
				first_bad = "step %d (%s)" % [step, label]
	assert_fn.call(mismatches == 0, "After 160 random road edits the quick update matches a full rebuild (%d mismatches%s)" % [mismatches, (", first at " + first_bad) if mismatches > 0 else ""])
	assert_fn.call(rg.road_tiles.size() > 30, "The random edits built a real road network (%d tiles)" % rg.road_tiles.size())


static func _test_timing(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 256, 256)
	world.terrain.heights.fill(2.0)
	world.funds = 1.0e9
	world.command_bus.place_road(Vector2i(4, 128), Vector2i(250, 128), "street")
	for gx: int in range(10, 250, 12):
		world.command_bus.place_road(Vector2i(gx, 4), Vector2i(gx, 250), "street")
	var t0: int = Time.get_ticks_usec()
	var xs: Array[int] = [60, 70, 80, 90, 100, 110, 120, 130, 140, 150]
	for i: int in range(xs.size()):
		world.command_bus.place_road(Vector2i(xs[i], 100), Vector2i(xs[i] + 4, 100), "street")
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0 / float(xs.size())
	var tiles: int = world.road_graph.road_tiles.size()
	print("  [PERF] placing a short road with %d road tiles: %.2f ms" % [tiles, ms])
	assert_fn.call(ms < 25.0, "Placing a short road in a city with 5,000 road tiles takes under 25 ms (%.2f ms)" % ms)
	var quick: Dictionary = _canonical(world.road_graph)
	world.road_graph.rebuild_graph()
	assert_fn.call(_same(quick, _canonical(world.road_graph)), "The big network also matches a full rebuild")
	# The comparison itself notices a difference.
	world.road_graph.edges[0]["flow"] = 1 - int(world.road_graph.edges[0]["flow"])
	assert_fn.call(not _same(quick, _canonical(world.road_graph)), "The comparison notices a changed edge")


static func _furniture_total(f: RoadFurniture) -> Array[int]:
	return [f._mmi_lamps.get_instance_total(), f._mmi_trees.get_instance_total(), f._mmi_signs.get_instance_total() + f._mmi_signals.get_instance_total(),
		f._mmi_props.get_instance_total(), f._mmi_parked.get_instance_total(), f._mmi_shelters.get_instance_total()]


static func test_furniture(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 1.0e9
	for gx: int in range(6, 90, 8):
		world.command_bus.place_road(Vector2i(gx, 4), Vector2i(gx, 90), "street")
		world.command_bus.place_road(Vector2i(4, gx), Vector2i(90, gx), "avenue" if gx % 16 == 6 else "street")
	var f: RoadFurniture = RoadFurniture.new()
	f.setup(world)
	f.rebuild()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var ok: bool = true
	for i: int in range(12):
		var a: Vector2i = Vector2i(rng.randi_range(8, 80), rng.randi_range(8, 80))
		var changed: Array[Vector2i] = []
		if i % 3 == 0:
			changed = world.road_graph.remove_rect(Rect2i(a.x, a.y, 3, 3))
		else:
			world.command_bus.place_road(a, a + Vector2i(rng.randi_range(2, 9), 0), "street")
			changed = [a, a + Vector2i(9, 0)]
		f.rebuild_near(changed)
		var quick: Array[int] = _furniture_total(f)
		f.rebuild()
		if quick != _furniture_total(f):
			ok = false
	assert_fn.call(ok, "Redrawing street furniture near an edit gives the same furniture as redrawing all of it")
	f.free()
