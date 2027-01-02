extends RefCounted
## The side menu and top bar stay legible and selectable in both saved appearance modes
## (the looks approved on 31 December, docs/UI-PREMIUM.md: light and dark, blue accent).


static func run(check: Callable) -> void:
	var was_dark: float = UiTheme.dark_blend
	var was_frosted: bool = UiTheme.frosted_enabled
	UiTheme.set_frosted_panels(true)
	for blend: float in [0.0, 0.5, 1.0] as Array[float]:
		UiTheme.set_dark_blend(blend)
		var dock: StyleBoxFlat = UiTheme.dock_box()
		check.call(dock.bg_color.a < 1.0, "HUD is translucent at blend %.1f" % blend)
		if blend != 0.5:
			var behind: float = dock.bg_color.srgb_to_linear().get_luminance()
			var ink: float = UiTheme.TEXT.srgb_to_linear().get_luminance()
			check.call(behind < 0.1 and ink > 0.7 if blend > 0.5 else behind > 0.7 and ink < 0.1, "HUD labels stand out from the panel at blend %.1f" % blend)
		var active: StyleBoxFlat = UiTheme.hud_selection()
		check.call(active.border_width_left == 2 and active.border_color == UiTheme.PICKED and active.border_color.b > active.border_color.r, "Active HUD control has a blue outline")
		check.call(active.bg_color.a > 0.0 and active.bg_color.a < 0.5, "Active HUD control keeps a translucent fill")
		var map: CityMap = CityMap.new()
		map._build_ui()
		map.toggle_map()
		var map_style: StyleBoxFlat = map._map_btn.get_theme_stylebox("pressed") as StyleBoxFlat
		check.call(map.is_map_open() and map_style.border_color == UiTheme.PICKED, "Open map button uses the accent")
		check.call((map._map_btn.get_child(0).get_child(1) as Label).text == "Map", "Map has a visible text label")
		map.free()
		var toolbar: BottomToolbar = BottomToolbar.new()
		toolbar._build_ui()
		toolbar.open_category("select")
		var selected: Button = toolbar._category_buttons[BottomToolbar.group_of_category("select")] as Button
		var selected_style: StyleBoxFlat = selected.get_theme_stylebox("pressed") as StyleBoxFlat
		var expected: StyleBoxFlat = UiTheme.premium_button_box("rail", "pressed")
		check.call(selected.button_pressed and selected_style.bg_color == expected.bg_color and selected_style.border_color == expected.border_color, "Selected toolbar uses the approved active rail surface")
		check.call((selected.get_node("ActiveMarker") as ColorRect).visible == UiTheme.is_dark, "Dark selection uses its left accent marker")
		for btn: Button in toolbar._category_buttons.values():
			check.call(not (btn.get_child(0).get_child(1) as Label).text.is_empty(), "Each toolbar group retains a text label")
		toolbar.free()
	UiTheme.set_dark_blend(was_dark)
	UiTheme.set_frosted_panels(was_frosted)
