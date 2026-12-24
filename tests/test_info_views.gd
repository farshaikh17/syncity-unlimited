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

	# --- Parking map view tests ---
	var p_world: SimWorld = SimWorld.new(42, 32, 32)
	# Add a commercial building at (5,5), size 2x2
	var bid: int = 0
	p_world.buildings[bid] = {
		"id": bid,
		"origin": Vector2i(5, 5),
		"size": Vector2i(2, 2),
		"zone_cat": Zones.Category.COMMERCIAL,
		"abandoned": false,
	}
	for y in range(5, 7):
		for x in range(5, 7):
			p_world.tile_to_building[y * p_world.width + x] = bid
	# Add a residential building at (20, 20), size 1x1
	var rid: int = 1
	p_world.buildings[rid] = {
		"id": rid,
		"origin": Vector2i(20, 20),
		"size": Vector2i(1, 1),
		"zone_cat": Zones.Category.RESIDENTIAL,
		"abandoned": false,
	}
	p_world.tile_to_building[20 * p_world.width + 20] = rid

	var p_overlay: InfoViewOverlay = InfoViewOverlay.new()
	p_overlay.setup(p_world)

	# Parking switch off: grey for shop/industry
	p_world.options.parking = false
	assert_fn.call(p_overlay.color_for_mode(InfoViewOverlay.ViewMode.PARKING, p_world, 5, 5) == Color(0.5, 0.5, 0.5, 0.6), "Parking off: shop tile is grey")
	assert_fn.call(p_overlay.color_for_mode(InfoViewOverlay.ViewMode.PARKING, p_world, 20, 20) == InfoViewOverlay.EMPTY_LAND, "Parking off: residential tile is empty land")

	# Parking switch on, not short: blue
	p_world.options.parking = true
	assert_fn.call(p_overlay.color_for_mode(InfoViewOverlay.ViewMode.PARKING, p_world, 5, 5) == InfoViewOverlay.ROOMY, "Parking on, not short: shop tile is blue")

	# Parking switch on, short: orange
	p_world.parking.short_areas[Vector2i(0, 0)] = true  # (5,5)/12 = (0,0)
	assert_fn.call(p_overlay.color_for_mode(InfoViewOverlay.ViewMode.PARKING, p_world, 5, 5) == InfoViewOverlay.CRAMPED, "Parking on, short: shop tile is orange")
	p_overlay.free()

	# --- Rubbish map view tests ---
	var r_world: SimWorld = SimWorld.new(42, 32, 32)
	# Add a garbage service building (landfill) at (10, 10), size 4x4
	r_world.services.service_buildings[0] = {
		"id": 0,
		"def_id": "landfill",
		"origin": Vector2i(10, 10),
		"size": Vector2i(4, 4),
		"category": "garbage",
	}
	r_world.civics.garbage_stress = 0.5

	var r_overlay: InfoViewOverlay = InfoViewOverlay.new()
	r_overlay.setup(r_world)

	# Tile covered by garbage service: green-to-red by stress
	var covered: Color = r_overlay.color_for_mode(InfoViewOverlay.ViewMode.RUBBISH, r_world, 11, 11)
	assert_fn.call(covered.r > 0.5 and covered.g > 0.2 and covered.g < 0.6, "Rubbish: covered tile is green-to-red by stress (r=%.2f g=%.2f)" % [covered.r, covered.g])

	# Tile not covered by garbage service: empty land
	assert_fn.call(r_overlay.color_for_mode(InfoViewOverlay.ViewMode.RUBBISH, r_world, 1, 1) == InfoViewOverlay.EMPTY_LAND, "Rubbish: uncovered tile is empty land")

	# Zero stress: green
	r_world.civics.garbage_stress = 0.0
	assert_fn.call(r_overlay.color_for_mode(InfoViewOverlay.ViewMode.RUBBISH, r_world, 11, 11) == Color(0.2, 0.8, 0.3, 0.15), "Rubbish: zero stress is green")

	# Full stress: red
	r_world.civics.garbage_stress = 1.0
	assert_fn.call(r_overlay.color_for_mode(InfoViewOverlay.ViewMode.RUBBISH, r_world, 11, 11) == Color(0.65, 0.20, 0.10, 0.78), "Rubbish: full stress is red")
	r_overlay.free()

	for view: Dictionary in InfoViewBar.VIEWS:
		var plain: bool = int(view["mode"]) == InfoViewOverlay.ViewMode.NONE
		assert_fn.call(plain or (view.get("key", []) as Array).size() >= 2, "The %s view says what its colours mean" % str(view["label"]))
