extends RefCounted
## The lane report exposes existing automatic and manual junction controls in one place.


static func run(check: Callable) -> void:
	var world := SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(6, 20), Vector2i(34, 20), "avenue")
	world.command_bus.place_road(Vector2i(20, 6), Vector2i(20, 34), "avenue")
	var mid := Vector2i(20, 20)
	var rg: RoadGraph = world.road_graph
	SignalTiming.auto_tune_junction(world, mid)
	var panel := LanePanel.new()
	panel.setup(world)
	panel.show_junction(mid)
	var auto: Button = panel._control_buttons["auto"]
	var stop: Button = panel._control_buttons["stop"]
	var lights: Button = panel._control_buttons["lights"]
	check.call(auto.disabled and panel._control_summary.text.contains("Traffic lights") and panel._control_summary.text.contains("automatic"), "Junction report names actual automatically chosen lights")
	check.call(panel._control_summary.text.contains("signal cycle"), "Report reads the existing signal timing")
	var funds: int = world.funds
	stop.pressed.emit()
	check.call(rg.junction_control(mid) == "stop" and world.funds == funds - int(RoadBuilder.JUNCTION_COST["stop"]), "Stop signs button changes actual junction for displayed cost")
	check.call(not rg.extras.signal_plans.has(mid) and not rg.junction_info(mid, {}).has("signal_plan"), "Stopped junction does not retain stale light timing")
	check.call(stop.disabled and not auto.disabled and panel._control_summary.text.contains("player choice"), "Manual stop signs and return-to-auto availability are visible")
	world.funds = 0
	lights.pressed.emit()
	check.call(rg.junction_control(mid) == "stop" and panel._control_summary.text.contains("Not enough funds"), "Unavailable funds leave signs unchanged and explain refusal")
	world.funds = funds
	lights.pressed.emit()
	check.call(rg.junction_control(mid) == "lights" and lights.disabled and world.funds == funds - int(RoadBuilder.JUNCTION_COST["lights"]), "Player can install lights at actual listed cost")
	panel.change_lane(3, 0)
	check.call(rg.extras.lanes.has(mid), "Turning lanes remain independently editable in same report")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	check.call(loaded.road_graph.extras.junction.get(mid, "") == "lights" and loaded.road_graph.extras.lanes.has(mid), "Manual lights and lanes survive save/load")
	auto.pressed.emit()
	check.call(not rg.extras.junction.has(mid) and rg.junction_control(mid) == "lights" and auto.disabled, "Automatic button restores game control")
	check.call(rg.extras.lanes.has(mid), "Restoring automatic signals does not discard manual lanes")
	panel.free()
