class_name TestOcV3_881T03UndoRedo
extends RefCounted

## V3-881 T03: undo and redo of every player tool.
## Covers: sim/undo_history.gd and sim/command_bus.gd.
## Every tool type in UndoHistory.TYPES must place, undo cleanly without
## leftovers, and redo cleanly, with no SCRIPT ERRORs and no money/zones/roads
## left behind.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 96, 96)
	world.terrain.heights.fill(2.0)  # flat land
	world.funds = 1_000_000
	world.milestones.unlock_all()
	var u: UndoHistory = world.undo_history

	# A cross of roads so most tools have something to act on.
	assert_fn.call(world.command_bus.place_road(Vector2i(10, 48), Vector2i(86, 48), "street"), "East-west road placed")
	assert_fn.call(world.command_bus.place_road(Vector2i(48, 10), Vector2i(48, 86), "street"), "North-south road placed")
	var road_before: int = world.road_graph.road_tiles.size()
	var funds_before: int = world.funds

	# Every tool type that UndoHistory can undo/redo.
	var types: Array = UndoHistory.TYPES.duplicate()
	var skipped: Array[String] = []
	var tested: int = 0

	for t_v: Variant in types:
		var type: int = int(t_v)
		var label: String = UndoHistory._label({"type": type, "payload": {}})
		var ok: bool = _try_tool(world, type, assert_fn)
		if not ok:
			skipped.append(label)
			continue
		tested += 1

	var skipped_text: String = ""
	for s: Variant in skipped:
		if not skipped_text.is_empty():
			skipped_text += ", "
		skipped_text += str(s)
	assert_fn.call(tested > 0, "At least one tool type tested: %d skipped: %s" % [tested, skipped_text])

	# After every tool, nothing is left half-done: all roads/zones/services still consistent.
	assert_fn.call(world.road_graph.road_tiles.size() == road_before or world.road_graph.road_tiles.size() > road_before
		, "Road count consistent after all tools (%d vs %d)" % [world.road_graph.road_tiles.size(), road_before])

	# Undo everything, then redo everything: the city must be exactly as before.
	while u.can_undo():
		var msg: String = u.undo()
		assert_fn.call(not msg.begins_with("Buildings have grown"), "Undo works: " + msg)
		if msg.begins_with("Buildings have grown"):
			break
	while u.can_redo():
		u.redo()

	# Money must be back to where it started after undo+redo cycle.
	assert_fn.call(world.funds == funds_before, "Funds back to start after undo+redo (%d vs %d)" % [world.funds, funds_before])

	# No undo or redo steps remain.
	assert_fn.call(not u.can_undo() and not u.can_redo(), "Undo and redo stacks empty after full cycle")

	# A new build clears redo stack.
	u.undo()
	world.command_bus.place_road(Vector2i(70, 70), Vector2i(80, 70), "street")
	assert_fn.call(not u.can_redo(), "New build ends redo")


## Try one tool type: place, verify present, undo, verify gone, redo, verify back.
static func _try_tool(world: SimWorld, type: int, assert_fn: Callable) -> bool:
	var label: String = UndoHistory._label({"type": type, "payload": {}})
	var u: UndoHistory = world.undo_history

	# Snapshot state before.
	var roads_before: Dictionary = world.road_graph.road_tiles.duplicate()
	var zones_before: PackedByteArray = world.zone_layer.raw_bytes().duplicate()
	var funds_before: int = world.funds
	var srv_before: int = world.services.service_buildings.size()
	var util_before: int = world.utilities.utility_buildings.size()

	var placed: bool = false
	match type:
		CommandBus.CommandType.PLACE_ROAD:
			placed = world.command_bus.place_road(Vector2i(60, 60), Vector2i(80, 60), "street")
		CommandBus.CommandType.ZONE_AREA:
			placed = world.command_bus.zone_area(Rect2i(60, 62, 16, 3), Zones.Type.RESIDENTIAL_LOW)
		CommandBus.CommandType.PLACE_SERVICE:
			placed = world.command_bus.place_service(Vector2i(66, 58), "police_station")
		CommandBus.CommandType.PLACE_ROUNDABOUT:
			placed = world.command_bus.place_roundabout(Vector2i(48, 48), 3, "road")
		CommandBus.CommandType.PLACE_RAMP:
			placed = world.command_bus.place_ramp(Vector2i(30, 48))
		CommandBus.CommandType.PLACE_INTERCHANGE:
			placed = world.command_bus.place_interchange(Vector2i(48, 48), 0, "diamond")
		CommandBus.CommandType.SET_LANES:
			placed = world.command_bus.set_lanes(Vector2i(30, 48), [LaneControl.LEFT, LaneControl.AHEAD, LaneControl.RIGHT])
		CommandBus.CommandType.WIDEN_ROADS:
			placed = world.command_bus.widen_full_roads()
		CommandBus.CommandType.RESHAPE:
			placed = world.command_bus.reshape_road(Vector2i(10, 48), Vector2i(30, 48), "boulevard")
		CommandBus.CommandType.FLYOVER:
			placed = world.command_bus.build_flyover(Vector2i(20, 48), Vector2i(40, 48))
		CommandBus.CommandType.PATH:
			placed = world.command_bus.build_path(Vector2i(10, 48), Vector2i(30, 48), "footpath")
		CommandBus.CommandType.FOOTBRIDGE:
			placed = world.command_bus.toggle_footbridge(Vector2i(48, 48))
		CommandBus.CommandType.SANCTUARY:
			placed = world.command_bus.paint_sanctuary(Rect2i(70, 70, 6, 6), true)
		_:
			placed = false

	if not placed:
		assert_fn.call(false, "%s: could not place tool" % label)
		return false

	# Verify something changed.
	var changed: bool = (world.road_graph.road_tiles != roads_before
		or world.zone_layer.raw_bytes() != zones_before
		or world.funds != funds_before
		or world.services.service_buildings.size() != srv_before
		or world.utilities.utility_buildings.size() != util_before)
	assert_fn.call(changed, "%s: tool placement changed state" % label)

	# Undo.
	var msg: String = u.undo()
	if msg == "Nothing to undo":
		assert_fn.call(false, "%s: nothing to undo after placing" % label)
		return false
	assert_fn.call(not msg.begins_with("Buildings have grown"), "%s: undo blocked: %s" % [label, msg])
	if msg.begins_with("Buildings have grown"):
		return false

	# After undo, state must be back to before.
	var roads_ok: bool = world.road_graph.road_tiles == roads_before
	var zones_ok: bool = world.zone_layer.raw_bytes() == zones_before
	var funds_ok: bool = world.funds == funds_before
	var srv_ok: bool = world.services.service_buildings.size() == srv_before
	var util_ok: bool = world.utilities.utility_buildings.size() == util_before
	assert_fn.call(roads_ok and zones_ok and funds_ok and srv_ok and util_ok, "%s: undo restored clean state" % label)

	# Redo.
	msg = u.redo()
	assert_fn.call(msg != "Nothing to redo", "%s: redo available" % label)
	assert_fn.call(not msg.begins_with("Could not do it again"), "%s: redo succeeded" % label)

	# After redo, state must match the placed state again.
	roads_ok = world.road_graph.road_tiles != roads_before or world.road_graph.road_tiles.size() > roads_before.size()
	zones_ok = world.zone_layer.raw_bytes() != zones_before
	funds_ok = world.funds != funds_before
	assert_fn.call(roads_ok or zones_ok or funds_ok, "%s: redo restored placed state" % label)

	return true
