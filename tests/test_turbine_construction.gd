extends RefCounted
## New player-placed turbines use the shared construction scaffold, without
## altering their cost, power production, or saved-city format.


static func run(check: Callable) -> void:
	var world := SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(20, 4), "street")
	check.call(world.command_bus.place_service(Vector2i(2, 5), "wind_turbine"), "Existing turbine placed before binding city")
	var view := BuildingView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.setup(world)
	check.call(view._scaffolding_mmi.multimesh.instance_count == 0, "Loaded turbines don't restart construction")
	var tile := Vector2i(4, 5)
	check.call(world.command_bus.place_service(tile, "wind_turbine"), "New turbine placed through player command")
	var uid: int = world.utilities.tile_to_utility[tile.y * world.width + tile.x]
	check.call(view._turbine_construction_end_day.has(uid) and view._scaffolding_mmi.multimesh.instance_count == 1, "New turbine has a visible scaffold immediately")
	var end: int = int(view._turbine_construction_end_day.get(uid, -1))
	check.call(end == world.tick_count + BuildingView.CONSTRUCTION_DAYS, "Turbine follows the existing 12-day construction sequence")
	check.call(world.command_bus.place_service(Vector2i(6, 5), "water_tower"), "Other utility placed")
	world.utilities_changed.emit()
	check.call(view._turbine_construction_end_day.size() == 1 and int(view._turbine_construction_end_day.get(uid, -1)) == end, "Unrelated utility changes do not start or reset construction")
	world.tick(BuildingView.CONSTRUCTION_DAYS - 1)
	check.call(view._scaffolding_mmi.multimesh.instance_count == 1, "Scaffold remains until the last day")
	world.tick(1)
	check.call(view._scaffolding_mmi.multimesh.instance_count == 0 and world.utilities.utility_buildings.has(uid), "Scaffold clears on schedule and turbine stays")
	check.call(world.command_bus.place_service(Vector2i(8, 5), "wind_turbine"), "Another turbine starts construction")
	check.call(world.command_bus.bulldoze(Rect2i(8, 5, 1, 1)) and view._scaffolding_mmi.multimesh.instance_count == 0, "Bulldozing removes its scaffold immediately")
	check.call(world.command_bus.place_service(Vector2i(10, 5), "wind_turbine") and view._scaffolding_mmi.multimesh.instance_count == 1, "Further placements still start construction")
	view.finish_construction()
	check.call(view._scaffolding_mmi.multimesh.instance_count == 0, "Existing finish-construction command also clears turbine scaffold")
	world.utilities_changed.emit()
	check.call(view._scaffolding_mmi.multimesh.instance_count == 0, "Completed turbine stays complete on refresh")
	view.setup(world)
	check.call(view._scaffolding_mmi.multimesh.instance_count == 0, "Rebinding a city keeps its existing turbines complete")
	view.free()
