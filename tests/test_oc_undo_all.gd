class_name TestOcUndoAll
extends RefCounted
## Undo gives back money and map for every undoable command in sim/command_bus.gd.

static func run(assert_fn: Callable) -> void:
	print("--- TestOcUndoAll ---")
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.milestones.unlock_all()

	var undo: UndoHistory = UndoHistory.new(world)

	# Helper: funds before/after a command, then undo and check restoration.
	var funds_before: int = world.funds

	# 1. PLACE_ROAD
	assert_fn.call(world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "road"), "place road")
	var cost1: int = funds_before - world.funds
	assert_fn.call(cost1 > 0, "road costs money (%d)" % cost1)
	assert_fn.call(undo.can_undo(), "can undo road")
	var msg: String = undo.undo()
	assert_fn.call(world.funds == funds_before, "road undo returns money (%d == %d)" % [world.funds, funds_before])
	assert_fn.call(not world.road_graph.has_road(Vector2i(10, 10)), "road removed from map")

	funds_before = world.funds

	# 2. ZONE_AREA
	assert_fn.call(world.command_bus.zone_area(Rect2i(5, 5, 10, 10), Zones.Type.RESIDENTIAL_LOW), "zone area")
	var cost2: int = funds_before - world.funds
	assert_fn.call(cost2 >= 0, "zone cost >= 0")
	assert_fn.call(undo.can_undo(), "can undo zone")
	undo.undo()
	assert_fn.call(world.funds == funds_before, "zone undo returns money")
	assert_fn.call(world.zone_layer.get_value(10, 10) == Zones.Type.NONE, "zone removed from map")

	funds_before = world.funds

	# 3. PLACE_SERVICE (police station)
	assert_fn.call(world.command_bus.place_service(Vector2i(2, 2), "police_station"), "place service")
	var cost3: int = funds_before - world.funds
	assert_fn.call(cost3 > 0, "service costs money (%d)" % cost3)
	assert_fn.call(undo.can_undo(), "can undo service")
	undo.undo()
	assert_fn.call(world.funds == funds_before, "service undo returns money")
	assert_fn.call(world.services.service_buildings.is_empty(), "service removed from map")

	funds_before = world.funds

	# 4. PLACE_ROUNDABOUT (needs a junction)
	world.command_bus.place_road(Vector2i(10, 10), Vector2i(20, 10), "road")
	world.command_bus.place_road(Vector2i(15, 5), Vector2i(15, 15), "road")
	assert_fn.call(world.command_bus.place_roundabout(Vector2i(15, 10), 3, "road"), "place roundabout")
	var cost4: int = funds_before - world.funds
	assert_fn.call(cost4 > 0, "roundabout costs money (%d)" % cost4)
	assert_fn.call(undo.can_undo(), "can undo roundabout")
	undo.undo()
	assert_fn.call(world.funds == funds_before, "roundabout undo returns money")

	funds_before = world.funds

	# 5. PLACE_RAMP
	world.command_bus.place_road(Vector2i(30, 10), Vector2i(30, 20), "road")
	world.command_bus.place_road(Vector2i(25, 15), Vector2i(35, 15), "road")
	assert_fn.call(world.command_bus.place_ramp(Vector2i(30, 15)), "place ramp")
	var cost5: int = funds_before - world.funds
	assert_fn.call(cost5 > 0, "ramp costs money (%d)" % cost5)
	assert_fn.call(undo.can_undo(), "can undo ramp")
	undo.undo()
	assert_fn.call(world.funds == funds_before, "ramp undo returns money")

	funds_before = world.funds

	# 6. PLACE_INTERCHANGE
	world.command_bus.place_road(Vector2i(20, 25), Vector2i(30, 25), "road")
	world.command_bus.place_road(Vector2i(25, 20), Vector2i(25, 30), "road")
	assert_fn.call(world.command_bus.place_interchange(Vector2i(25, 25), 0, "diamond"), "place interchange")
	var cost6: int = funds_before - world.funds
	assert_fn.call(cost6 > 0, "interchange costs money (%d)" % cost6)
	assert_fn.call(undo.can_undo(), "can undo interchange")
	undo.undo()
	assert_fn.call(world.funds == funds_before, "interchange undo returns money")

	funds_before = world.funds

	# 7. SET_LANES
	world.command_bus.place_road(Vector2i(40, 10), Vector2i(40, 20), "road")
	world.command_bus.place_road(Vector2i(35, 15), Vector2i(45, 15), "road")
	world.command_bus.place_roundabout(Vector2i(40, 15), 3, "road")
	var lanes: Array = [[Vector2i(0, -1), Vector2i(0, 1)], [], [], []]
	assert_fn.call(world.command_bus.set_lanes(Vector2i(40, 15), lanes), "set lanes")
	var cost7: int = funds_before - world.funds
	assert_fn.call(cost7 > 0, "set lanes costs money (%d)" % cost7)
	assert_fn.call(undo.can_undo(), "can undo set lanes")
	undo.undo()
	assert_fn.call(world.funds == funds_before, "set lanes undo returns money")

	funds_before = world.funds

	# 8. WIDEN_ROADS
	world.command_bus.place_road(Vector2i(10, 10), Vector2i(20, 10), "road")
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(20, 20), "road")
	assert_fn.call(world.command_bus.widen_full_roads(), "widen roads")
	var cost8: int = funds_before - world.funds
	assert_fn.call(cost8 >= 0, "widen cost >= 0")
	assert_fn.call(undo.can_undo(), "can undo widen")
	undo.undo()
	assert_fn.call(world.funds == funds_before, "widen undo returns money")

	funds_before = world.funds

	# 9. RESHAPE
	world.command_bus.place_road(Vector2i(50, 10), Vector2i(60, 10), "road")
	assert_fn.call(world.command_bus.reshape_road(Vector2i(50, 10), Vector2i(60, 10), "open"), "reshape road")
	var cost9: int = funds_before - world.funds
	assert_fn.call(cost9 > 0, "reshape costs money (%d)" % cost9)
	assert_fn.call(undo.can_undo(), "can undo reshape")
	undo.undo()
	assert_fn.call(world.funds == funds_before, "reshape undo returns money")

	funds_before = world.funds

	# 10. FLYOVER
	world.command_bus.place_road(Vector2i(70, 10), Vector2i(90, 10), "road")
	assert_fn.call(world.command_bus.build_flyover(Vector2i(70, 10), Vector2i(90, 10)), "build flyover")
	var cost10: int = funds_before - world.funds
	assert_fn.call(cost10 > 0, "flyover costs money (%d)" % cost10)
	assert_fn.call(undo.can_undo(), "can undo flyover")
	undo.undo()
	assert_fn.call(world.funds == funds_before, "flyover undo returns money")

	funds_before = world.funds

	# 11. PATH
	world.command_bus.place_road(Vector2i(5, 30), Vector2i(20, 30), "road")
	assert_fn.call(world.command_bus.build_path(Vector2i(5, 30), Vector2i(20, 30), "footpath"), "build path")
	var cost11: int = funds_before - world.funds
	assert_fn.call(cost11 > 0, "path costs money (%d)" % cost11)
	assert_fn.call(undo.can_undo(), "can undo path")
	undo.undo()
	assert_fn.call(world.funds == funds_before, "path undo returns money")

	funds_before = world.funds

	# 12. FOOTBRIDGE
	world.command_bus.place_road(Vector2i(30, 30), Vector2i(40, 30), "road")
	assert_fn.call(world.command_bus.toggle_footbridge(Vector2i(35, 30)), "toggle footbridge")
	var cost12: int = funds_before - world.funds
	assert_fn.call(cost12 > 0, "footbridge costs money (%d)" % cost12)
	assert_fn.call(undo.can_undo(), "can undo footbridge")
	undo.undo()
	assert_fn.call(world.funds == funds_before, "footbridge undo returns money")

	assert_fn.call(world.funds == 500000, "all funds returned after all undos")
