class_name TestPhase1Life
extends RefCounted
## Landmarks, power lines, zone overlay visibility, traffic lanes, pedestrians and big-city building models.


static func run(assert_fn: Callable) -> void:
	_test_landmark_meshes(assert_fn)
	_test_power_lines(assert_fn)
	_test_overlay_visibility(assert_fn)
	_test_traffic_keeps_left_and_curves(assert_fn)
	_test_traffic_survives_update(assert_fn)
	_test_visual_clock(assert_fn)
	_test_pedestrians(assert_fn)
	_test_icon_grouping(assert_fn)
	_test_big_city_keeps_real_models(assert_fn)


static func _flat_world(size: int) -> SimWorld:
	var world: SimWorld = SimWorld.new(42, size, size)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	return world


static func _test_landmark_meshes(assert_fn: Callable) -> void:
	var world: SimWorld = _flat_world(32)
	var plain: Array[String] = []
	var ids: Array = world.services.defs.keys()
	for u_v: Variant in world.utilities.defs.keys():
		var kind: String = str((world.utilities.defs[u_v] as Dictionary)["kind"])
		if kind == "power_plant" or kind == "water_source":
			ids.append(u_v)
	var fallback: int = LandmarkBuilder.get_mesh("unknown", Vector2i(2, 2), 8.0).surface_get_array_len(0)
	var model_drawn: Array[String] = ModelDefs.ids() # drawn from their own approved model, not from the built-in shapes
	for id_v: Variant in ids:
		if model_drawn.has(str(id_v)):
			continue
		var mesh: ArrayMesh = LandmarkBuilder.get_mesh(str(id_v), Vector2i(2, 2), 8.0)
		if mesh.surface_get_array_len(0) <= fallback * 2:
			plain.append(str(id_v))
	assert_fn.call(ids.size() >= 10 and plain.is_empty(), "Every service and utility has its own landmark model (plain: %s)" % str(plain))


static func _test_power_lines(assert_fn: Callable) -> void:
	var world: SimWorld = _flat_world(48)
	for x: int in range(4, 25):
		world.command_bus.place_service(Vector2i(x, 10), "power_line")
	var view: UtilityView = UtilityView.new()
	view.setup(world)
	assert_fn.call(view.get_pole_count() >= 5 and view.get_pole_count() <= 8, "A 21-tile line is carried by spaced pylons, not one pillar per tile (%d)" % view.get_pole_count())
	assert_fn.call(view.get_wire_span_count() == view.get_pole_count() - 1, "Wires join every pylon in the run (%d spans)" % view.get_wire_span_count())
	view.free()


static func _test_overlay_visibility(assert_fn: Callable) -> void:
	var world: SimWorld = _flat_world(32)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(12, 10), "street")
	world.command_bus.zone_area(Rect2i(5, 11, 4, 2), Zones.Type.RESIDENTIAL_LOW)
	var overlay: ZoneOverlay = ZoneOverlay.new()
	overlay.setup(world)
	assert_fn.call(not overlay.visible, "Zone overlay is hidden in normal play")
	overlay.set_tool_mode(ToolState.Mode.ZONE)
	assert_fn.call(overlay.visible and overlay.get_child_count() > 0, "Zone overlay appears while zoning")
	overlay.set_tool_mode(ToolState.Mode.NONE)
	assert_fn.call(not overlay.visible, "Zone overlay hides again when the tool is put away")
	overlay.free()


static func _corner_sampler(world: SimWorld) -> CarSampler:
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(12, 10), "street")
	world.command_bus.place_road(Vector2i(12, 10), Vector2i(12, 18), "street")
	var tiles: Array[Vector2i] = []
	for x: int in range(4, 13):
		tiles.append(Vector2i(x, 10))
	for y: int in range(11, 19):
		tiles.append(Vector2i(12, y))
	world.traffic.trip_paths = [{"tiles": tiles, "trips": 20}]
	var sampler: CarSampler = CarSampler.new()
	sampler.setup(world)
	return sampler


static func _test_traffic_keeps_left_and_curves(assert_fn: Callable) -> void:
	var world: SimWorld = _flat_world(32)
	var sampler: CarSampler = _corner_sampler(world)
	var route: Dictionary = sampler._routes[0]
	var pts: PackedVector3Array = route["pts"]
	var dirs: PackedVector3Array = route["dirs"]
	var centre_z: float = 10.5 * world.terrain.tile_size
	assert_fn.call(pts[2].z < centre_z - 0.8, "Eastbound traffic keeps to the left lane (z %.2f vs centre %.2f)" % [pts[2].z, centre_z])
	var sharpest: float = 1.0
	for i: int in range(1, dirs.size()):
		sharpest = minf(sharpest, dirs[i].dot(dirs[i - 1]))
	assert_fn.call(sharpest > 0.85, "Vehicles steer through a 90 degree corner gradually (sharpest step %.0f deg)" % rad_to_deg(acos(sharpest)))
	sampler.free()


static func _test_visual_clock(assert_fn: Callable) -> void:
	var world: SimWorld = _flat_world(32)
	var cars: CarSampler = _corner_sampler(world)
	var start: Vector3 = cars.get_car_position(0)
	cars.animation_speed = 0.0
	cars._process(0.1)
	assert_fn.call(start.is_equal_approx(cars.get_car_position(0)), "Paused traffic keeps its position")
	cars.animation_speed = 4.0
	cars._process(0.1)
	assert_fn.call(not start.is_equal_approx(cars.get_car_position(0)), "Traffic moves again at the selected speed")
	var weather := WeatherView.new()
	weather.setup(world, null, null)
	weather.set_animation_speed(0.0)
	weather._process(0.5)
	assert_fn.call(weather._weather_time == 0.0 and weather._rain.speed_scale == 0.0 and weather._snow.speed_scale == 0.0, "Pause freezes rain and snow, including the particle lifetime clock")
	weather.set_animation_speed(4.0)
	weather._process(0.5)
	assert_fn.call(weather._weather_time == 2.0 and weather._rain.speed_scale == 4.0 and weather._snow.speed_scale == 4.0, "The fastest speed advances precipitation four times as fast")
	var utilities := UtilityView.new()
	utilities.setup(world)
	utilities.advance_turbines(0.0)
	assert_fn.call(utilities._rotor_angle == 0.0, "Windmill blades stay at the same angle while paused")
	utilities.advance_turbines(0.4)
	assert_fn.call(is_equal_approx(utilities._rotor_angle, 0.4 * UtilityView.ROTOR_RADIANS_PER_SECOND), "Windmill rotation uses scaled time without jumps")
	utilities.free()
	weather.free()
	cars.free()


static func _test_traffic_survives_update(assert_fn: Callable) -> void:
	var world: SimWorld = _flat_world(32)
	var sampler: CarSampler = _corner_sampler(world)
	for i: int in range(20):
		sampler.step_animation(0.1)
	var before: Vector3 = sampler.get_car_position(0)
	world.traffic_updated.emit()
	assert_fn.call(sampler.get_car_position(0).distance_to(before) < 0.1, "Monthly traffic update does not teleport cars")
	sampler.free()


static func _test_pedestrians(assert_fn: Callable) -> void:
	var world: SimWorld = _flat_world(32)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(20, 10), "street")
	var view: PedestrianView = PedestrianView.new()
	view.setup(world)
	assert_fn.call(view.get_person_count() == 0, "Nobody walks beside empty land")
	for x: int in range(6, 16):
		world.command_bus.place_service(Vector2i(x, 11), "park")
	view.rebuild()
	assert_fn.call(view.get_person_count() >= 8, "People walk beside parks (%d)" % view.get_person_count())
	view.free()


static func _test_icon_grouping(assert_fn: Callable) -> void:
	var world: SimWorld = _flat_world(32)
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(10, 4), "street")
	world.command_bus.zone_area(Rect2i(2, 5, 6, 1), Zones.Type.RESIDENTIAL_LOW)
	for lid_v: Variant in world.lot_subdivider.lots.keys():
		var bid: int = world.spawn_building(int(lid_v), world.building_registry.get_def("res_l_t1_1x1"), false)
		if bid >= 0:
			world.buildings[bid]["has_power"] = false
	var icons: ProblemIcons = ProblemIcons.new()
	icons.setup(world)
	var near: int = icons.get_icon_count()
	icons.set_view_distance(900.0)
	assert_fn.call(near >= 2 and icons.get_icon_count() == 1, "Warning icons group by district when zoomed out (%d to %d)" % [near, icons.get_icon_count()])
	icons.free()


static func _test_big_city_keeps_real_models(assert_fn: Callable) -> void:
	var world: SimWorld = _flat_world(128)
	var def: Dictionary = world.building_registry.get_def("res_l_t1_1x1")
	var made: int = 0
	for y: int in range(0, 128, 2):
		for x: int in range(0, 128):
			if made > BuildingView.DENSE_CITY_BUILDINGS:
				break
			made += 1
			world.lot_subdivider.lots[made] = {"id": made, "origin": Vector2i(x, y), "size": Vector2i(1, 1), "zone_type": Zones.Type.RESIDENTIAL_LOW, "road_tile": Vector2i(x, y + 1), "facing": Vector2i(0, 1), "building_id": -1}
			world.spawn_building(made, def)
	var view: BuildingView = BuildingView.new()
	view.setup(world)
	var smallest: int = 1 << 30
	for by_key_v: Variant in view._chunk_multimeshes.values():
		for mmi_v: Variant in (by_key_v as Dictionary).values():
			smallest = mini(smallest, (mmi_v as MultiMeshInstance3D).multimesh.mesh.surface_get_array_len(0))
	# The new owner buildings are not in the chunk groups but in their own layer, so count and check them there too:
	# every one of them must have a middle and a near model with real detail, and only the far level may be a box.
	var owner_count: int = view.get_owner_building_count()
	var layer: OwnerBuildingLayer = view._owner_layer
	if layer != null:
		layer.commit()
		for slot_v: Variant in layer._slots.values():
			# The detail meshes are loaded when the camera comes near: load them the way the layer does.
			var pack: Dictionary = OwnerModels.building_detail(str((slot_v as Dictionary)["id"]))
			for level: String in ["near", "mid"]:
				var mesh: Mesh = pack[level] as Mesh
				var verts: int = 0
				for s: int in range(mesh.get_surface_count()):
					verts += mesh.surface_get_array_len(s)
				smallest = mini(smallest, verts)
	assert_fn.call(view.get_rendered_instance_count() + owner_count == made and smallest > 100, "Cities past %d buildings keep detailed models, not boxes (%d buildings, %d vertices)" % [BuildingView.DENSE_CITY_BUILDINGS, view.get_rendered_instance_count() + owner_count, smallest])
	view.free()
