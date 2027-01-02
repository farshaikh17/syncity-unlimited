class_name WheelBand
extends PanelContainer
## The accent title band of a window (see WheelStyle.title_band and band_header). It repaints itself when dark and
## light change. It listens through a method, so the listener goes away when the band is freed.

var title_label: Label
var close_button: Button


func _init() -> void:
	name = "TitleBand"


func setup(p_title: Label, p_close: Button) -> void:
	title_label = p_title
	close_button = p_close
	paint()
	UiTheme.add_listener(paint)


func _exit_tree() -> void:
	UiTheme.remove_listener(paint)


func paint() -> void:
	var strip: StyleBoxFlat = WheelStyle.box(WheelStyle.accent(), 6, 6.0)
	strip.content_margin_left = 14.0
	strip.corner_radius_top_right = WheelStyle.CORNER_BIG - 6
	add_theme_stylebox_override("panel", strip)
	if is_instance_valid(title_label):
		title_label.add_theme_color_override("font_color", WheelStyle.on_accent())
	if is_instance_valid(close_button) and close_button.get_child_count() > 0:
		(close_button.get_child(0) as ToolIcon).set_tint(WheelStyle.on_accent())
