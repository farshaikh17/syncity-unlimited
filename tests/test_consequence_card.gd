class_name TestConsequenceCard
extends RefCounted

static func run(assert_fn: Callable) -> void:
	var card = ConsequenceCard.new()
	assert_fn.call(card != null, "ConsequenceCard can be instantiated")
	var was_dark: bool = UiTheme.is_dark
	for dark: bool in [true, false]:
		UiTheme.set_dark_mode(dark)
		card._paint()
		var panel: StyleBoxFlat = card.theme.get_stylebox("panel", "AcceptDialog") as StyleBoxFlat
		assert_fn.call(panel.bg_color == WheelStyle.ground() and panel.corner_radius_top_left == WheelStyle.CORNER_SMALL and panel.corner_radius_top_right == WheelStyle.CORNER_BIG, "Build confirm uses shared leaf surface in both palettes")
		assert_fn.call(card.get_ok_button().get_theme_color("font_color") == WheelStyle.on_accent() and card.get_cancel_button().get_theme_color("font_color") == WheelStyle.ink(), "Build and Cancel use appropriate palette text")
		assert_fn.call(card.get_ok_button().custom_minimum_size.y >= 42 and card.get_cancel_button().focus_mode == Control.FOCUS_ALL, "Confirmation has large buttons and keyboard navigation")
	UiTheme.set_dark_mode(was_dark)
	card.free()
