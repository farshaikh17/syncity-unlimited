class_name TestSettingsMenu
extends RefCounted
## Unit tests for GameSettings quality presets, persistence, key bindings, and custom-size city creation.


static func run(assert_fn: Callable) -> void:
	var s: GameSettings = GameSettings.new()
	s.apply_preset(GameSettings.QualityPreset.LOW)
	assert_fn.call(not s.ssao_enabled and not s.shadows_enabled, "LOW preset disables SSAO and shadows")
	s.apply_preset(GameSettings.QualityPreset.HIGH)
	s.day_night_enabled = false
	s.edge_pan = false
	s.camera_pan_percent = 150
	s.window_size_choice = 3
	s.fullscreen = true
	var path: String = "user://test_settings.json"
	assert_fn.call(s.save_to_file(path), "GameSettings saves to JSON")

	var loaded: GameSettings = GameSettings.new()
	assert_fn.call(loaded.load_from_file(path) and loaded.quality_preset == GameSettings.QualityPreset.HIGH and not loaded.day_night_enabled, "GameSettings loads saved preset and toggles")
	assert_fn.call(loaded.camera_pan_percent == 150 and loaded.window_size_choice == 3 and loaded.fullscreen and not loaded.edge_pan, "Camera speed and window-size preference survive saving, including while fullscreen")
	assert_fn.call(GameSettings.fitted_window_size(1, Vector2i(1920, 1080)) == Vector2i(1280, 720), "Window size uses requested resolution if it fits")
	var small: Vector2i = GameSettings.fitted_window_size(4, Vector2i(1366, 720))
	assert_fn.call(small.x <= 1334 and small.y <= 640 and absf(float(small.x) / float(small.y) - 16.0 / 9.0) < 0.01, "Oversize window fits usable monitor without distortion")
	var legacy: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	legacy.store_string('{"graphics_version":2,"camera_version":2,"quality_preset":1}')
	legacy.close()
	loaded.load_from_file(path)
	assert_fn.call(loaded.camera_pan_percent == 100 and loaded.window_size_choice == 0 and not loaded.fullscreen, "Older settings retain normal camera and maximized window defaults")
	assert_fn.call(GameSettings.key_bindings().size() >= 6, "Key bindings list provides controls reference")

	var custom_world: SimWorld = SimWorld.new(777, 128, 128)
	assert_fn.call(custom_world.width == 128 and custom_world.height == 128 and custom_world.seed_value == 777, "New city initializes requested seed and 128x128 size")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_test_renderer_settings(assert_fn)
	_test_preference_controls(assert_fn)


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

class SettingsHarness extends MainMenu:
	func _commit_settings() -> void:
		settings_changed.emit(settings)


static func _test_preference_controls(check: Callable) -> void:
	var menu := SettingsHarness.new()
	var saved := GameSettings.new()
	menu.setup(saved)
	menu._open("settings")
	var camera := CameraRig.new()
	camera.pan_speed = 180.0
	var changed: Array[int] = [0]
	menu.settings_changed.connect(func(s: GameSettings) -> void:
		changed[0] += 1
		camera.pan_speed_multiplier = float(s.camera_pan_percent) / 100.0)
	menu._settings_buttons["Display"].pressed.emit()
	var window: OptionButton = menu.find_child("WindowSizeChoice", true, false) as OptionButton
	check.call(window != null and window.item_count == 5 and window.selected == 0, "Display has a maximized choice and four actual window size options")
	window.item_selected.emit(2)
	check.call(saved.window_size_choice == 2 and changed[0] == 1, "Window size commits through the existing Settings signal")
	menu._settings_buttons["Controls"].pressed.emit()
	var speed: OptionButton = menu.find_child("CameraPanSpeed", true, false) as OptionButton
	check.call(speed != null and speed.selected == 2 and speed.item_count == 6, "Controls has six movement speeds, defaulting to 100 percent")
	speed.item_selected.emit(5)
	check.call(saved.camera_pan_percent == 200 and camera.effective_pan_speed() == 360.0, "Fast choice doubles the map's camera movement speed")
	speed.item_selected.emit(0)
	check.call(saved.camera_pan_percent == 50 and camera.effective_pan_speed() == 90.0, "Slow choice halves the base speed without compounding previous changes")
	menu._settings_buttons["Interface"].pressed.emit()
	var appearance: OptionButton = menu.find_child("PremiumAppearanceChoice", true, false) as OptionButton
	check.call(appearance != null and appearance.item_count == 3, "Settings exposes automatic, light and dark premium modes")
	if appearance != null:
		appearance.item_selected.emit(2)
		check.call(saved.menu_colours == "dark", "Selecting Obsidian commits dark preference")
		appearance.item_selected.emit(1)
		check.call(saved.menu_colours == "light", "Selecting Alabaster commits light preference")
	camera.free()
	menu.free()
