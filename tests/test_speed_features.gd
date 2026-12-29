class_name TestSpeedFeatures
extends RefCounted
## Quality presets, automatic slowdown protection, chunked props, sky bake throttling, and ambient life.


static func run(assert_fn: Callable) -> void:
	_test_presets(assert_fn)
	_test_governor(assert_fn)
	_test_chunks(assert_fn)
	_test_nature(assert_fn)
	_test_sky(assert_fn)
	_test_boats(assert_fn)


static func _test_presets(assert_fn: Callable) -> void:
	var prev: GameSettings = null
	var rising: bool = true
	for p: int in range(4):
		var s: GameSettings = GameSettings.new()
		s.apply_preset(p as GameSettings.QualityPreset)
		if prev != null:
			rising = rising and s.render_scale >= prev.render_scale and s.msaa_mode >= prev.msaa_mode
			rising = rising and s.shadow_map_size > prev.shadow_map_size and s.tree_lod_scale > prev.tree_lod_scale and s.building_lod_full > prev.building_lod_full
		prev = s
	assert_fn.call(rising, "Every quality preset is at least as detailed as the one below it")
	assert_fn.call(GraphicsApplier.upscale_mode(0.67) == Viewport.SCALING_3D_MODE_FSR and GraphicsApplier.upscale_mode(1.0) == Viewport.SCALING_3D_MODE_BILINEAR, "Below full size the sharper FSR stretch is used, at full size nothing is stretched")
	assert_fn.call(is_equal_approx(GraphicsApplier.mipmap_bias(0.5), -1.0) and GraphicsApplier.mipmap_bias(1.0) == 0.0, "Textures are read one step sharper per halving of the render scale")
	assert_fn.call(OwnerBuildingBake.flat_material().vertex_color_is_srgb and OwnerBuildingBake.glass_material().vertex_color_is_srgb, "Baked building colours are read as screen colours, so they are not washed out")
	assert_fn.call(GameSettings.preset_for_adapter(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU) == GameSettings.QualityPreset.MEDIUM, "Integrated graphics start on Medium")
	assert_fn.call(GameSettings.preset_for_adapter(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU) == GameSettings.QualityPreset.HIGH, "Dedicated graphics cards start on High")

	var path: String = "user://test_old_settings.json"
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"quality_preset": 2, "time_of_day_mode": "noon", "day_night_enabled": false}')
	f.close()
	var old: GameSettings = GameSettings.new()
	assert_fn.call(not old.load_from_file(path) and old.time_of_day_mode == "noon", "Settings from before the presets keep the time of day but re-pick the graphics")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _test_governor(assert_fn: Callable) -> void:
	var g: QualityGovernor = QualityGovernor.new()
	assert_fn.call(not g.add_second(10.0) and g.level == 0, "One slow second does not change the picture")
	assert_fn.call(g.add_second(10.0) and g.level == 1, "Sustained low FPS lowers detail")
	for _i: int in range(40):
		g.add_second(10.0)
	assert_fn.call(g.level == QualityGovernor.MAX_LEVEL and not g.allows_shadows(), "Detail stops falling at the lowest level")
	assert_fn.call(g.get_render_scale(1.0) >= QualityGovernor.MIN_SCALE, "Render scale never drops below the floor")
	for _i: int in range(QualityGovernor.SECONDS_TO_RAISE):
		g.add_second(60.0)
	assert_fn.call(g.level == QualityGovernor.MAX_LEVEL - 1, "Detail comes back after a smooth spell")
	g.add_second(10.0)
	g.add_second(10.0)
	for _i: int in range(QualityGovernor.SECONDS_TO_RAISE):
		g.add_second(60.0)
	assert_fn.call(g.level == QualityGovernor.MAX_LEVEL, "A failed raise waits longer, so the picture does not flicker between levels")


static func _test_chunks(assert_fn: Callable) -> void:
	var c: ChunkedMultiMesh = ChunkedMultiMesh.create("T", BoxMesh.new(), null, 0.0, 100.0, false)
	var xs: Array[Transform3D] = []
	for x: float in [10.0, 20.0, 300.0, -5.0]:
		xs.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 10.0)))
	c.set_instances(xs)
	assert_fn.call(c.get_cell_count() == 3 and c.get_instance_total() == 4, "Props are split into map cells without losing any")
	c.set_instances([xs[2]])
	assert_fn.call(c.get_cell_count() == 1 and c.get_instance_total() == 1, "Emptied cells are removed")
	c.free()


static func _test_nature(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 128, 128)
	var nature: NatureView = NatureView.new()
	nature.setup(world)
	var before: int = nature.get_tree_count()
	var full_total: int = 0
	for layer: ChunkedMultiMesh in nature._full:
		full_total += layer.get_instance_total()
	assert_fn.call(before > 1000 and full_total == before, "Every tree is drawn in exactly one cell")
	var t: Vector2i = nature._tree_records.keys()[0] as Vector2i
	var here: int = (nature._tree_records[t] as Array).size()
	nature._on_tiles_cleared([t])
	assert_fn.call(nature._dirty_cells.size() == 1 and nature.get_tree_count() == before - here, "Clearing a tile rebuilds only its own cell")
	nature.free()


static func _test_sky(assert_fn: Callable) -> void:
	var env: WorldEnvironment = WorldEnvironment.new()
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var dn: DayNightController = DayNightController.new()
	dn.setup(SimWorld.new(42, 128, 128), env, sun)
	dn.apply_time_mode("cycle")
	dn.apply_time(0.5)
	var start: int = dn.get_sky_bake_count()
	for _i: int in range(600):
		dn._process(1.0 / 60.0)
	assert_fn.call(dn.get_sky_bake_count() - start <= 2, "Ten seconds of play re-bakes the sky at most twice, not every frame")
	dn.free()
	sun.free()
	env.free()


static func _test_boats(assert_fn: Callable) -> void:
	var afloat: bool = true
	var boats: int = 0
	for seed_val: int in [42, 7, 99]:
		var world: SimWorld = SimWorld.new(seed_val, 128, 128)
		var view: AmbientView = AmbientView.new()
		view.setup(world)
		for step: int in range(24):
			view._time = float(step) * 8.0
			for p: Vector3 in view.get_boat_positions():
				boats += 1
				var ts: float = world.terrain.tile_size
				afloat = afloat and world.terrain.is_water_tile(int(p.x / ts), int(p.z / ts))
		view.free()
	assert_fn.call(boats > 0 and afloat, "Boats stay on the water on several maps")
