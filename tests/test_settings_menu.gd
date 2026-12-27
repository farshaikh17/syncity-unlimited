class_name TestSettingsMenu
extends RefCounted
## Unit tests for GameSettings quality presets, persistence, key bindings, and custom-size city creation.


static func run(assert_fn: Callable) -> void:
	var s: GameSettings = GameSettings.new()
	s.apply_preset(GameSettings.QualityPreset.LOW)
	assert_fn.call(not s.ssao_enabled and not s.shadows_enabled, "LOW preset disables SSAO and shadows")
	s.apply_preset(GameSettings.QualityPreset.HIGH)
	s.day_night_enabled = false
	var path: String = "user://test_settings.json"
	assert_fn.call(s.save_to_file(path), "GameSettings saves to JSON")

	var loaded: GameSettings = GameSettings.new()
	assert_fn.call(loaded.load_from_file(path) and loaded.quality_preset == GameSettings.QualityPreset.HIGH and not loaded.day_night_enabled, "GameSettings loads saved preset and toggles")
	assert_fn.call(GameSettings.key_bindings().size() >= 6, "Key bindings list provides controls reference")

	var custom_world: SimWorld = SimWorld.new(777, 128, 128)
	assert_fn.call(custom_world.width == 128 and custom_world.height == 128 and custom_world.seed_value == 777, "New city initializes requested seed and 128x128 size")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_test_renderer_settings(assert_fn)


static func _test_renderer_settings(assert_fn: Callable) -> void:
	var graphics := GraphicsApplier.new()
	var day := DayNightController.new()
	var nature := NatureView.new()
	var buildings := BuildingView.new()
	graphics.setup(day, nature, buildings)
	var settings := GameSettings.new()
	graphics.apply(settings)
	graphics._warmup = 0.0
	settings.music_volume = 0.2
	settings.menu_colours = "dark"
	settings.reduce_motion = true
	settings.fullscreen = true
	graphics.apply(settings)
	assert_fn.call(graphics._warmup == 0.0, "Audio, menu and window settings do not restart graphics warmup")
	settings.apply_preset(GameSettings.QualityPreset.LOW)
	graphics.apply(settings)
	assert_fn.call(graphics._warmup == GraphicsApplier.WARMUP_SECONDS and is_equal_approx(buildings.lod_full_distance, settings.building_lod_full), "Changing quality still applies the renderer settings")
	graphics._warmup = 0.0
	graphics.apply(settings, true)
	assert_fn.call(graphics._warmup == GraphicsApplier.WARMUP_SECONDS, "Binding a city can reapply unchanged settings to the new scene")
	graphics.free()
	day.free()
	nature.free()
	buildings.free()
