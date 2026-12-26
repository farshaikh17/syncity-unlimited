class_name InspectionStyle
extends RefCounted
## Shared sizing, heading and keyboard controls for the inspection windows.


static func panel(width: float, above_dock: bool = false) -> PanelContainer:
	var window := PanelContainer.new()
	window.theme = UiTheme.get_theme()
	window.custom_minimum_size.x = width
	window.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT if above_dock else Control.PRESET_TOP_RIGHT)
	window.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	window.grow_vertical = Control.GROW_DIRECTION_BEGIN if above_dock else Control.GROW_DIRECTION_END
	window.offset_right = -UiTheme.SCREEN_EDGE
	if above_dock:
		window.offset_bottom = -128.0
	else:
		window.offset_top = UiTheme.WINDOW_TOP
	return window


static func heading(parent: VBoxContainer, title: Label, close: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(title)
	var button: Button = UiTheme.close_button(close)
	button.custom_minimum_size = Vector2(44, 44)
	UiTheme.enable_keyboard(button)
	var icon: ToolIcon = button.get_child(0) as ToolIcon
	button.ready.connect(func() -> void:
		var tint: Callable = func() -> void: icon.set_tint(UiTheme.TEXT)
		UiTheme.add_listener(tint)
		button.tree_exiting.connect(UiTheme.remove_listener.bind(tint), CONNECT_ONE_SHOT))
	row.add_child(button)


static func label(words: String, size: int = 14) -> Label:
	var text: Label = UiTheme.label(words, size)
	text.remove_theme_color_override("font_color")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return text


static func action(words: String, callback: Callable, tip: String = "") -> Button:
	var button: Button = UiTheme.button(words, callback, tip)
	button.custom_minimum_size = Vector2(44, 44)
	UiTheme.enable_keyboard(button)
	return button
