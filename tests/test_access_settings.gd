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
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
