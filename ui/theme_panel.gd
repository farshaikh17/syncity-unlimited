class_name ThemePanel
extends RefCounted
## The "Look" tab: choose how the whole city looks (Indian, American, European, glass, futuristic, one colour, or a mix).
## A district can have its own look in the Districts tab. Changing the look repaints buildings and nothing else.


static func fill(box: VBoxContainer, world: SimWorld, on_change: Callable) -> void:
	var wide: WideWorld = world.wide
	var intro: Label = UiTheme.label("How should the city look? This only changes the buildings' style: people, jobs and money stay the same.", UiTheme.FONT_BODY, UiTheme.MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(380, 0)
	box.add_child(intro)
	var ids: Array[String] = [CityThemes.CLASSIC]
	ids.append_array(CityThemes.ORDER)
	for extra_v: Variant in CityThemes.defs().keys():
		if not ids.has(str(extra_v)):
			ids.append(str(extra_v))
	ids.append(CityThemes.MIXED)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	for id: String in ids:
		var b: Button = UiTheme.button(CityThemes.theme_name(id), func() -> void:
			wide.set_city_theme(world, id, wide.theme_mix if id == CityThemes.MIXED else {}, wide.mono_colour)
			on_change.call())
		b.toggle_mode = true
		b.button_pressed = wide.city_theme == id
		b.custom_minimum_size = Vector2(180, 34)
		b.tooltip_text = CityThemes.theme_text(id)
		grid.add_child(b)
	var desc: Label = UiTheme.label(CityThemes.theme_text(wide.city_theme), UiTheme.FONT_SMALL, UiTheme.TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(380, 0)
	box.add_child(desc)
	if wide.city_theme == "mono":
		_colour_row(box, world, on_change)
	if wide.city_theme == CityThemes.MIXED:
		_mix_rows(box, world, on_change)


static func _colour_row(box: VBoxContainer, world: SimWorld, on_change: Callable) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_child(UiTheme.label("Colour  ", UiTheme.FONT_BODY))
	var picker: ColorPickerButton = ColorPickerButton.new()
	picker.custom_minimum_size = Vector2(120, 30)
	picker.edit_alpha = false
	picker.color = Color(CityThemes.colour_of("mono#" + (world.wide.mono_colour if not world.wide.mono_colour.is_empty() else CityThemes.mono_default().trim_prefix("#"))))
	picker.popup_closed.connect(func() -> void:
		world.wide.set_city_theme(world, "mono", {}, picker.color.to_html(false))
		on_change.call())
	row.add_child(picker)
	box.add_child(row)


static func _mix_rows(box: VBoxContainer, world: SimWorld, on_change: Callable) -> void:
	var wide: WideWorld = world.wide
	if wide.theme_mix.is_empty():
		for id: String in ["indian", "american", "european", "east_asian", "middle_eastern", "latin_american", "african", "glass", "future"]:
			wide.theme_mix[id] = 1.0 if id != "future" else 0.0
	var hint: Label = UiTheme.label("How much of each look. Buildings are given a look when they are built or when you press Apply.", UiTheme.FONT_SMALL, UiTheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(380, 0)
	box.add_child(hint)
	for id: String in ["indian", "american", "european", "east_asian", "middle_eastern", "latin_american", "african", "glass", "future"]:
		var row: HBoxContainer = HBoxContainer.new()
		var name_l: Label = UiTheme.label(CityThemes.theme_name(id), UiTheme.FONT_BODY)
		name_l.custom_minimum_size = Vector2(110, 0)
		row.add_child(name_l)
		var s: HSlider = HSlider.new()
		s.min_value = 0
		s.max_value = 10
		s.step = 1
		s.value = float(wide.theme_mix.get(id, 0.0))
		s.custom_minimum_size = Vector2(200, 20)
		s.value_changed.connect(func(v: float) -> void: wide.theme_mix[id] = v)
		row.add_child(s)
		box.add_child(row)
	box.add_child(UiTheme.button("Apply", func() -> void:
		wide.set_city_theme(world, CityThemes.MIXED, wide.theme_mix, wide.mono_colour)
		on_change.call()))
