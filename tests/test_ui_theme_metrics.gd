extends RefCounted
## The next approved skin can change these shared metrics without rewriting
## individual label and panel constructors. The present skin is unchanged.

static func run(check: Callable) -> void:
	var theme: Theme = UiTheme.get_theme()
	check.call(theme.default_font == UiTheme.FONT and theme.default_font_size == UiTheme.FONT_BODY, "Default UI font and size are the shared body typography")
	var body: Label = UiTheme.label("Body")
	var heading: Label = UiTheme.label("Heading", UiTheme.FONT_HEADING)
	# A theme reaches a control only once it is in the scene.
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.add_child(body)
	root.add_child(heading)
	check.call(body.get_theme_font_size("font_size") == UiTheme.FONT_BODY and body.get_theme_font("font") == UiTheme.FONT, "Body label inherits shared typography")
	check.call(heading.get_theme_font_size("font_size") == UiTheme.FONT_HEADING and heading.get_theme_font("font") == UiTheme.FONT_BOLD, "Heading label uses the shared heading size and weight")
	body.free()
	heading.free()
	var normal: StyleBox = theme.get_stylebox("normal", "Button")
	var window: StyleBox = UiTheme.window_box()
	var floating: StyleBox = UiTheme.dock_box()
	check.call(is_equal_approx(normal.get_content_margin(SIDE_LEFT), float(UiTheme.BUTTON_PADDING)), "Standard button padding follows the shared token")
	check.call(is_equal_approx(window.get_content_margin(SIDE_LEFT), float(UiTheme.WINDOW_PADDING)), "Standard window padding follows the shared token")
	check.call(is_equal_approx(floating.get_content_margin(SIDE_TOP), UiTheme.DOCK_PADDING), "Floating dock padding follows the shared token")
	var close: Button = UiTheme.close_button(func() -> void: pass)
	check.call(close.custom_minimum_size == Vector2.ONE * UiTheme.CLOSE_SIZE, "Close button size follows the shared token")
	close.free()
	var toolbar := BottomToolbar.new()
	toolbar._build_ui()
	toolbar.open_category("select")
	var first: Button = toolbar._category_buttons.values()[0]
	var layout: VBoxContainer = first.get_child(0) as VBoxContainer
	var name_label: Label = layout.get_child(1) as Label
	check.call(layout.get_theme_constant("separation") == UiTheme.SPACE_4 and name_label.get_theme_font_size("font_size") == UiTheme.FONT_CAPTION, "Side menu uses the same spacing and typography tokens")
	check.call(BottomToolbar.CARD_PADDING == UiTheme.SPACE_8 and is_equal_approx(BottomToolbar.CARD_GAP, UiTheme.SPACE_6), "Build card spacing uses shared tokens")
	toolbar.free()
