class_name TestStopReport
extends RefCounted
## Pointing at a stop says who uses it, who lives within walking distance and how many it carries.


static func run(assert_fn: Callable) -> void:
	test_auto_stops(assert_fn)
	test_railway(assert_fn)
	test_waiting_stop_picture(assert_fn)
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	var t: TransitSystem = world.transit
	assert_fn.call(t.stop_report(world, Vector2i(10, 10)).is_empty(), "Nothing to report where no stop stands")
	world.command_bus.place_road(Vector2i(8, 10), Vector2i(40, 10), "road")
	var ok: bool = world.command_bus.build_transit_line("bus", [Vector2i(10, 10), Vector2i(30, 10)])
	assert_fn.call(ok, "A bus line can be built: %s" % world.last_action_error)
	var r: Dictionary = t.stop_report(world, Vector2i(10, 10))
	assert_fn.call(not r.is_empty() and int(r["capacity"]) > 0, "A stop reports its capacity: %s" % str(r))
	assert_fn.call(r.has("users") and r.has("walkers"), "and how many use it and walk to it")


static func test_auto_stops(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	world.command_bus.place_road(Vector2i(8, 10), Vector2i(50, 10), "road")
	world.command_bus.place_road(Vector2i(30, 10), Vector2i(30, 40), "road")
	var t: TransitSystem = world.transit
	assert_fn.call(world.command_bus.place_bus_stop(Vector2i(10, 10)) and t.lines.is_empty() and t.pending_stops.size() == 1, "A first lone stop waits for a partner")
	assert_fn.call(not world.command_bus.place_bus_stop(Vector2i(10, 10)), "The same stop twice is refused")
	var before: int = world.funds
	assert_fn.call(t.bus_stop_problem(world, Vector2i(11, 10)).begins_with("Too close"), "Hover explains the spacing restriction")
	assert_fn.call(not world.command_bus.place_bus_stop(Vector2i(11, 10)) and world.funds == before and t.pending_stops.size() == 1, "An adjacent pending stop is refused without charging")
	assert_fn.call(t.bus_stop_problem(world, Vector2i(12, 10)).is_empty(), "A stop with a full intervening tile is allowed")
	assert_fn.call(not world.command_bus.place_bus_stop(Vector2i(10, 14)), "A stop off the road is refused")
	assert_fn.call(world.command_bus.place_bus_stop(Vector2i(48, 10)) and t.lines.size() == 1 and t.pending_stops.is_empty(), "The second stop makes a line by itself: %s" % world.last_action_error)
	var line: Dictionary = t.lines.values()[0] as Dictionary
	assert_fn.call(bool(line.get("auto", false)) and (line["stops"] as Array).size() == 2, "and that line is automatic")
	assert_fn.call(world.command_bus.place_bus_stop(Vector2i(30, 30)) and t.lines.size() == 1 and (line["stops"] as Array).size() == 3, "A third stop joins the same line")
	assert_fn.call((line["stops"] as Array).find(Vector2i(30, 30)) == 1, "at the place that adds the least detour")
	assert_fn.call(not (line["path"] as Array).is_empty() and float(line["daily_riders"]) >= 0.0, "and the buses have a route")
	before = world.funds
	assert_fn.call(not world.command_bus.place_bus_stop(Vector2i(47, 10)) and world.funds == before, "An adjacent active stop is refused without charging")
	assert_fn.call(not world.command_bus.build_transit_line("bus", [Vector2i(20, 10), Vector2i(21, 10)]) and world.funds == before, "A hand-drawn line cannot create adjacent physical stops")
	assert_fn.call(not world.command_bus.build_transit_line("bus", [Vector2i(49, 10), Vector2i(20, 10)]), "A manual line cannot create a stop next to an existing one")
	assert_fn.call(world.command_bus.build_transit_line("bus", [Vector2i(48, 10), Vector2i(20, 10)]), "A manual line can share an existing stop")
	var reloaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(reloaded.transit.bus_stop_problem(reloaded, Vector2i(47, 10)).begins_with("Too close"), "Spacing works after reloading a city")


static func test_railway(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(8, 10), Vector2i(50, 10), "road")
	assert_fn.call(TransitSystem.railway_kind(world, [Vector2i(10, 10), Vector2i(40, 10)], "middle") == "tram", "Railway along a street is a tram")
	assert_fn.call(TransitSystem.railway_kind(world, [Vector2i(10, 20), Vector2i(40, 30)], "middle") == "train", "over open land a train")
	assert_fn.call(TransitSystem.railway_kind(world, [Vector2i(10, 10), Vector2i(40, 10)], "raised") == "skytrain", "raised above a street an elevated line")
	assert_fn.call(TransitSystem.railway_kind(world, [Vector2i(10, 20), Vector2i(40, 30)], "raised") == "monorail", "raised over land a monorail")
	assert_fn.call(TransitSystem.railway_kind(world, [Vector2i(10, 20), Vector2i(40, 30)], "under") == "metro", "underground a metro")


## The first stop is already paid for, drawn, and has click-open information.
static func test_waiting_stop_picture(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	world.command_bus.place_road(Vector2i(8, 10), Vector2i(50, 10), "road")
	var tile: Vector2i = Vector2i(10, 10)
	var view: TransitView = TransitView.new()
	view.setup(world)
	assert_fn.call(view._stops_mi.mesh == null, "No shelter before the first stop is placed")
	assert_fn.call(world.command_bus.place_bus_stop(tile), "A first bus stop can be bought")
	view._process(0.6)
	assert_fn.call(view._stops_mi.mesh != null and view._vehicle_nodes.is_empty(), "A waiting stop draws its shelter without inventing a bus route")
	var controller: ToolController = ToolController.new()
	controller.setup(world, null)
	var panel: BuildingInfoPanel = BuildingInfoPanel.new()
	panel.setup(world, controller)
	controller.tile_clicked.emit(tile)
	assert_fn.call(panel.get_window_control().visible and panel._stop_label.visible and panel._stop_label.text.contains("Waiting for another stop"), "Clicking the stop explains how to start a line")
	var back: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	view.setup(back)
	assert_fn.call(back.transit.pending_stops.has(tile) and view._stops_mi.mesh != null, "The waiting shelter survives a saved city")
	assert_fn.call(back.command_bus.bulldoze(Rect2i(tile, Vector2i.ONE)), "The waiting stop can be removed")
	view._process(0.6)
	assert_fn.call(back.transit.pending_stops.is_empty() and view._stops_mi.mesh == null, "Demolishing the waiting stop redraws the scene without its shelter")
	assert_fn.call(world.command_bus.place_bus_stop(Vector2i(30, 10)), "A second connected stop starts a real line")
	controller.tile_clicked.emit(tile)
	assert_fn.call(panel._stop_label.visible and panel._stop_label.text.contains("riders/day") and not panel._stop_label.text.contains("Waiting for another stop"), "The same click shows real line data once connected")
	view.setup(world)
	assert_fn.call(view._stops_mi.mesh != null and not view._vehicle_nodes.is_empty(), "The connected line draws its shelters and vehicles")
	panel.free()
	controller.free()
	view.free()
