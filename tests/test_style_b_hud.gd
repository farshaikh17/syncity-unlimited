extends RefCounted
## Style B stays legible and selectable in both saved appearance modes.


static func run(check: Callable) -> void:
	var was_dark: float = UiTheme.dark_blend
	var was_frosted: bool = UiTheme.frosted_enabled
	UiTheme.set_frosted_panels(true)
	for blend: float in [0.0, 0.5, 1.0] as Array[float]:
		UiTheme.set_dark_blend(blend)
		var dock: StyleBoxFlat = UiTheme.dock_box()
		check.call(dock.bg_color.srgb_to_linear().get_luminance() < 0.1 and dock.bg_color.a < 1.0, "HUD is dark and translucent at blend %.1f" % blend)
		check.call(UiTheme.TEXT.srgb_to_linear().get_luminance() > 0.7, "HUD labels are bright at blend %.1f" % blend)
		var active: StyleBoxFlat = UiTheme.hud_selection()
		check.call(active.border_width_left == 2 and active.border_color.r > active.border_color.g and active.border_color.g > active.border_color.b, "Active HUD control has an amber outline")
		check.call(active.bg_color.a > 0.0 and active.bg_color.a < 0.5, "Active HUD control keeps a translucent fill")
		var map: CityMap = CityMap.new()
		map._build_ui()
		map.toggle_map()
		var map_style: StyleBoxFlat = map._map_btn.get_theme_stylebox("pressed") as StyleBoxFlat
		check.call(map.is_map_open() and map_style.border_color == UiTheme.PICKED, "Open map button is amber")
		check.call((map._map_btn.get_child(0).get_child(1) as Label).text == "Map", "Map has a visible text label")
		map.free()
		var toolbar: BottomToolbar = BottomToolbar.new()
		toolbar._build_ui()
		toolbar.open_category("select")
		var selected: Button = toolbar._category_buttons[BottomToolbar.group_of_category("select")] as Button
		check.call(selected.button_pressed and (selected.get_theme_stylebox("pressed") as StyleBoxFlat).border_color == UiTheme.PICKED, "Selected toolbar group uses amber even while pressed")
		for btn: Button in toolbar._category_buttons.values():
			check.call(not (btn.get_child(0).get_child(1) as Label).text.is_empty(), "Each toolbar group retains a text label")
		toolbar.free()
	UiTheme.set_dark_blend(was_dark)
	UiTheme.set_frosted_panels(was_frosted)
