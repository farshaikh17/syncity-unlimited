class_name TestAccessSettings
extends RefCounted
## Colour-blind colours and interface size are saved and switch the colours.


static func run(assert_fn: Callable) -> void:
	var s: GameSettings = GameSettings.new()
	s.colour_blind = true
	s.ui_scale_percent = 125
	var path: String = "user://test_access.json"
	s.save_to_file(path)
	var back: GameSettings = GameSettings.new()
	back.load_from_file(path)
	assert_fn.call(back.colour_blind and back.ui_scale_percent == 125, "Access: colour-blind and size are saved and loaded")
	var plain: GameSettings = GameSettings.new()
	assert_fn.call(not plain.colour_blind and plain.ui_scale_percent == 100, "Access: the defaults are normal colours and normal size")
	UiTheme.set_colour_blind(true)
	assert_fn.call(UiTheme.GOOD == UiTheme.SAFE_GOOD and UiTheme.BAD == UiTheme.SAFE_BAD and UiTheme.GOOD.b > UiTheme.GOOD.r, "Access: good is blue and bad is orange")
	UiTheme.set_colour_blind(false)
	assert_fn.call(UiTheme.GOOD == UiTheme.DEFAULT_GOOD and UiTheme.BAD == UiTheme.DEFAULT_BAD, "Access: switching off brings green and red back")
	assert_fn.call(GameSettings.max_ui_scale(Vector2(1366, 768)) == 100 and GameSettings.max_ui_scale(Vector2(1280, 720)) == 100, "Access: a laptop screen keeps the normal size")
	assert_fn.call(GameSettings.max_ui_scale(Vector2(1600, 900)) == 125 and GameSettings.max_ui_scale(Vector2(1920, 1080)) == 150 and GameSettings.max_ui_scale(Vector2(3840, 400)) == 100, "Access: bigger screens allow bigger sizes, a short one does not")
	# The existing maximum-size API remains compatible with old preferences.
	for size: Vector2 in [Vector2(1280, 720), Vector2(1366, 768), Vector2(1920, 1080), Vector2(2560, 1440)]:
		var small: float = GameSettings.interface_content_scale(size, 75)
		var medium: float = GameSettings.interface_content_scale(size, 100)
		var big: float = GameSettings.interface_content_scale(size, 125)
		assert_fn.call(small < medium and medium < big and big <= 1.0, "Three distinct safe interface sizes at " + str(size))
	assert_fn.call(is_equal_approx(GameSettings.interface_content_scale(Vector2(1920, 1080), 100) * 1.5, 1.0), "Medium cancels automatic 150% stretch at 1080p")
	s.ui_scale_percent = 75
	s.save_to_file(path)
	assert_fn.call(back.load_from_file(path) and back.ui_scale_percent == 75, "Small size survives restart")
	s.ui_scale_percent = 150
	s.save_to_file(path)
	assert_fn.call(back.load_from_file(path) and back.ui_scale_percent == 150, "Legacy largest preference survives restart")
	UiTheme.set_dark_mode(false)
	assert_fn.call((UiTheme.get_theme().default_font as FontVariation).base_font == UiTheme.JAKARTA_FILE and UiTheme.JAKARTA_FILE.resource_path.ends_with("PlusJakartaSans.ttf"), "Approved light font is the shared UI default")
	UiTheme.set_dark_mode(true)
	assert_fn.call((UiTheme.get_theme().default_font as FontVariation).base_font == UiTheme.INTER_FILE and UiTheme.INTER_FILE.resource_path.ends_with("Inter.ttf"), "Approved dark font is the shared UI default")
	UiTheme.set_dark_mode(false)
	assert_fn.call(Licences.text().contains("The Inter Project Authors") and Licences.text().contains("The Plus Jakarta Sans Project Authors") and Licences.text().contains("The Space Grotesk Project Authors"), "Both premium fonts and the bundled legacy font are licensed in game credits")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	# The 1280x720 canvas stretch must not make all three sizes identical.
	for resolution: Vector2 in [Vector2(1280, 720), Vector2(1366, 768), Vector2(1920, 1080), Vector2(2560, 1440)]:
		var fit: float = minf(resolution.x / 1280.0, resolution.y / 720.0)
		var small: float = fit * GameSettings.interface_content_scale(resolution, 75)
		var medium: float = fit * GameSettings.interface_content_scale(resolution, 100)
		var big: float = fit * GameSettings.interface_content_scale(resolution, 125)
		assert_fn.call(small < medium and medium < big and big <= fit, "Access: distinct sizes fit " + str(resolution))
		assert_fn.call(small <= 0.75 and medium <= 1.0 and big <= 1.25, "Access: physical size is not inflated by canvas stretch at " + str(resolution))
	for percent: int in [75, 150]:
		s.ui_scale_percent = percent
		s.save_to_file(path)
		back.load_from_file(path)
		assert_fn.call(back.ui_scale_percent == percent, "Access: Small and legacy Largest persist (" + str(percent) + ")")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var existed: bool = FileAccess.file_exists(GameSettings.DEFAULT_PATH)
	var original: PackedByteArray = FileAccess.get_file_as_bytes(GameSettings.DEFAULT_PATH) if existed else PackedByteArray()
	var menu: MainMenu = MainMenu.new()
	menu.setup(plain)
	menu._open("settings")
	assert_fn.call(menu._settings_section == "Interface", "Access: Settings opens on the Interface size page")
	for section: String in MainMenu.SETTINGS_SECTIONS:
		var tab: Button = menu._settings_buttons[section]
		tab.pressed.emit()
		var only_selected: bool = true
		for other: String in MainMenu.SETTINGS_SECTIONS:
			only_selected = only_selected and (menu._settings_pages[other] as Control).visible == (other == section)
			only_selected = only_selected and (menu._settings_buttons[other] as Button).button_pressed == (other == section)
		assert_fn.call(only_selected and tab.focus_mode == Control.FOCUS_ALL, "Access: " + section + " opens exclusively from its keyboard-accessible sidebar button")
	menu._settings_buttons["Interface"].pressed.emit()
	for choice: String in ["Small", "Medium", "Big"]:
		var button: Button = menu.find_child("InterfaceSize" + choice, true, false) as Button
		assert_fn.call(button != null, "Access: settings offers " + choice)
		if button != null:
			button.pressed.emit()
			assert_fn.call(plain.ui_scale_percent == {"Small": 75, "Medium": 100, "Big": 125}[choice], "Access: applying " + choice + " updates the setting")
	back.load_from_file()
	assert_fn.call(back.ui_scale_percent == 125, "Access: settings selection is persisted")
	menu.free()
	if existed:
		var restore: FileAccess = FileAccess.open(GameSettings.DEFAULT_PATH, FileAccess.WRITE)
		restore.store_buffer(original)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.DEFAULT_PATH))
