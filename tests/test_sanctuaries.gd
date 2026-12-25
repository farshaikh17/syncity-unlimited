class_name TestSanctuaries
extends RefCounted


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(12.0)
	world.funds = 1000
	var rect: Rect2i = Rect2i(10, 10, 8, 5)
	assert_fn.call(not world.command_bus.paint_sanctuary(rect) and world.sanctuary_layer.raw_bytes().count(1) == 0,
		"Unaffordable sanctuary leaves the whole map untouched")
	world.funds = 100000
	var before: int = world.funds
	world.specialisations.step_month(world)
	var visitors: float = float(world.specialisations.amounts["tourism"])
	assert_fn.call(world.command_bus.paint_sanctuary(rect) and world.funds == before - rect.get_area() * world.sanctuary.cost_per_tile,
		"Painting protects each tile and charges for the new protected area")
	world.undo_history.undo()
	assert_fn.call(world.funds == before and world.sanctuary_layer.raw_bytes().count(1) == 0, "Undo restores the land and funds")
	world.undo_history.redo()
	assert_fn.call(world.sanctuary_layer.raw_bytes().count(1) == rect.get_area(), "Redo restores the protected area")
	world.specialisations.step_month(world)
	assert_fn.call(float(world.specialisations.amounts["tourism"]) > visitors, "Protected land attracts visitors through the tourism system")

	before = world.funds
	assert_fn.call(not world.command_bus.place_road(Vector2i(8, 11), Vector2i(19, 11))
		and not world.command_bus.zone_area(Rect2i(8, 13, 5, 2), Zones.Type.RESIDENTIAL_LOW)
		and not world.command_bus.place_service(Vector2i(9, 10), "coal_plant") and world.funds == before,
		"Crossing roads, zones and partly overlapping utility footprints are refused without spending")
	assert_fn.call(world.command_bus.build_path(Vector2i(11, 11), Vector2i(15, 11), "footpath")
		and world.command_bus.place_service(Vector2i(12, 12), "visitor_centre"),
		"Footpaths and visitor centres can be built inside")

	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(loaded.sanctuary_layer.to_bytes() == world.sanctuary_layer.to_bytes(), "The protected area survives a save and reload")
	before = loaded.funds
	assert_fn.call(loaded.command_bus.paint_sanctuary(rect, false) and loaded.funds == before - rect.get_area() * world.sanctuary.cost_per_tile
		and loaded.sanctuary_layer.raw_bytes().count(1) == 0, "Removing protection charges for the changed tiles")
	assert_fn.call(loaded.command_bus.place_road(Vector2i(8, 14), Vector2i(19, 14)), "Roads can be built after the protection is removed")
