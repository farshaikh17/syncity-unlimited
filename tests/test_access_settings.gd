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
	assert_fn.call(UiTheme.get_theme().default_font == UiTheme.FONT_FILE and UiTheme.FONT_FILE.resource_path.ends_with("SpaceGrotesk-Regular.ttf"), "Approved font is the shared UI default")
	assert_fn.call(Licences.text().contains("The Space Grotesk Project Authors"), "Approved font licence is included in game credits")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
