extends RefCounted
## Built-in controls may not silently fall back to Godot's default chrome.

static func run(check: Callable) -> void:
	var old_blend: float = UiTheme.dark_blend
	var old_frost: bool = UiTheme.frosted_enabled
	for blend: float in [0.0, 0.5, 1.0] as Array[float]:
		UiTheme.set_dark_blend(blend)
		UiTheme.set_frosted_panels(true)
		var theme: Theme = UiTheme.get_theme()
		for type_name: String in ["PanelContainer", "Panel", "PopupPanel", "PopupMenu"]:
			var skin: StyleBoxFlat = theme.get_stylebox("panel", type_name) as StyleBoxFlat
			check.call(theme.has_stylebox("panel", type_name) and skin != null and skin.bg_color.srgb_to_linear().get_luminance() < 0.1, "%s uses a dark Style B surface" % type_name)
		for type_name: String in ["Button", "OptionButton", "ColorPickerButton"]:
			check.call((theme.get_stylebox("pressed", type_name) as StyleBoxFlat).bg_color == UiTheme.PICKED, "%s uses amber when pressed" % type_name)
		check.call(theme.get_color("selection_color", "LineEdit") == UiTheme.PICKED, "Text selection is amber")
		check.call(theme.get_color("font_selected_color", "LineEdit") == UiTheme.ON_PICKED, "Selected input text is readable on amber")
		check.call((theme.get_stylebox("fill", "ProgressBar") as StyleBoxFlat).bg_color == UiTheme.PICKED, "Generic progress bars use amber")
		check.call(theme.has_icon("grabber", "HSlider") and _same_colour(theme.get_icon("grabber", "HSlider").get_image().get_pixel(7, 7), UiTheme.PICKED), "Slider grabber uses amber")
		var switch: Image = theme.get_icon("checked", "CheckButton").get_image()
		check.call(theme.has_icon("checked_disabled", "CheckButton") and _same_colour(switch.get_pixel(14, 9), UiTheme.PICKED), "On switch has an amber track and a disabled variant")
		check.call(theme.has_icon("checked", "PopupMenu"), "Dropdown and popup check marks are themed")
		check.call(theme.has_stylebox("up_background", "SpinBox") and theme.has_stylebox("down_background", "SpinBox"), "Number stepper buttons use Style B")
	UiTheme.set_dark_blend(old_blend)
	UiTheme.set_frosted_panels(old_frost)


static func _same_colour(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) <= 0.004 and absf(a.g - b.g) <= 0.004 and absf(a.b - b.b) <= 0.004
