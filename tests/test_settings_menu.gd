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
