class_name WheelTopLine
extends Control
## The top of the screen in the wheel look: city, money and people on the left; date, three speed
## buttons, advisers, graphs and the menu on the right. Everything else the old bar showed is in
## the menu. It reads the old TopBar, which still holds the numbers and does the work.

signal menu_changed()

var _bar: TopBar
var _extras: Dictionary = {} # name -> Callable, added to the menu
var _tips: Callable
var _tip_count: Callable
var _city: Label
var _funds: Label
var _net: Label
var _people: Label
var _rating: Label
var _date: Label
var _badge: Label
var _pause: Button
var _play: Button
var _fast: Button
var _menu_button: Button
var _veil: Control
var _menu: PanelContainer
var _icons: Array[Button] = []
var _row: HBoxContainer


func setup(bar: TopBar, tips: Callable, tip_count: Callable, extras: Dictionary) -> void:
	_bar = bar
	_tips = tips
	_tip_count = tip_count
	_extras = extras
	if _city == null:
		_build_ui()
		UiTheme.add_listener(_paint)
	close_menu()
	_paint()


func menu_open() -> bool:
	return _menu != null and _menu.visible


func close_menu() -> void:
	if _menu != null:
		var was_open: bool = _menu.visible
		_menu.visible = false
		_veil.visible = false
		if was_open:
			menu_changed.emit()


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row = HBoxContainer.new()
	_row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_row.offset_left = 22.0
	_row.offset_right = -14.0
	_row.offset_top = 4.0
	_row.offset_bottom = 46.0
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 6)
	add_child(_row)
	_city = _words(22)
	_gap(20.0)
	_funds = _words(22)
	_net = _words(14)
	_gap(20.0)
	var people_icon: ToolIcon = ToolIcon.create("people", 18.0, WheelStyle.ink())
	people_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(people_icon)
	_people = _words(22)
	_rating = _words(14)
	var stretch: Control = Control.new()
	stretch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stretch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(stretch)
	_date = _words(20)
	_gap(12.0)
	_pause = _icon("pause", "Pause", func() -> void: _bar.select_speed(0))
	_play = _icon("play1", "Play", func() -> void: _bar.select_speed(1))
	_fast = _icon("play2", "Faster (press again for fastest)", func() -> void: _bar.select_speed(3 if _bar.get_speed() == 2 else 2))
	_gap(10.0)
	var advice: Button = _icon("bulb", "Advisers", func() -> void: _tips.call())
	_badge = WheelStyle.label("", 11, WheelStyle.on_accent(), false, true)
	_badge.add_theme_stylebox_override("normal", WheelStyle.box(WheelStyle.accent(), 8, 2.0))
	_badge.position = Vector2(22, 0)
	advice.add_child(_badge)
	_icon("graphs", "Graphs", func() -> void: _bar.graphs_toggled.emit())
	_menu_button = _icon("menu", "Menu", _toggle_menu)
	_veil = Control.new()
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.gui_input.connect(func(event: InputEvent) -> void:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click != null and click.pressed:
			close_menu())
	_veil.visible = false # only there while the menu is open; showing, it would stop every click on the map
	add_child(_veil)


func _words(size: int) -> Label:
	var l: Label = WheelStyle.label("", size, WheelStyle.ink(), true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(l)
	return l


func _gap(wide: float) -> void:
	var space: Control = Control.new()
	space.custom_minimum_size.x = wide
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(space)


func _icon(icon_id: String, name_text: String, action: Callable) -> Button:
	var b: Button = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(42, 42)
	b.tooltip_text = name_text
	b.set_meta("label", name_text)
	b.set_meta("icon", icon_id)
	var icon: ToolIcon = ToolIcon.create(icon_id, 22.0, WheelStyle.ink())
	icon.name = "Icon"
	icon.position = Vector2(10, 10)
	icon.size = Vector2(22, 22)
	b.add_child(icon)
	b.pressed.connect(action)
	_row.add_child(b)
	_icons.append(b)
	return b


func _paint() -> void:
	if _city == null:
		return
	for l: Label in [_city, _funds, _people, _date]:
		l.add_theme_color_override("font_color", WheelStyle.ink())
	_rating.add_theme_color_override("font_color", WheelStyle.dim())
	_badge.add_theme_color_override("font_color", WheelStyle.on_accent())
	_badge.add_theme_stylebox_override("normal", WheelStyle.box(WheelStyle.accent(), 8, 2.0))
	for b: Button in _icons:
		for state: String in ["normal", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		b.add_theme_stylebox_override("hover", WheelStyle.box(WheelStyle.wash(0.14), 21, 0.0))
	if menu_open():
		_open_menu()


func _process(_delta: float) -> void:
	if _city == null or _bar == null or _bar._sim_world == null or not is_visible_in_tree():
		return
	var world: SimWorld = _bar._sim_world
	var net: int = world.budget.last_net
	_city.text = world.city_name
	_funds.text = UiTheme.money(world.funds)
	_funds.add_theme_color_override("font_color", UiTheme.BAD if world.funds < 0 else WheelStyle.ink())
	_net.text = "%s%s" % ["+" if net >= 0 else "", UiTheme.money(net)]
	_net.add_theme_color_override("font_color", UiTheme.GOOD if net >= 0 else UiTheme.BAD)
	_people.text = UiTheme.number(world.demand_model.pop_total)
	_rating.text = "%d%%" % roundi(world.civics.rating)
	_date.text = "%s · %s" % [_bar._date_label.text, _bar._year_label.text]
	var speed: int = _bar.get_speed()
	for pair: Array in [[_pause, speed == 0], [_play, speed == 1], [_fast, speed >= 2]]:
		(pair[0].get_node("Icon") as ToolIcon).set_tint(WheelStyle.accent() if pair[1] else WheelStyle.ink())
	var fast_icon: ToolIcon = _fast.get_node("Icon") as ToolIcon
	var wanted: String = "play3" if speed == 3 else "play2"
	if fast_icon.icon_id != wanted:
		fast_icon.icon_id = wanted
		fast_icon.queue_redraw()
	var tips: int = int(_tip_count.call())
	_badge.visible = tips > 0
	_badge.text = " %d " % tips


func _toggle_menu() -> void:
	if menu_open():
		close_menu()
	else:
		_open_menu()


## Big plain buttons for everything that is not on the top line.
func _open_menu() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.queue_free()
	_menu = WheelStyle.panel(12.0)
	(_menu.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = WheelStyle.ground(1.0)
	_menu.anchor_left = 1.0
	_menu.anchor_right = 1.0
	_menu.offset_left = -14.0
	_menu.offset_right = -14.0
	_menu.offset_top = 52.0
	_menu.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(_menu)
	menu_changed.emit()
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_menu.add_child(column)
	var choices: Array = [
		["City Hall", func() -> void: _bar.budget_toggled.emit()],
		["Needs & demand", func() -> void: _bar.demand_toggled.emit()],
		["World", func() -> void: _bar.world_toggled.emit()],
	]
	for key: String in _extras:
		choices.append([key, _extras[key]])
	choices.append_array([
		["Settings", func() -> void: _bar.settings_requested.emit()],
		["Save, load & more", func() -> void: _bar.menu_requested.emit()],
		["Region map", func() -> void: _bar.region_requested.emit()],
	])
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	for choice: Array in choices:
		var b: Button = WheelStyle.button(str(choice[0]), "quiet", 16)
		b.set_meta("label", str(choice[0]))
		b.custom_minimum_size = Vector2(170, 44)
		var action: Callable = choice[1] as Callable
		b.pressed.connect(func() -> void:
			close_menu()
			action.call())
		grid.add_child(b)
	var weather: String = _bar._weather_label.text
	if not weather.is_empty():
		column.add_child(WheelStyle.label(weather, 13, WheelStyle.dim()))
	column.add_child(WheelStyle.label(_bar.get_milestone_text(), 13, WheelStyle.dim()))
	_veil.visible = true
	move_child(_veil, get_child_count() - 2)
