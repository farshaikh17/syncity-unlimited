class_name TestRoadCrossings
extends RefCounted
## New roads never silently cut the roads, bridges, highways and roundabouts that are already there, and undo puts them back.

const BOUNDS: Rect2i = Rect2i(0, 0, 64, 64)


static func run(assert_fn: Callable) -> void:
	_test_under_a_bridge(assert_fn)
	_test_highway_and_road(assert_fn)
	_test_continue_from_an_end(assert_fn)
	_test_wide_crossings(assert_fn)
	_test_roundabout_on_crossroads(assert_fn)
	_test_public_buildings(assert_fn)
	_test_undo(assert_fn)
	_test_bridge_over_bridge(assert_fn)
	_test_twin_highway(assert_fn)
	_test_local_update_matches_rebuild(assert_fn)


static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 10000000
	return world


static func _road(world: SimWorld, a: Vector2i, b: Vector2i, type: String = "road", level: String = "ground", shape: String = "straight") -> bool:
	return world.command_bus.place_shaped_road(a, b, type, shape, false, level)


static func _joined(world: SimWorld, a: Vector2i, b: Vector2i) -> bool:
	return bool(world.road_graph.find_shortest_path(a, b)["reachable"]) and bool(world.road_graph.find_shortest_path(b, a)["reachable"])


static func _test_under_a_bridge(assert_fn: Callable) -> void:
	for level: String in ["bridge", "tunnel"]:
		var world: SimWorld = _world()
		_road(world, Vector2i(25, 10), Vector2i(25, 30), "highway", level)
		assert_fn.call(_road(world, Vector2i(5, 20), Vector2i(50, 20), "street"), "A street can cross a %s that is already there" % level)
		assert_fn.call(_joined(world, Vector2i(5, 20), Vector2i(50, 20)) and _joined(world, Vector2i(25, 10), Vector2i(25, 30)), "The street and the %s both stay whole" % level)
		assert_fn.call(not _joined(world, Vector2i(25, 10), Vector2i(50, 20)), "The street does not join the %s it crosses" % level)
		assert_fn.call(not _road(world, Vector2i(10, 15), Vector2i(25, 15), "street"), "A street cannot end in the middle of a %s" % level)
		assert_fn.call(_joined(world, Vector2i(25, 10), Vector2i(25, 30)), "A refused street leaves the %s whole" % level)
		world.command_bus.bulldoze(Rect2i(25, 20, 1, 1))
		assert_fn.call(_joined(world, Vector2i(25, 10), Vector2i(25, 30)) and not _joined(world, Vector2i(5, 20), Vector2i(50, 20)), "Bulldozing the crossing takes the street first and keeps the %s" % level)
		assert_fn.call(_road(world, Vector2i(5, 20), Vector2i(50, 20), "street") and _joined(world, Vector2i(5, 20), Vector2i(50, 20)), "The street can be laid again")
		world.command_bus.bulldoze(Rect2i(25, 11, 1, 19))
		assert_fn.call(world.road_graph.extras.span.is_empty(), "Clearing the %s leaves no broken pieces" % level)
		assert_fn.call(world.road_graph.span_flanks(Vector2i(25, 20)).is_empty(), "Nothing passes the street once the %s is gone" % level)


static func _test_highway_and_road(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	_road(world, Vector2i(5, 20), Vector2i(50, 20), "avenue")
	var line: Array[Vector2i] = TilePicking.axis_line_to_tiles(Vector2i(25, 10), Vector2i(25, 30), BOUNDS)
	assert_fn.call(int(world.road_graph.line_effects(line, "highway", RoadGraph.LEVEL_GROUND)["joins"]) == 1, "The hint knows that the highway will join the avenue")
	var before: int = world.funds
	_road(world, Vector2i(25, 10), Vector2i(25, 30), "highway")
	assert_fn.call(before - world.funds == 21 * 120 + RoadGraph.RAMP_COST, "The ramp is paid for (%d)" % (before - world.funds))
	assert_fn.call(_joined(world, Vector2i(5, 20), Vector2i(50, 20)) and _joined(world, Vector2i(25, 10), Vector2i(50, 20)), "A ground highway across an avenue joins it with a ramp and cuts nothing")
	world = _world()
	_road(world, Vector2i(5, 20), Vector2i(50, 20), "highway")
	_road(world, Vector2i(25, 10), Vector2i(25, 30), "street")
	assert_fn.call(world.road_graph.get_road_type(Vector2i(25, 20)) == "highway" and _joined(world, Vector2i(5, 20), Vector2i(50, 20)) and _joined(world, Vector2i(25, 10), Vector2i(50, 20)), "A street across a highway joins it and the highway stays a highway")
	world = _world()
	_road(world, Vector2i(5, 20), Vector2i(50, 20), "road")
	_road(world, Vector2i(25, 20), Vector2i(25, 40), "street")
	_road(world, Vector2i(5, 20), Vector2i(50, 20), "highway")
	assert_fn.call(_joined(world, Vector2i(25, 40), Vector2i(5, 20)), "Upgrading a road to a highway keeps its side street joined")
	_road(world, Vector2i(5, 20), Vector2i(50, 20), "road")
	assert_fn.call(_joined(world, Vector2i(25, 40), Vector2i(50, 20)) and world.road_graph.get_road_type(Vector2i(10, 20)) == "road", "A highway can be turned back into a road")


static func _test_continue_from_an_end(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	_road(world, Vector2i(5, 30), Vector2i(55, 30), "avenue")
	assert_fn.call(world.command_bus.place_interchange(Vector2i(30, 30), 1), "An interchange can be built")
	_road(world, Vector2i(30, 26), Vector2i(30, 5), "highway")
	_road(world, Vector2i(30, 34), Vector2i(30, 58), "highway")
	assert_fn.call(_joined(world, Vector2i(30, 5), Vector2i(30, 58)) and _joined(world, Vector2i(30, 5), Vector2i(55, 30)), "A highway drawn on from the interchange's own end stays joined to it")
	world = _world()
	_road(world, Vector2i(10, 30), Vector2i(30, 30), "road", "bridge")
	_road(world, Vector2i(30, 30), Vector2i(50, 30), "road")
	assert_fn.call(_joined(world, Vector2i(10, 30), Vector2i(50, 30)), "A road drawn on from a bridge's own end stays joined to it")
	_road(world, Vector2i(10, 30), Vector2i(50, 30), "avenue")
	assert_fn.call(world.road_graph.get_level(Vector2i(20, 30)) == RoadGraph.LEVEL_BRIDGE and world.road_graph.get_road_type(Vector2i(20, 30)) == "avenue", "Drawing along a bridge upgrades it and keeps it a bridge")
	# Two highways can meet at an interchange as well.
	for kind: String in ["diamond", "cloverleaf"]:
		world = _world()
		_road(world, Vector2i(5, 30), Vector2i(55, 30), "highway")
		assert_fn.call(world.command_bus.place_interchange(Vector2i(30, 30), 1, kind), "A %s can join two highways" % kind)
		var far: int = 26 if kind == "diamond" else 22
		_road(world, Vector2i(30, far), Vector2i(30, 5), "highway")
		assert_fn.call(_joined(world, Vector2i(30, 5), Vector2i(5, 30)) and _joined(world, Vector2i(30, 5), Vector2i(55, 30)), "Traffic can turn between two highways at a %s" % kind)


static func _test_wide_crossings(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	for y: int in [20, 21, 22]:
		_road(world, Vector2i(5, y), Vector2i(50, y))
	assert_fn.call(_road(world, Vector2i(25, 10), Vector2i(25, 32), "highway", "bridge"), "A bridge crosses three roads side by side")
	assert_fn.call(_joined(world, Vector2i(25, 10), Vector2i(25, 32)) and _joined(world, Vector2i(5, 21), Vector2i(50, 21)), "The bridge and the roads under it stay whole")
	assert_fn.call(is_equal_approx(float(world.road_graph.edges[world.road_graph.get_edge_for_tile(Vector2i(25, 14))]["length_m"]), 20.0 * 8.0), "The long deck counts its whole length")
	world.command_bus.bulldoze(Rect2i(25, 21, 1, 1))
	assert_fn.call(_joined(world, Vector2i(25, 10), Vector2i(25, 32)), "The bridge stands when a road under its middle goes")
	var path: String = "user://test_crossings.save"
	SaveLoad.save_to_file(world, path)
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null and _joined(loaded, Vector2i(25, 10), Vector2i(25, 32)) and _joined(loaded, Vector2i(5, 20), Vector2i(50, 20)), "Long crossings survive a save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _test_roundabout_on_crossroads(assert_fn: Callable) -> void:
	for radius: int in RoadBuilder.ROUNDABOUT_RADII:
		var world: SimWorld = _world()
		_road(world, Vector2i(5, 30), Vector2i(55, 30))
		_road(world, Vector2i(30, 5), Vector2i(30, 55))
		assert_fn.call(world.command_bus.place_roundabout(Vector2i(30, 30), radius, "road"), "A roundabout of size %d fits on a crossroads" % radius)
		var inside: int = 0
		for t_v: Variant in world.road_graph.road_tiles.keys():
			if Vector2((t_v as Vector2i) - Vector2i(30, 30)).length() < float(radius) and not world.road_graph.is_roundabout(t_v as Vector2i):
				inside += 1
		assert_fn.call(inside == 0, "No road is left on the island (%d tiles)" % inside)
		assert_fn.call(_joined(world, Vector2i(5, 30), Vector2i(55, 30)) and _joined(world, Vector2i(30, 5), Vector2i(5, 30)), "All four roads still meet at the roundabout")
		var row: int = 31 if radius > 1 else 30 # the small one has only its middle tile for an island
		assert_fn.call(not _road(world, Vector2i(5, row), Vector2i(55, row)), "A road cannot be drawn through the island")
		world.command_bus.bulldoze(Rect2i(24, 24, 13, 13))
		assert_fn.call(world.road_graph.extras.centers.is_empty(), "Bulldozing the ring removes its island")


static func _test_public_buildings(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	_road(world, Vector2i(5, 20), Vector2i(50, 20))
	world.command_bus.place_service(Vector2i(20, 21), "police_station")
	assert_fn.call(not _road(world, Vector2i(20, 15), Vector2i(20, 30)), "A road cannot run through a police station")
	world.command_bus.place_service(Vector2i(40, 30), "power_line")
	assert_fn.call(_road(world, Vector2i(35, 30), Vector2i(45, 30)), "A road may cross a power line")


static func _same(a: RoadGraph, types: Dictionary, extras: RoadExtras) -> bool:
	return a.road_tiles == types and a.extras.levels == extras.levels and a.extras.span == extras.span and a.extras.one_way == extras.one_way \
		and a.extras.roundabout == extras.roundabout and a.extras.centers == extras.centers


static func _test_undo(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var history: UndoHistory = UndoHistory.new(world)
	_road(world, Vector2i(5, 30), Vector2i(55, 30), "avenue")
	_road(world, Vector2i(30, 5), Vector2i(30, 55), "street")
	_road(world, Vector2i(12, 20), Vector2i(12, 40), "road", "bridge")
	world.command_bus.place_shaped_road(Vector2i(40, 5), Vector2i(40, 15), "street", "straight", true)
	var steps: Array[Array] = [
		["a street under a bridge", func() -> bool: return _road(world, Vector2i(5, 25), Vector2i(20, 25), "street")],
		["a highway across a road", func() -> bool: return _road(world, Vector2i(20, 20), Vector2i(20, 40), "highway")],
		["a roundabout on a crossroads", func() -> bool: return world.command_bus.place_roundabout(Vector2i(30, 30), 3, "road")],
		["an interchange", func() -> bool: return world.command_bus.place_interchange(Vector2i(46, 30), 1)],
		["a one-way street made two-way", func() -> bool: return _road(world, Vector2i(40, 5), Vector2i(40, 15), "street")],
	]
	for step: Array in steps:
		var types: Dictionary = world.road_graph.road_tiles.duplicate()
		var extras: RoadExtras = world.road_graph.extras.copy()
		var funds: int = world.funds
		assert_fn.call(bool((step[1] as Callable).call()), "Built: %s" % step[0])
		history.undo()
		assert_fn.call(_same(world.road_graph, types, extras) and world.funds == funds, "Undo puts everything back after %s" % step[0])


## The quick update after a change must give the very same network as working it all out again.
static func _test_local_update_matches_rebuild(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12
	for x: int in range(4, 60, 8):
		_road(world, Vector2i(x, 2), Vector2i(x, 61), "street")
	var wrong: int = 0
	for n: int in range(120):
		var a: Vector2i = Vector2i(rng.randi_range(1, 62), rng.randi_range(1, 62))
		var b: Vector2i = Vector2i(rng.randi_range(1, 62), rng.randi_range(1, 62))
		if n % 5 == 4:
			world.command_bus.bulldoze(Rect2i(a, Vector2i(rng.randi_range(1, 3), rng.randi_range(1, 3))))
		else:
			_road(world, a, b, ["street", "road", "highway"][rng.randi_range(0, 2)], ["ground", "bridge", "tunnel"][rng.randi_range(0, 2)], ["straight", "straight", "curve"][rng.randi_range(0, 2)])
		var rg: RoadGraph = world.road_graph
		var quick: String = _describe(rg)
		rg.rebuild_graph()
		if quick != _describe(rg):
			wrong += 1
	assert_fn.call(wrong == 0, "120 random road changes: the quick update matches a full rebuild (%d wrong)" % wrong)


static func _describe(rg: RoadGraph) -> String:
	var out: PackedStringArray = PackedStringArray()
	for e: Dictionary in rg.edges:
		out.append("%s %s %s %s %s %s" % [e["tiles"], e["road_type"], e["level"], e["flow"], e["length_m"], e["junction"]])
	return "\n".join(out)


static func _test_bridge_over_bridge(assert_fn: Callable) -> void:
	var west: Vector2i = Vector2i(5, 20)
	var east: Vector2i = Vector2i(50, 20)
	var north: Vector2i = Vector2i(25, 8)
	var south: Vector2i = Vector2i(25, 32)
	for lower: String in ["bridge", "tunnel"]:
		for upper: String in ["bridge", "tunnel"]:
			var world: SimWorld = _world()
			var rg: RoadGraph = world.road_graph
			var what: String = "A %s across a %s" % [upper, lower]
			_road(world, west, east, "road", lower)
			assert_fn.call(_road(world, north, south, "highway", upper), "%s can be built" % what)
			assert_fn.call(_joined(world, west, east) and _joined(world, north, south) and not _joined(world, west, north), "%s: both stay whole and do not join" % what)
			assert_fn.call(not _road(world, Vector2i(25, 5), Vector2i(25, 40), "road", "bridge"), "%s: nothing else can use the crossing" % what)
			assert_fn.call(_joined(world, west, east) and _joined(world, north, south), "%s: refused roads change nothing" % what)
			if upper == "bridge" and lower == "bridge":
				var y: float = rg.raised_y(Vector2i(25, 19), world.terrain)
				assert_fn.call(y - rg.raised_y(Vector2i(25, 20), world.terrain) > 3.0, "The upper bridge stands clear of the lower one")
				assert_fn.call(rg.raised_y(Vector2i(25, 12), world.terrain) < y, "And comes down again further on")
				for k: int in range(9, 19):
					assert_fn.call(absf(rg.raised_at(Vector2i(25, k), 0.5, 1.0, world.terrain) - rg.raised_at(Vector2i(25, k + 1), 0.5, 0.0, world.terrain)) < 0.01, "Without a step (tile %d)" % k)
			var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
			assert_fn.call(_joined(loaded, west, east) and _joined(loaded, north, south) and not _joined(loaded, west, north), "%s survives a save" % what)
			world.command_bus.bulldoze(Rect2i(25, 20, 1, 1))
			assert_fn.call(not _joined(world, west, east) and _joined(world, north, south), "%s: the bulldozer takes the one that was there first" % what)
			world.undo_history.clear()
	var short: SimWorld = _world()
	_road(short, west, east, "road", "bridge")
	assert_fn.call(not _road(short, Vector2i(25, 17), Vector2i(25, 23), "road", "bridge"), "A bridge too short to climb over another one is refused")


static func _test_twin_highway(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_shaped_road(Vector2i(5, 20), Vector2i(50, 20), "highway", "straight", true)
	world.command_bus.place_shaped_road(Vector2i(50, 21), Vector2i(5, 21), "highway", "straight", true)
	assert_fn.call(world.road_graph.edges.size() == 2, "Two one-way highways side by side stay two roads (%d pieces)" % world.road_graph.edges.size())
	assert_fn.call(bool(world.road_graph.find_shortest_path(Vector2i(5, 20), Vector2i(50, 20))["reachable"]), "Each can be driven")
	assert_fn.call(not bool(world.road_graph.find_shortest_path(Vector2i(5, 20), Vector2i(5, 21))["reachable"]), "Nobody turns through the middle")
	assert_fn.call(_road(world, Vector2i(25, 8), Vector2i(25, 32), "road", "bridge") and _joined(world, Vector2i(25, 8), Vector2i(25, 32)), "A bridge crosses both")
	_road(world, Vector2i(40, 10), Vector2i(40, 30), "road")
	assert_fn.call(_joined(world, Vector2i(40, 10), Vector2i(40, 30)) and bool(world.road_graph.find_shortest_path(Vector2i(5, 20), Vector2i(5, 21))["reachable"]), "A road across both joins them")
	var joining: SimWorld = _world()
	joining.command_bus.place_shaped_road(Vector2i(5, 20), Vector2i(50, 20), "highway", "straight", true)
	joining.command_bus.place_shaped_road(Vector2i(20, 30), Vector2i(20, 20), "highway", "straight", true)
	assert_fn.call(bool(joining.road_graph.find_shortest_path(Vector2i(20, 30), Vector2i(50, 20))["reachable"]), "A one-way highway that runs into another one still joins it")
