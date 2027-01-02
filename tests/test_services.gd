class_name TestServices
extends RefCounted
## Service coverage: a circle that fades with distance, a road beside the building, funding and capacity.


static func run(assert_fn: Callable) -> void:
	_test_coverage_circle(assert_fn)
	_test_service_capacity_scaling(assert_fn)
	_test_build_preview(assert_fn)
	_test_inactive_upkeep(assert_fn)


static func _test_coverage_circle(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(35, 5), "street")
	# A second road with no link to the first: the circle covers it all the same.
	world.command_bus.place_road(Vector2i(4, 8), Vector2i(10, 8), "street")
	world.command_bus.place_service(Vector2i(2, 3), "police_station") # radius 24

	var cov_near: float = world.coverage_police_layer.get_value(4, 5)
	var cov_mid: float = world.coverage_police_layer.get_value(14, 5)
	var cov_out: float = world.coverage_police_layer.get_value(32, 5)
	var cov_unlinked: float = world.coverage_police_layer.get_value(5, 8)

	assert_fn.call(cov_near > cov_mid and cov_mid > 0.0, "Police coverage fades with distance (%.1f > %.1f)" % [cov_near, cov_mid])
	assert_fn.call(is_equal_approx(cov_out, 0.0), "Police coverage stops at the edge of the circle")
	assert_fn.call(cov_unlinked > 0.0, "The circle covers ground that no road joins to the station")
	assert_fn.call(world.get_service_upkeep() == 80, "Police station contributes 80 monthly service upkeep")
	world.command_bus.set_funding("police", 0.5)
	world.services.recompute(world)
	assert_fn.call(world.coverage_police_layer.get_value(23, 5) == 0.0, "Less money makes the circle smaller")
	world.command_bus.set_funding("police", 1.2)
	world.services.recompute(world)
	assert_fn.call(world.coverage_police_layer.get_value(28, 5) > 0.0, "More money makes the circle bigger")
	world.command_bus.set_funding("police", 1.0)
	world.command_bus.place_service(Vector2i(20, 30), "police_station")
	assert_fn.call(world.coverage_police_layer.get_value(21, 33) == 0.0, "A station with no road beside it reaches nobody")


static func _test_service_capacity_scaling(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(24, 5), "street")
	world.command_bus.zone_area(Rect2i(6, 6, 6, 2), Zones.Type.RESIDENTIAL_LOW)
	var def_big: Dictionary = world.building_registry.get_def("res_h_t3_4x4") # 1100 residents (exceeds school cap 800)
	for x: int in [6, 10]:
		var lot: Dictionary = world.lot_subdivider.get_lot_at(x, 6)
		if not lot.is_empty():
			world.spawn_building(int(lot["id"]), def_big, false)
	world.command_bus.place_service(Vector2i(2, 3), "elementary_school") # capacity 800

	var cov_at_start: float = world.coverage_education_layer.get_value(4, 5)
	assert_fn.call(cov_at_start > 0.0 and cov_at_start < 200.0, "Over-capacity scales down service coverage (%.1f)" % cov_at_start)

	var ring: ReachRing = ReachRing.new()
	ring.show_for(world, Vector2i(2, 3), Vector2i(2, 2), "police", 24)
	assert_fn.call(ring.visible and ring.shown_tiles == 24 and ring.mesh != null, "The circle drawn is as wide as the one covered")
	ring.show_for(world, Vector2i(2, 3), Vector2i(2, 2), "park", 6)
	assert_fn.call(not ring.visible, "A park has no circle")
	ring.free()


static func _test_build_preview(assert_fn: Callable) -> void:
	var world := SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	var controller := ToolController.new()
	controller.setup(world, null)
	var hint := ToolHint.new()
	hint.setup(controller)
	controller.tool_state.service_id = "police_station"
	controller.tool_state.update_hover(Vector2i(12, 14))
	controller.tool_state.set_mode(ToolState.Mode.SERVICE)
	assert_fn.call(hint._picture.picture_id == "police_station" and hint._picture.has_picture(),
		"The placement card uses the same police station picture as the build tray")
	assert_fn.call(hint._name.text == "Police Station" and hint._cost.text.contains(UiTheme.money(1200))
		and hint._cost.text.contains(UiTheme.money(80)) and not hint._purpose.text.is_empty(),
		"The placement card shows the name, cost, monthly upkeep and purpose")
	assert_fn.call(controller.reach_ring.visible and controller.reach_ring.shown_tiles == 24 and hint._coverage.visible,
		"The selected station shows its projected reach on the map and on the card")
	controller.reach_ring.show_definition(world, Vector2i(12, 14), Vector2i(4, 4), world.services.get_def("landfill"))
	assert_fn.call(controller.reach_ring.shown_tiles == 9, "Landfills preview the actual land-value radius")
	controller.reach_ring.show_definition(world, Vector2i(12, 14), Vector2i(2, 2), world.services.get_def("car_park"))
	assert_fn.call(not controller.reach_ring.visible, "Car parks have no land-value coverage")
	hint.free()
	controller.free()


static func _test_inactive_upkeep(assert_fn: Callable) -> void:
	var old_instant: bool = MegaProjects.instant_build
	MegaProjects.instant_build = true
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(12, 5), "street")
	world.command_bus.place_service(Vector2i(4, 3), "police_station")
	var ids: Array = world.services.service_buildings.keys()
	var sid: int = int(ids[0])
	var site: Dictionary = world.services.service_buildings[sid] as Dictionary
	var listed: int = int(site.get("upkeep", 0))
	site["unfinished"] = true
	assert_fn.call(world.get_service_upkeep() == 0, "Unfinished service buildings do not charge monthly upkeep")
	site.erase("unfinished")
	site["broken"] = true
	assert_fn.call(world.get_service_upkeep() == 0, "Broken service buildings do not charge monthly upkeep")
	site.erase("broken")
	assert_fn.call(world.get_service_upkeep() == listed and listed > 0, "Operational service upkeep remains unchanged")
	MegaProjects.instant_build = old_instant
	world.free()
