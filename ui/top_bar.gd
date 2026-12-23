class_name TopBar
extends CanvasLayer
## Top bar: city name, date, money, population, what the city wants next, speed, and short warnings.

signal speed_selected(speed_level: int)
signal budget_toggled()
signal graphs_toggled()
signal demand_toggled()
signal world_toggled()
signal menu_requested()

## Warnings and short messages in the middle, under the bar.
var banners: VBoxContainer
var _sim_world: SimWorld
var _funds_label: Label
var _pop_label: Label
var _milestone_label: Label
var _date_label: Label
var _power_warning_panel: PanelContainer
var _power_warning_label: Label
var _status_panel: PanelContainer
var _status_label: Label
var _status_timer: float = 0.0
var _bar_r: DemandBar
var _bar_c: DemandBar
var _bar_i: DemandBar
var _city_label: Label
var _net_label: Label
var _year_label: Label
var _goal_bar: ProgressBar
var _weather_label: Label
var _alarm_panel: PanelContainer
var _alarm_label: Label
var _power_dirty: bool = true
var _speed: int = 1
var _resume_speed: int = 1
var _speed_buttons: Array[Button] = []


func setup(p_world: SimWorld) -> void:
	_sim_world = p_world
	_power_dirty = true
	_build_ui()
	if not _sim_world.tick_passed.is_connected(_on_world_updated):
		_sim_world.tick_passed.connect(_on_world_updated)
	if not _sim_world.month_passed.is_connected(_on_month_passed):
		_sim_world.month_passed.connect(_on_month_passed)
	if not _sim_world.zones_changed.is_connected(_on_zones_changed):
		_sim_world.zones_changed.connect(_on_zones_changed)
	if not _sim_world.utilities_changed.is_connected(_on_simple_refresh):
		_sim_world.utilities_changed.connect(_on_simple_refresh)
	if not _sim_world.action_failed.is_connected(_on_action_failed):
		_sim_world.action_failed.connect(_on_action_failed)
	refresh()


func _process(delta: float) -> void:
	if _status_timer > 0.0:
		_status_timer = maxf(0.0, _status_timer - delta)
		if _status_timer <= 0.0 and _status_panel != null:
			_status_panel.visible = false


func get_milestone_text() -> String:
	return _milestone_label.text if _milestone_label != null else ""


func get_power_warning_text() -> String:
	return _power_warning_label.text if (_power_warning_panel != null and _power_warning_panel.visible) else ""


func get_status_message() -> String:
	return _status_label.text if (_status_panel != null and _status_panel.visible) else ""


func _on_world_updated(_t: int) -> void:
	refresh()


func _on_month_passed(_m: int, _t: int) -> void:
	refresh()


func _on_zones_changed(_r: Rect2i) -> void:
	_power_dirty = true
	refresh()


func _on_simple_refresh() -> void:
	_power_dirty = true
	refresh()


func _on_action_failed(reason: String) -> void:
	_show_line(reason, UiTheme.WARN)


## A short line under the bar: amber when something can't be done, white when it is only news.
func _show_line(reason: String, color: Color) -> void:
	if _status_label == null or _status_panel == null:
		return
	_status_label.text = reason
	_status_label.add_theme_color_override("font_color", color)
	_status_panel.visible = true
	_status_timer = 4.0


func refresh() -> void:
	if _sim_world == null or _funds_label == null:
		return
	var net: int = _sim_world.budget.last_net
	_set_metric(_city_label, _sim_world.city_name)
	_set_metric(_funds_label, _compact_money(_sim_world.funds), UiTheme.money(_sim_world.funds))
	_funds_label.add_theme_color_override("font_color", UiTheme.BAD if _sim_world.funds < 0 else UiTheme.TEXT)
	_set_metric(_net_label, "%s%s / mo" % ["+" if net >= 0 else "", _compact_money(net)], "%s%s a month" % ["+" if net >= 0 else "", UiTheme.money(net)])
	_net_label.add_theme_color_override("font_color", UiTheme.GOOD if net >= 0 else UiTheme.BAD)
	var people: int = _sim_world.demand_model.pop_total
	_set_metric(_pop_label, "Population " + UiTheme.number(people))
	var next_m: Dictionary = _sim_world.milestones.next_milestone(people)
	if next_m.is_empty():
		_milestone_label.text = "%s (Max)" % _sim_world.milestones.current_name
		_goal_bar.value = 1.0
	else:
		_milestone_label.text = "Next: %s at %d" % [str(next_m.get("name", "")), int(next_m.get("population", 0))]
		_goal_bar.value = float(people) / maxf(1.0, float(next_m.get("population", 1)))
	_milestone_label.tooltip_text = _milestone_label.text
	var date: PackedStringArray = UiTheme.date_text(_sim_world.month_count).split(", ")
	_set_metric(_date_label, "%d %s" % [(_sim_world.tick_count % _sim_world.ticks_per_month) + 1, date[0]])
	_set_metric(_year_label, date[1])
	_bar_r.set_demand(_sim_world.demand_model.bar_r)
	_bar_c.set_demand(_sim_world.demand_model.bar_c)
	_bar_i.set_demand(_sim_world.demand_model.bar_i)
	if _power_dirty:
		_refresh_power_warning()


## Counting unpowered land reads the whole map, so it only happens when zones or the network changed.
func _refresh_power_warning() -> void:
	_power_dirty = false
	var unpowered: int = _sim_world.count_unpowered_zoned_tiles()
	_power_warning_panel.visible = unpowered > 0
	if unpowered > 0:
		_power_warning_label.text = "No power on %d zoned tiles. Put a power plant beside a road that reaches them." % unpowered


func _build_ui() -> void:
	if _funds_label != null:
		return
	var panel: PanelContainer = PanelContainer.new()
	panel.theme = UiTheme.get_theme()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.offset_left = 8.0
	panel.offset_right = -8.0
	panel.offset_top = 4.0
	panel.offset_bottom = UiTheme.TOP_HEIGHT
	var glass: StyleBoxFlat = UiTheme.dock_box()
	glass.content_margin_top = 0.0
	glass.content_margin_bottom = 0.0
	panel.add_theme_stylebox_override("panel", glass)
	add_child(panel)
	var side_room: MarginContainer = MarginContainer.new()
	side_room.add_theme_constant_override("margin_left", 6)
	side_room.add_theme_constant_override("margin_right", 4)
	panel.add_child(side_room)
	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	side_room.add_child(hbox)

	_build_name(hbox)
	_divider(hbox)
	_date_label = UiTheme.label("", 16)
	_year_label = UiTheme.label("", 11, UiTheme.MUTED)
	_stack(hbox, _date_label, _year_label, 62)
	_build_speeds(hbox)
	_divider(hbox)
	_funds_label = UiTheme.label("", 16)
	_net_label = UiTheme.label("", 11)
	_stack(hbox, _funds_label, _net_label, 126).tooltip_text = "Money you have, and how it changes every month"
	_divider(hbox)
	_milestone_label = UiTheme.label("", 11, UiTheme.MUTED)
	_goal_bar = ProgressBar.new()
	_goal_bar.max_value = 1.0
	_goal_bar.step = 0.001
	_goal_bar.show_percentage = false
	_goal_bar.custom_minimum_size = Vector2(0, 3)
	_goal_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_bar.add_theme_stylebox_override("background", UiTheme.box(UiTheme.HAIRLINE, 1, 0))
	_goal_bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.TEXT, 1, 0))
	var goal: VBoxContainer = _stack(hbox, _milestone_label, _goal_bar, 168)
	goal.add_theme_constant_override("separation", 3)
	goal.tooltip_text = "New buildings open as the city grows"

	_divider(hbox)
	_build_demand(hbox)
	_weather_label = UiTheme.label("", 13, UiTheme.MUTED)
	_bound_label(_weather_label)
	_weather_label.custom_minimum_size.x = 88.0
	_weather_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weather_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hbox.add_child(_weather_label)

	_divider(hbox)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 2)
	hbox.add_child(buttons)
	for entry: Array in [
		["graphs", "Graphs", func() -> void: graphs_toggled.emit(), "How the city is changing (G)"],
		["hall", "City Hall", func() -> void: budget_toggled.emit(), "Taxes, spending, loans and rules (B)"],
		["world", "World", func() -> void: world_toggled.emit(), "Land, districts, weather, disasters, scenarios and the region map"],
		["menu", "Menu", func() -> void: menu_requested.emit(), "Save, load, settings (Esc)"],
	] as Array[Array]:
		var b: Button = UiTheme.icon_button(str(entry[0]), str(entry[1]), entry[2] as Callable, str(entry[3]), true)
		UiTheme.flat(b)
		b.custom_minimum_size = Vector2(50, 34)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buttons.add_child(b)

	var banner_stack: VBoxContainer = VBoxContainer.new()
	banners = banner_stack
	banner_stack.theme = UiTheme.get_theme()
	banner_stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner_stack.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_stack.offset_top = UiTheme.WINDOW_TOP
	banner_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner_stack)
	_alarm_label = UiTheme.label("", 15, UiTheme.BAD)
	_alarm_panel = _banner(banner_stack, _alarm_label)
	_power_warning_label = UiTheme.label("", 14, UiTheme.BAD)
	_power_warning_panel = _banner(banner_stack, _power_warning_label)
	_status_label = UiTheme.label("", 15, UiTheme.WARN)
	_status_panel = _banner(banner_stack, _status_label)


func _stack(parent: Control, top: Control, bottom: Control, min_width: int) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", -2)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size = Vector2(min_width, 0)
	for control: Control in [top, bottom] as Array[Control]:
		if control is Label:
			_bound_label(control as Label)
		box.add_child(control)
	parent.add_child(box)
	return box


## Give the city information stable widths; changing simulation values must not move buttons.
func _bound_label(label: Label) -> void:
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_PASS


func _set_metric(label: Label, shown: String, full: String = "") -> void:
	label.text = shown
	label.tooltip_text = shown if full.is_empty() else full


## Keep ordinary balances exact and exceptionally large ones readable at a glance.
static func _compact_money(amount: int) -> String:
	var magnitude: float = absf(float(amount))
	if magnitude < 100000000.0:
		return UiTheme.money(amount)
	for unit: Array in [[1e12, "T"], [1e9, "B"], [1e6, "M"]] as Array[Array]:
		if magnitude >= float(unit[0]):
			return "%s$%.1f%s" % ["-" if amount < 0 else "", magnitude / float(unit[0]), str(unit[1])]
	return UiTheme.money(amount)


func _divider(parent: Control) -> void:
	var line: VSeparator = VSeparator.new()
	line.custom_minimum_size = Vector2(1, 22)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _banner(parent: Control, content: Label) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.visible = false
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(content)
	parent.add_child(panel)
	return panel


func _build_demand(parent: Control) -> void:
	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	box.tooltip_text = "What the city wants: homes, shops and industry. Above the line means build more, below means too much. Click for details (N)"
	box.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			demand_toggled.emit())
	parent.add_child(box)
	_bar_r = _make_demand_bar(box, "homes", UiTheme.RESIDENTIAL)
	_bar_c = _make_demand_bar(box, "shops", UiTheme.COMMERCIAL)
	_bar_i = _make_demand_bar(box, "industry", UiTheme.INDUSTRIAL)


func _make_demand_bar(parent: Control, icon_id: String, tint: Color) -> DemandBar:
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(col)
	var bar: DemandBar = DemandBar.new()
	bar.tint = tint
	bar.custom_minimum_size = Vector2(12, 24)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bar)
	col.add_child(ToolIcon.create(icon_id, 13.0, tint))
	return bar


## The name of the city and how many people live there.
func _build_name(parent: Control) -> void:
	_city_label = UiTheme.label("", 16)
	_pop_label = UiTheme.label("", 11, UiTheme.MUTED)
	_stack(parent, _city_label, _pop_label, 138).tooltip_text = "Your city, and how many people live here"


func _build_speeds(parent: Control) -> void:
	var speeds: HBoxContainer = HBoxContainer.new()
	speeds.add_theme_constant_override("separation", 1)
	speeds.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(speeds)
	var words: Array[String] = ["||", "1x", "2x", "4x"]
	for i: int in range(words.size()):
		var spd: int = i
		var btn: Button = UiTheme.icon_button("pause" if i == 0 else "play%d" % i, words[i], func() -> void: select_speed(spd), "Pause (Space)" if i == 0 else "Speed %s ( , and . )" % words[i])
		btn.toggle_mode = true
		UiTheme.flat(btn)
		btn.custom_minimum_size = Vector2(30, 28)
		speeds.add_child(btn)
		_speed_buttons.append(btn)
	_paint_speeds()


func _paint_speeds() -> void:
	for i: int in range(_speed_buttons.size()):
		_speed_buttons[i].set_pressed_no_signal(i == _speed)
		(_speed_buttons[i].get_child(0) as ToolIcon).set_tint(UiTheme.ON_PICKED if i == _speed else UiTheme.TEXT)


## The weather is a quiet line in the bar. A disaster, or the warning for one, is a red message over the city.
func set_weather(text: String, alarm: String) -> void:
	_set_metric(_weather_label, text)
	_alarm_label.text = alarm
	_alarm_panel.visible = not alarm.is_empty()


func show_status(text: String) -> void:
	_show_line(text, UiTheme.TEXT)


func get_speed() -> int:
	return _speed


func select_speed(spd: int) -> void:
	if spd > 0:
		_resume_speed = spd
	_speed = clampi(spd, 0, _speed_buttons.size() - 1)
	_paint_speeds()
	speed_selected.emit(_speed)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or not visible:
		return
	match key.keycode:
		KEY_SPACE:
			select_speed(_resume_speed if _speed == 0 else 0)
		KEY_COMMA:
			select_speed(maxi(1, _speed - 1))
		KEY_PERIOD:
			select_speed(mini(3, _speed + 1))
		KEY_B:
			budget_toggled.emit()
		KEY_G:
			graphs_toggled.emit()
		KEY_N:
			demand_toggled.emit()


## A bar that grows up from the middle when more is wanted, and down when there is too much.
class DemandBar extends Control:
	var tint: Color = Color.WHITE
	var _value: float = 0.0

	func set_demand(value: float) -> void:
		if not is_equal_approx(value, _value):
			_value = value
			queue_redraw()

	func get_demand() -> float:
		return _value

	func _draw() -> void:
		var mid: float = size.y * 0.5
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.HAIRLINE)
		var h: float = mid * clampf(absf(_value), 0.0, 1.0)
		draw_rect(Rect2(0, mid - h if _value >= 0.0 else mid, size.x, h), tint if _value >= 0.0 else tint.darkened(0.45))
		draw_line(Vector2(-2, mid), Vector2(size.x + 2.0, mid), UiTheme.MUTED, 1.0)
