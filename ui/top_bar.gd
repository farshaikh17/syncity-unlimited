class_name TopBar
extends CanvasLayer
## Top bar: city name, date, money, population, what the city wants next, speed, and short warnings.

signal speed_selected(speed_level: int)
signal budget_toggled()
signal graphs_toggled()
signal demand_toggled()
signal menu_requested()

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
	if _status_label == null or _status_panel == null:
		return
	_status_label.text = reason
	_status_panel.visible = true
	_status_timer = 4.0


func refresh() -> void:
	if _sim_world == null or _funds_label == null:
		return
	var net: int = _sim_world.budget.last_net
	_city_label.text = _sim_world.city_name
	_funds_label.text = UiTheme.money(_sim_world.funds)
	_funds_label.add_theme_color_override("font_color", UiTheme.BAD if _sim_world.funds < 0 else UiTheme.TEXT)
	_net_label.text = "%s%s/mo" % ["+" if net >= 0 else "", UiTheme.money(net)]
	_net_label.add_theme_color_override("font_color", UiTheme.GOOD if net >= 0 else UiTheme.BAD)
	_pop_label.text = UiTheme.number(_sim_world.demand_model.pop_total)
	var next_m: Dictionary = _sim_world.milestones.next_milestone(_sim_world.demand_model.pop_total)
	if next_m.is_empty():
		_milestone_label.text = "%s (Max)" % _sim_world.milestones.current_name
	else:
		_milestone_label.text = "Next: %s at %d" % [str(next_m.get("name", "")), int(next_m.get("population", 0))]
	_date_label.text = "%d %s" % [(_sim_world.tick_count % _sim_world.ticks_per_month) + 1, UiTheme.date_text(_sim_world.month_count)]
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
	panel.offset_left = 10
	panel.offset_right = -10
	panel.offset_top = 8
	panel.offset_bottom = 60
	add_child(panel)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 22)
	panel.add_child(hbox)

	_city_label = UiTheme.label("", 18)
	_date_label = UiTheme.label("", 12, UiTheme.MUTED)
	_stack(hbox, _city_label, _date_label, 150)
	_funds_label = UiTheme.label("", 18)
	_net_label = UiTheme.label("", 12)
	_stack(hbox, _funds_label, _net_label, 104).tooltip_text = "Money you have, and how it changes every month"
	_pop_label = UiTheme.label("", 18)
	_milestone_label = UiTheme.label("", 12, UiTheme.MUTED)
	var people: HBoxContainer = HBoxContainer.new()
	people.add_theme_constant_override("separation", 7)
	hbox.add_child(people)
	people.add_child(ToolIcon.create("people", 26.0, UiTheme.MUTED))
	_stack(people, _pop_label, _milestone_label, 190).tooltip_text = "People living here. New buildings open as the city grows"

	_bar_r = _make_demand_bar(hbox, "Homes", UiTheme.RESIDENTIAL)
	_bar_c = _make_demand_bar(hbox, "Shops", UiTheme.COMMERCIAL)
	_bar_i = _make_demand_bar(hbox, "Industry", UiTheme.INDUSTRIAL)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(spacer)

	var speeds: HBoxContainer = HBoxContainer.new()
	speeds.add_theme_constant_override("separation", 4)
	hbox.add_child(speeds)
	var labels: Array[String] = ["||", "1x", "2x", "4x"]
	for i: int in range(labels.size()):
		var spd: int = i
		var btn: Button = UiTheme.button(labels[i], func() -> void: select_speed(spd), "Pause (Space)" if i == 0 else "Speed %s ( , and . )" % labels[i])
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(38, 0)
		btn.button_pressed = (i == 1)
		speeds.add_child(btn)
		_speed_buttons.append(btn)

	hbox.add_child(UiTheme.button("Graphs", func() -> void: graphs_toggled.emit(), "How the city is changing (G)"))
	hbox.add_child(UiTheme.button("Budget", func() -> void: budget_toggled.emit(), "Taxes and spending (B)"))
	hbox.add_child(UiTheme.button("Menu", func() -> void: menu_requested.emit(), "Save, load, settings (Esc)"))

	var banner_stack: VBoxContainer = VBoxContainer.new()
	banner_stack.theme = UiTheme.get_theme()
	banner_stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner_stack.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_stack.offset_top = 100
	banner_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner_stack)
	_power_warning_label = UiTheme.label("", 14, UiTheme.BAD)
	_power_warning_panel = _banner(banner_stack, _power_warning_label)
	_status_label = UiTheme.label("", 15, UiTheme.WARN)
	_status_panel = _banner(banner_stack, _status_label)


func _stack(parent: Control, top: Label, bottom: Label, min_width: int) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", -3)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size = Vector2(min_width, 0)
	box.add_child(top)
	box.add_child(bottom)
	parent.add_child(box)
	return box


func _banner(parent: Control, content: Label) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.visible = false
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(content)
	parent.add_child(panel)
	return panel


func _make_demand_bar(parent: HBoxContainer, title: String, tint: Color) -> DemandBar:
	var bar: DemandBar = DemandBar.new()
	bar.tint = tint
	bar.custom_minimum_size = Vector2(54, 12)
	bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bar.tooltip_text = "How much the city wants more %s. Right of the middle means build more" % title.to_lower()
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var lbl: Label = UiTheme.label(title, 12, UiTheme.MUTED)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(lbl)
	box.add_child(bar)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	box.tooltip_text = bar.tooltip_text + ". Click for details (T)"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			demand_toggled.emit())
	parent.add_child(box)
	return bar


func show_status(text: String) -> void:
	_on_action_failed(text)


func get_speed() -> int:
	return _speed


func select_speed(spd: int) -> void:
	if spd > 0:
		_resume_speed = spd
	_speed = clampi(spd, 0, _speed_buttons.size() - 1)
	for i: int in range(_speed_buttons.size()):
		_speed_buttons[i].set_pressed_no_signal(i == _speed)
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
		KEY_T:
			demand_toggled.emit()


## A bar that grows right from the middle when more is wanted, and left when there is too much.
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
		var mid: float = size.x * 0.5
		draw_rect(Rect2(0, 0, size.x, size.y), Color(0.04, 0.06, 0.08, 0.9))
		var w: float = mid * clampf(absf(_value), 0.0, 1.0)
		draw_rect(Rect2(mid if _value >= 0.0 else mid - w, 1, w, size.y - 2), tint if _value >= 0.0 else tint.darkened(0.45))
		draw_line(Vector2(mid, 0), Vector2(mid, size.y), Color(1, 1, 1, 0.5), 1.0)
