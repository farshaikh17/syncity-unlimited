extends RefCounted


static func run(check: Callable) -> void:
	var previous: float = UiTheme.dark_blend
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for dark: bool in [false, true]:
		UiTheme.set_dark_mode(dark)
		var cheat := CheatPanel.new()
		tree.root.add_child(cheat)
		cheat.setup(SimWorld.new(42, 16, 16), null, null)
		var checkbox: CheckBox = cheat._checks["unlimited_money"]
		checkbox.set_pressed_no_signal(true)
		var ink: Color = checkbox.get_theme_color("font_color")
		var hover: Color = checkbox.get_theme_color("font_hover_pressed_color")
		var focus: Color = checkbox.get_theme_color("font_focus_color")
		var surface: Color = UiTheme.WINDOW_BG
		var contrast: float = (maxf(hover.get_luminance(), surface.get_luminance()) + 0.05) / (minf(hover.get_luminance(), surface.get_luminance()) + 0.05)
		check.call(hover == ink and focus == ink and contrast >= 4.5, "Checked cheat text stays readable in %s mode (%.2f:1)" % ["dark" if dark else "light", contrast])
		cheat.free()
	UiTheme.set_dark_blend(previous)
