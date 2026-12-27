class_name TopBar
extends CanvasLayer
## Daylight floating top cards (brief 50):
## - Top left: city name, population, money (with 300 ms counting), monthly change;
##   below it: "City wants" with horizontal Homes / Shops / Industry bars.
## - Top middle: date, speed controls, weather.
## - Top right: City Hall, Graphs, World, Menu.

signal speed_selected(speed_level: int)
signal budget_toggled()
signal graphs_toggled()
signal demand_toggled()
signal world_toggled()
signal menu_requested()

## Warnings and short messages in the middle, under the clock card.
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
var _weather_icon: ToolIcon
var _alarm_panel: PanelContainer
var _alarm_label: Label
var _power_dirty: bool = true
var _speed: int = 1
var _resume_speed: int = 1
var _speed_buttons: Array[Button] = []
var _nav_buttons: Array[Button] = []
var _dividers: Array[ColorRect] = []
var _cards: Array[PanelContainer] = []
var _wants_label: Label
var _wants_names: Array[Label] = []

## Smooth money counter (300 ms, skipped when reduce_motion is on).
var _shown_funds: float = 0.0
var _target_funds: int = 0
var _funds_initialized: bool = false
var _funds_tween: Tween


func setup(p_world: SimWorld) -> void:
	_sim_world = p_world
	_power_dirty = true
	_funds_initialized = false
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
	_show_line(reason, UiTheme.BAD)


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
	_update_funds(_sim_world.funds)
	_funds_label.add_theme_color_override("font_color", UiTheme.BAD if _sim_world.funds < 0 else UiTheme.HEADLINE)
	var sign_text: String = "+" if net >= 0 else ""
	_set_metric(_net_label, "%s%s a month" % [sign_text, _compact_money(net)], "%s%s a month" % [sign_text, UiTheme.money(net)])
	_net_label.add_theme_color_override("font_color", UiTheme.GOOD if net >= 0 else UiTheme.BAD)
	var people: int = _sim_world.demand_model.pop_total
	_set_metric(_pop_label, "%s people" % UiTheme.number(people))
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
	_bar_r.set_demand(_sim_world.demand_model.bar_r, UiTheme.RESIDENTIAL)
	_bar_c.set_demand(_sim_world.demand_model.bar_c, UiTheme.COMMERCIAL)
	_bar_i.set_demand(_sim_world.demand_model.bar_i, UiTheme.INDUSTRIAL)
	if _power_dirty:
		_refresh_power_warning()


func _update_funds(amount: int) -> void:
	if not _funds_initialized or UiTheme.reduce_motion or not is_inside_tree():
		_funds_initialized = true
		_target_funds = amount
		_shown_funds = float(amount)
		_set_metric(_funds_label, _compact_money(amount), UiTheme.money(amount))
		return
	if amount == _target_funds:
		return
	_target_funds = amount
	if _funds_tween != null:
		_funds_tween.kill()
	_funds_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_funds_tween.tween_method(func(v: float) -> void:
		_shown_funds = v
		if _funds_label != null:
			_set_metric(_funds_label, _compact_money(roundi(v)), UiTheme.money(_target_funds))
	, _shown_funds, float(amount), 0.30)


func _refresh_power_warning() -> void:
	_power_dirty = false
	var unpowered: int = _sim_world.count_unpowered_zoned_tiles()
	_power_warning_panel.visible = unpowered > 0
	if unpowered > 0:
		_power_warning_label.text = "No power on %d zoned tiles. Put a power plant beside a road that reaches them." % unpowered


func _make_card(radius: int = UiTheme.RADIUS_PANEL, pad_x: float = 18.0, pad_y: float = 10.0) -> Array:
	var pair: Array = UiTheme.make_frosted_panel(pad_x, pad_y, pad_x, pad_y, radius, false)
	_cards.append(pair[0] as PanelContainer)
	return pair


func _divider(parent: Control, height: float = 34.0) -> ColorRect:
	var line: ColorRect = ColorRect.new()
	line.color = UiTheme.HAIRLINE
	line.custom_minimum_size = Vector2(1.0, height)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
	_dividers.append(line)
	return line


func _build_ui() -> void:
	if _funds_label != null:
		return
	var edge: float = UiTheme.SCREEN_EDGE

	# --- 1. Top-left: city name/people + money/monthly change ----------------
	var info_pair: Array = _make_card(UiTheme.RADIUS_PANEL, 18.0, 10.0)
	var info_card: PanelContainer = info_pair[0] as PanelContainer
	var info_body: MarginContainer = info_pair[1] as MarginContainer
	info_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	info_card.offset_left = edge
	info_card.offset_top = edge
	info_card.custom_minimum_size = Vector2(0.0, 64.0)
	add_child(info_card)

	var info_row: HBoxContainer = HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 18)
	info_row.alignment = BoxContainer.ALIGNMENT_CENTER
	info_body.add_child(info_row)

	_city_label = UiTheme.label("", 16, UiTheme.HEADLINE)
	_pop_label = UiTheme.label("", 13, UiTheme.MUTED)
	_stack(info_row, _city_label, _pop_label, 118).tooltip_text = "Your city, and how many people live here"

	_divider(info_row, 34.0)

	_funds_label = UiTheme.label("", 16, UiTheme.HEADLINE)
	_net_label = UiTheme.label("", 13, UiTheme.GOOD)
	_stack(info_row, _funds_label, _net_label, 128).tooltip_text = "Money you have, and how it changes every month"

	# Hidden milestone storage (keeps get_milestone_text() contract for tests and guides).
	_milestone_label = UiTheme.label("", 12, UiTheme.MUTED)
	_milestone_label.visible = false
	_goal_bar = ProgressBar.new()
	_goal_bar.max_value = 1.0
	_goal_bar.step = 0.001
	_goal_bar.show_percentage = false
	_goal_bar.visible = false
	info_card.add_child(_milestone_label)
	info_card.add_child(_goal_bar)

	# --- 2. Under top-left: "City wants" horizontal bars ---------------------
	var wants_pair: Array = _make_card(UiTheme.RADIUS_PANEL, 16.0, 10.0)
	var wants_card: PanelContainer = wants_pair[0] as PanelContainer
	var wants_body: MarginContainer = wants_pair[1] as MarginContainer
	wants_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	wants_card.offset_left = edge
	wants_card.offset_top = edge + 64.0 + 10.0
	wants_card.custom_minimum_size = Vector2(0.0, 56.0)
	wants_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	wants_card.tooltip_text = "What the city wants: homes, shops and industry. Click for details (N)"
	wants_card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			demand_toggled.emit())
	add_child(wants_card)

	var wants_row: HBoxContainer = HBoxContainer.new()
	wants_row.add_theme_constant_override("separation", 14)
	wants_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wants_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wants_body.add_child(wants_row)

	_wants_label = UiTheme.label("City\nwants", 12, UiTheme.MUTED)
	_wants_label.add_theme_font_override("font", UiTheme.FONT_BOLD)
	_wants_label.add_theme_constant_override("line_spacing", -2)
	_wants_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wants_row.add_child(_wants_label)

	_bar_r = _make_demand_bar(wants_row, "Homes", UiTheme.RESIDENTIAL)
	_bar_c = _make_demand_bar(wants_row, "Shops", UiTheme.COMMERCIAL)
	_bar_i = _make_demand_bar(wants_row, "Industry", UiTheme.INDUSTRIAL)

	# --- 3. Top-middle: date, speed controls, weather ------------------------
	var clock_wrap: CenterContainer = CenterContainer.new()
	clock_wrap.theme = UiTheme.get_theme()
	clock_wrap.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	clock_wrap.offset_top = edge
	clock_wrap.offset_bottom = edge + 54.0
	clock_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clock_wrap)

	var clock_pair: Array = _make_card(UiTheme.RADIUS_PANEL, 16.0, 6.0)
	var clock_card: PanelContainer = clock_pair[0] as PanelContainer
	var clock_body: MarginContainer = clock_pair[1] as MarginContainer
	clock_card.custom_minimum_size = Vector2(0.0, 52.0)
	clock_wrap.add_child(clock_card)

	var clock_row: HBoxContainer = HBoxContainer.new()
	clock_row.add_theme_constant_override("separation", 10)
	clock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	clock_body.add_child(clock_row)

	_date_label = UiTheme.label("", 15, UiTheme.HEADLINE)
	_date_label.add_theme_font_override("font", UiTheme.FONT_BOLD)
	_year_label = UiTheme.label("", 12, UiTheme.MUTED)
	_stack(clock_row, _date_label, _year_label, 68)

	_build_speeds(clock_row)
	_divider(clock_row, 26.0)

	var weather_box: HBoxContainer = HBoxContainer.new()
	weather_box.add_theme_constant_override("separation", 6)
	weather_box.alignment = BoxContainer.ALIGNMENT_CENTER
	clock_row.add_child(weather_box)
	_weather_icon = ToolIcon.create("sun", 18.0, UiTheme.MUTED)
	weather_box.add_child(_weather_icon)
	_weather_label = UiTheme.label("", 13, UiTheme.MUTED)
	_bound_label(_weather_label)
	_weather_label.custom_minimum_size = Vector2(44.0, 0.0)
	weather_box.add_child(_weather_label)

	# --- 4. Top-right: City Hall, Graphs, World, Menu ------------------------
	var nav_pair: Array = _make_card(UiTheme.RADIUS_PANEL, 6.0, 6.0)
	var nav_card: PanelContainer = nav_pair[0] as PanelContainer
	var nav_body: MarginContainer = nav_pair[1] as MarginContainer
	nav_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	nav_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	nav_card.offset_right = -edge
	nav_card.offset_top = edge
	nav_card.custom_minimum_size = Vector2(0.0, 64.0)
	add_child(nav_card)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 2)
	nav_body.add_child(buttons)
	for entry: Array in [
		["hall", "City Hall", func() -> void: budget_toggled.emit(), "Taxes, spending, loans and rules (B)"],
		["graphs", "Graphs", func() -> void: graphs_toggled.emit(), "How the city is changing (G)"],
		["world", "World", func() -> void: world_toggled.emit(), "Land, districts, weather, disasters, scenarios and the region map"],
		["menu", "Menu", func() -> void: menu_requested.emit(), "Save, load, settings and cheats (Esc)"],
	] as Array[Array]:
		var b: Button = UiTheme.icon_button(str(entry[0]), str(entry[1]), entry[2] as Callable, str(entry[3]), true, 22.0)
		UiTheme.flat(b)
		b.custom_minimum_size = Vector2(68, 52)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiTheme.attach_motion(b, false)
		buttons.add_child(b)
		_nav_buttons.append(b)

	# --- 5. Banners below the clock card -------------------------------------
	var banner_stack: VBoxContainer = VBoxContainer.new()
	banners = banner_stack
	banner_stack.theme = UiTheme.get_theme()
	banner_stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner_stack.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_stack.offset_top = edge + 64.0
	banner_stack.add_theme_constant_override("separation", 6)
	banner_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner_stack)
	_alarm_label = UiTheme.label("", 14, UiTheme.BAD)
	_alarm_panel = _banner(banner_stack, _alarm_label)
	_power_warning_label = UiTheme.label("", 13, UiTheme.BAD)
	_power_warning_panel = _banner(banner_stack, _power_warning_label)
	_status_label = UiTheme.label("", 14, UiTheme.WARN)
	_status_panel = _banner(banner_stack, _status_label)

	UiTheme.add_listener(_restyle)
	_restyle()


func _restyle() -> void:
	if _city_label == null:
		return
	for card: PanelContainer in _cards:
		if is_instance_valid(card):
			card.theme = UiTheme.get_theme()
	for line: ColorRect in _dividers:
		if is_instance_valid(line):
			line.color = UiTheme.HAIRLINE
	_city_label.add_theme_color_override("font_color", UiTheme.HEADLINE)
	_pop_label.add_theme_color_override("font_color", UiTheme.MUTED)
	_date_label.add_theme_color_override("font_color", UiTheme.HEADLINE)
	_year_label.add_theme_color_override("font_color", UiTheme.MUTED)
	_weather_label.add_theme_color_override("font_color", UiTheme.MUTED)
	_weather_icon.set_tint(UiTheme.MUTED)
	_wants_label.add_theme_color_override("font_color", UiTheme.MUTED)
	for lbl: Label in _wants_names:
		if is_instance_valid(lbl):
			lbl.add_theme_color_override("font_color", UiTheme.TEXT)
	if _sim_world != null:
		var net: int = _sim_world.budget.last_net
		_funds_label.add_theme_color_override("font_color", UiTheme.BAD if _sim_world.funds < 0 else UiTheme.HEADLINE)
		_net_label.add_theme_color_override("font_color", UiTheme.GOOD if net >= 0 else UiTheme.BAD)
		_bar_r.set_demand(_sim_world.demand_model.bar_r, UiTheme.RESIDENTIAL)
		_bar_c.set_demand(_sim_world.demand_model.bar_c, UiTheme.COMMERCIAL)
		_bar_i.set_demand(_sim_world.demand_model.bar_i, UiTheme.INDUSTRIAL)
	for b: Button in _nav_buttons:
		if not is_instance_valid(b):
			continue
		var col: VBoxContainer = b.get_child(0) as VBoxContainer
		(col.get_child(0) as ToolIcon).set_tint(UiTheme.TEXT)
		(col.get_child(1) as Label).add_theme_color_override("font_color", UiTheme.TEXT)
		b.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.HOVER, UiTheme.RADIUS_BUTTON, 0))
	_paint_speeds()


func _stack(parent: Control, top: Control, bottom: Control, min_width: int) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size = Vector2(min_width, 0)
	for control: Control in [top, bottom] as Array[Control]:
		if control is Label:
			_bound_label(control as Label)
		box.add_child(control)
	parent.add_child(box)
	return box


func _bound_label(label: Label) -> void:
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_PASS


func _set_metric(label: Label, shown: String, full: String = "") -> void:
	label.text = shown
	label.tooltip_text = shown if full.is_empty() else full


static func _compact_money(amount: int) -> String:
	var magnitude: float = absf(float(amount))
	if magnitude < 100000000.0:
		return UiTheme.money(amount)
	for unit: Array in [[1e12, "T"], [1e9, "B"], [1e6, "M"]] as Array[Array]:
		if magnitude >= float(unit[0]):
			return "%s$%.1f%s" % ["-" if amount < 0 else "", magnitude / float(unit[0]), str(unit[1])]
	return UiTheme.money(amount)


func _banner(parent: Control, content: Label) -> PanelContainer:
	var pair: Array = _make_card(12, 14.0, 8.0)
	var panel: PanelContainer = pair[0] as PanelContainer
	var body: MarginContainer = pair[1] as MarginContainer
	panel.visible = false
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(content)
	parent.add_child(panel)
	return panel


func _make_demand_bar(parent: Control, name_text: String, tint: Color) -> DemandBar:
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.custom_minimum_size = Vector2(74, 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(col)
	var name_lbl: Label = UiTheme.label(name_text, 12, UiTheme.TEXT)
	name_lbl.add_theme_font_override("font", UiTheme.FONT_BOLD)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(name_lbl)
	_wants_names.append(name_lbl)
	var bar: DemandBar = DemandBar.new()
	bar.tint = tint
	bar.custom_minimum_size = Vector2(74, 6)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bar)
	return bar


func _build_speeds(parent: Control) -> void:
	var speeds: HBoxContainer = HBoxContainer.new()
	speeds.add_theme_constant_override("separation", 2)
	speeds.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(speeds)
	var words: Array[String] = ["Pause", "1x", "2x", "4x"]
	for i: int in range(words.size()):
		var spd: int = i
		var btn: Button = UiTheme.icon_button("pause" if i == 0 else "play%d" % i, words[i], func() -> void: select_speed(spd), "Pause (Space)" if i == 0 else "Speed %s ( , and . )" % words[i], true, 16.0)
		btn.toggle_mode = true
		UiTheme.flat(btn)
		btn.custom_minimum_size = Vector2(36, 39)
		UiTheme.attach_motion(btn, false)
		speeds.add_child(btn)
		_speed_buttons.append(btn)
	_paint_speeds()


func _paint_speeds() -> void:
	for i: int in range(_speed_buttons.size()):
		var b: Button = _speed_buttons[i]
		if not is_instance_valid(b):
			continue
		var on: bool = i == _speed
		b.set_pressed_no_signal(on)
		b.add_theme_stylebox_override("normal", UiTheme.hud_selection() if on else UiTheme.box(UiTheme.CLEAR, UiTheme.RADIUS_BUTTON, 0))
		b.add_theme_stylebox_override("pressed", UiTheme.hud_selection())
		b.add_theme_stylebox_override("hover_pressed", UiTheme.hud_selection(true))
		b.add_theme_stylebox_override("hover", UiTheme.hud_selection(true) if on else UiTheme.box(UiTheme.HOVER, UiTheme.RADIUS_BUTTON, 0))
		var col: VBoxContainer = b.get_child(0) as VBoxContainer
		(col.get_child(0) as ToolIcon).set_tint(UiTheme.ACCENT if on else UiTheme.TEXT)
		(col.get_child(1) as Label).add_theme_color_override("font_color", UiTheme.ACCENT if on else UiTheme.TEXT)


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


## Horizontal demand bar matching the Daylight mockup (brief 50).
class DemandBar extends Control:
	var tint: Color = Color.WHITE
	var _value: float = 0.0

	func set_demand(value: float, p_tint: Color = Color(-1, -1, -1, -1)) -> void:
		var changed: bool = not is_equal_approx(value, _value)
		if p_tint.r >= 0.0 and p_tint != tint:
			tint = p_tint
			changed = true
		if changed:
			_value = value
			queue_redraw()

	func get_demand() -> float:
		return _value

	func _draw() -> void:
		var track: StyleBoxFlat = UiTheme.box(UiTheme.HAIRLINE, 3, 0)
		track.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
		# Map demand [-1..1] cleanly to [0.05..1.0] fill when positive, slim low bar when negative.
		var share: float = clampf((_value + 1.0) * 0.5, 0.0, 1.0)
		if share > 0.01:
			var fill_w: float = maxf(6.0, size.x * share)
			var fill_col: Color = tint if _value >= 0.0 else tint.darkened(0.35)
			var bar_box: StyleBoxFlat = UiTheme.box(fill_col, 3, 0)
			bar_box.draw(get_canvas_item(), Rect2(Vector2.ZERO, Vector2(fill_w, size.y)))
