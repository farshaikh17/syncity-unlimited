class_name TestInfoViews
extends RefCounted
## Unit tests for InfoViewOverlay heatmap color mapping and texture refresh across all view modes.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.utilities.power_layer.set_value(2, 2, 1.0)
	world.utilities.water_layer.set_value(2, 2, 1.0)
	world.pollution_air_layer.set_value(4, 4, 150.0)
	world.land_value_layer.set_value(6, 6, 220.0)
	world.coverage_police_layer.set_value(8, 8, 250.0)

	var overlay: InfoViewOverlay = InfoViewOverlay.new()
	overlay.setup(world)

	overlay.set_mode(InfoViewOverlay.ViewMode.POWER)
	assert_fn.call(overlay.get_pixel_color(2, 2).g > overlay.get_pixel_color(10, 10).g, "Power heatmap colors powered green vs unpowered red")

	world.zone_layer.set_value(12, 12, float(Zones.Type.RESIDENTIAL_LOW))
	assert_fn.call(InfoViewOverlay.color_for_mode(InfoViewOverlay.ViewMode.POWER, world, 12, 12) == InfoViewOverlay.MISSING, "A zoned block without power is red")
	assert_fn.call(InfoViewOverlay.color_for_mode(InfoViewOverlay.ViewMode.POWER, world, 20, 20) == InfoViewOverlay.EMPTY_LAND, "Empty land is not marked as missing power")

	overlay.set_mode(InfoViewOverlay.ViewMode.WATER)
	assert_fn.call(overlay.get_pixel_color(2, 2).b > overlay.get_pixel_color(10, 10).b, "Water heatmap colors watered blue vs dry red")

	overlay.set_mode(InfoViewOverlay.ViewMode.POLLUTION)
	assert_fn.call(overlay.get_pixel_color(4, 4).r > overlay.get_pixel_color(10, 10).r, "Pollution heatmap highlights polluted tile")

	overlay.set_mode(InfoViewOverlay.ViewMode.LAND_VALUE)
	assert_fn.call(overlay.get_pixel_color(6, 6).g > overlay.get_pixel_color(10, 10).g, "Land value heatmap highlights high-value tile")

	overlay.set_mode(InfoViewOverlay.ViewMode.POLICE)
	assert_fn.call(overlay.get_pixel_color(8, 8).b > overlay.get_pixel_color(10, 10).b, "Police heatmap highlights covered tile")

	overlay.set_mode(InfoViewOverlay.ViewMode.NONE)
	world.terrain.heights.fill(40.0)
	world.wide.terrain_changed.emit(Rect2i(0, 0, 32, 32))
	overlay.set_mode(InfoViewOverlay.ViewMode.POWER)
	assert_fn.call(overlay._mesh_inst.mesh.get_aabb().position.y > 39.0, "Map views follow the ground after it is reshaped")
	overlay.free()

	# Parking: colours only shop and industry plots; grey off, orange short, blue enough.
	var p_world: SimWorld = SimWorld.new(7, 32, 32)
	p_world.milestones.enforce_unlocks = false
	p_world.terrain.heights.fill(2.0)
	var p_tile: Vector2i = Vector2i(5, 5)
	p_world.tile_to_building[5 * 32 + 5] = 7
	p_world.buildings[7] = {"zone_cat": Zones.Category.COMMERCIAL, "id": 7}
	p_world.options.parking = false
	assert_fn.call(InfoViewOverlay.color_for_mode(InfoViewOverlay.ViewMode.PARKING, p_world, 5, 5) == InfoViewOverlay.PARKING_OFF, "Parking view is grey with the switch off")
	p_world.options.parking = true
	assert_fn.call(InfoViewOverlay.color_for_mode(InfoViewOverlay.ViewMode.PARKING, p_world, 5, 5) == InfoViewOverlay.PARKING_OK, "Parking view is blue when covered")
	p_world.parking.short_areas[Vector2i(5, 5) / 12] = true
	assert_fn.call(InfoViewOverlay.color_for_mode(InfoViewOverlay.ViewMode.PARKING, p_world, 5, 5) == InfoViewOverlay.PARKING_SHORT, "Parking view is orange when short")
	assert_fn.call(InfoViewOverlay.color_for_mode(InfoViewOverlay.ViewMode.PARKING, p_world, 30, 30) == InfoViewOverlay.EMPTY_LAND, "Parking view is empty land off a shop/industry plot")

	# Rubbish: tiles covered by a garbage service, green to red as stress grows.
	var r_world: SimWorld = SimWorld.new(7, 32, 32)
	r_world.milestones.enforce_unlocks = false
	r_world.terrain.heights.fill(2.0)
	r_world.funds = 100000
	assert_fn.call(r_world.command_bus.place_service(Vector2i(10, 10), "landfill"), "Rubbish test: landfill placed")
	r_world.civics.garbage_stress = 0.0
	assert_fn.call(InfoViewOverlay.color_for_mode(InfoViewOverlay.ViewMode.RUBBISH, r_world, 11, 11) == Color(0.2, 0.8, 0.3, 0.65), "Rubbish view is green on a landfill tile with no stress")
	r_world.civics.garbage_stress = 1.0
	var red: Color = InfoViewOverlay.color_for_mode(InfoViewOverlay.ViewMode.RUBBISH, r_world, 11, 11)
	assert_fn.call(is_equal_approx(red.r, 0.95) and is_equal_approx(red.g, 0.15) and is_equal_approx(red.b, 0.15), "Rubbish view is red at full stress")
	assert_fn.call(InfoViewOverlay.color_for_mode(InfoViewOverlay.ViewMode.RUBBISH, r_world, 30, 30) == InfoViewOverlay.EMPTY_LAND, "Rubbish view is empty land off a garbage service")

	for view: Dictionary in InfoViewBar.VIEWS:
		var plain: bool = int(view["mode"]) == InfoViewOverlay.ViewMode.NONE
		assert_fn.call(plain or (view.get("key", []) as Array).size() >= 2, "The %s view says what its colours mean" % str(view["label"]))
