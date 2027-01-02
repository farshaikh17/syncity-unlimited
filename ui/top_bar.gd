class_name TopBar
extends CanvasLayer
## Daylight floating top cards (brief 50):
## - Top left: city name and direct route back to the region.
## - Top middle: city finances, population, approval, demand, date, speed and weather.
## - Top right: City Hall, Graphs, World, Menu and Settings.

signal speed_selected(speed_level: int)
signal budget_toggled()
signal graphs_toggled()
signal demand_toggled()
signal world_toggled()
signal menu_requested()
signal region_requested()
signal settings_requested()

## Warnings and short messages in the middle, under the clock card.
var banners: VBoxContainer
var _sim_world: SimWorld
var _funds_label: Label
var _pop_label: Label
var _approval_label: Label
var _milestone_label: Label
var _date_label: Label
var _power_warning_panel: PanelContainer
var _power_warning_label: Label
var _status_panel: PanelContainer
var _status_label: Label
var _status_timer: float = 0.0
var _demand_button: Button
var _region_button: Button
var _settings_button: Button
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
var _header: HBoxContainer
var _header_cards: Array[PanelContainer] = []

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
	_banner_dot(_status_panel).add_theme_stylebox_override("panel", UiTheme.box(color, UiTheme.RADIUS_BADGE, 0))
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
	_set_metric(_approval_label, "%d%% approval" % roundi(_sim_world.civics.rating), "Mayor approval: %d out of 100" % roundi(_sim_world.civics.rating))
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
	_power_warning_panel.visible = unpowered > 0 and _wheel_line == null
	if unpowered > 0:
		var roads: Vector2i = _sim_world.count_unpowered_zoned_tiles_without_road()
		if roads.x > 0 and roads.y * 2 > roads.x:
			_power_warning_label.text = "%d zoned tiles have no road beside them. Nothing grows there until a road reaches them." % unpowered
		else:
			_power_warning_label.text = "No power on %d zoned tiles. Put a power plant beside a road that reaches them." % unpowered


var _wheel_line: WheelTopLine


## The wheel look shows WheelTopLine in place of the old bar, which stays hidden and keeps working.
## `tips` opens the advisers, `tip_count` says how many are new, `extras` are more menu entries.
func set_wheel_line(tips: Callable, tip_count: Callable, extras: Dictionary) -> void:
	if _header == null:
		return
	if _wheel_line == null:
		_wheel_line = WheelTopLine.new()
		add_child(_wheel_line)
	_header.visible = false
	_wheel_line.setup(self, tips, tip_count, extras)


func wheel_line() -> WheelTopLine:
	return _wheel_line


## The top line of the wheel look: no boxes, just words on a shade that fades into the city.
var _shade: TextureRect


func _build_top_line() -> void:
	_shade = TextureRect.new()
	_shade.name = "TopShade"
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_shade.offset_bottom = 96.0
	add_child(_shade)
	move_child(_shade, 0)
	for card: PanelContainer in _header_cards:
		var frost: Node = card.get_node_or_null("FrostBacking")
		if frost != null:
			(frost as CanvasItem).visible = false
		card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	for number: Label in [_city_label, _funds_label, _pop_label, _date_label]:
		number.add_theme_font_override("font", WheelStyle.title_font())
		number.add_theme_font_size_override("font_size", 17)
	_city_label.uppercase = true


func _paint_top_line() -> void:
	if _shade == null:
		return
	var fade: Gradient = Gradient.new()
	fade.set_color(0, WheelStyle.ground(0.92))
	fade.set_color(1, WheelStyle.ground(0.0))
	var picture: GradientTexture2D = GradientTexture2D.new()
	picture.gradient = fade
	picture.fill_to = Vector2(0, 1)
	picture.width = 8
	picture.height = 96
	_shade.texture = picture
	for card: PanelContainer in _header_cards:
		card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())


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
	var metrics: Dictionary = UiTheme.metrics_for_window()
	var edge: float = float(metrics["outer"])
	var header: HBoxContainer = HBoxContainer.new()
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = edge
	header.offset_right = -edge
	header.offset_top = edge
	header.add_theme_constant_override("separation", UiTheme.ICON_LABEL_GAP)
	_header = header
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(header)

	# --- 1. Top-left: region and city name ----------------
	var info_pair: Array = _make_card(UiTheme.RADIUS_RAIL, UiTheme.ICON_LABEL_GAP, UiTheme.SPACE_2)
	var info_card: PanelContainer = info_pair[0] as PanelContainer
	var info_body: MarginContainer = info_pair[1] as MarginContainer
	info_card.custom_minimum_size = Vector2(0.0, float(metrics["top_height"]))
	_header_cards.append(info_card)
	header.add_child(info_card)

	var info_row: HBoxContainer = HBoxContainer.new()
	info_row.add_theme_constant_override("separation", UiTheme.SPACE_10)
	info_row.alignment = BoxContainer.ALIGNMENT_CENTER
	info_body.add_child(info_row)

	_region_button = UiTheme.button("Region", func() -> void: region_requested.emit(), "Save this city and return to the region map")
	UiTheme.enable_keyboard(_region_button)
	UiTheme.flat(_region_button)
	info_row.add_child(_region_button)

	_city_label = UiTheme.label("", UiTheme.FONT_BODY, UiTheme.HEADLINE)
	_bound_label(_city_label)
	_city_label.custom_minimum_size.x = 96.0
	info_row.add_child(_city_label)

	# Hidden milestone storage (keeps get_milestone_text() contract for tests and guides).
	_milestone_label = UiTheme.label("", UiTheme.FONT_CAPTION, UiTheme.MUTED)
	_milestone_label.visible = false
	_goal_bar = ProgressBar.new()
	_goal_bar.max_value = 1.0
	_goal_bar.step = 0.001
	_goal_bar.show_percentage = false
	_goal_bar.visible = false
	info_card.add_child(_milestone_label)
	info_card.add_child(_goal_bar)

	# --- 2. Top-middle: date, speed controls, demand, weather ------------------------
	var clock_wrap: CenterContainer = CenterContainer.new()
	clock_wrap.theme = UiTheme.get_theme()
	clock_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clock_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(clock_wrap)

	var clock_pair: Array = _make_card(UiTheme.RADIUS_RAIL, UiTheme.ICON_LABEL_GAP, UiTheme.SPACE_2)
	var clock_card: PanelContainer = clock_pair[0] as PanelContainer
	var clock_body: MarginContainer = clock_pair[1] as MarginContainer
	clock_card.custom_minimum_size = Vector2(0.0, float(metrics["top_height"]))
	_header_cards.append(clock_card)
	clock_wrap.add_child(clock_card)

	var clock_row: HBoxContainer = HBoxContainer.new()
	clock_row.add_theme_constant_override("separation", UiTheme.SPACE_5)
	clock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	clock_body.add_child(clock_row)

	_funds_label = UiTheme.label("", UiTheme.FONT_BODY, UiTheme.HEADLINE)
	_net_label = UiTheme.label("", UiTheme.FONT_TINY, UiTheme.GOOD)
	_stack(clock_row, _funds_label, _net_label, 112).tooltip_text = "Money you have, and how it changes every month"

	_pop_label = UiTheme.label("", UiTheme.FONT_BODY, UiTheme.HEADLINE)
	_approval_label = UiTheme.label("", UiTheme.FONT_TINY, UiTheme.MUTED)
	_stack(clock_row, _pop_label, _approval_label, 94).tooltip_text = "How many people live here and how they rate their mayor"
	_divider(clock_row, 26.0)

	_date_label = UiTheme.label("", UiTheme.FONT_BODY, UiTheme.HEADLINE)
	_year_label = UiTheme.label("", UiTheme.FONT_TINY, UiTheme.MUTED)
	_stack(clock_row, _date_label, _year_label, 68)

	_build_speeds(clock_row)
	_demand_button = UiTheme.button("Needs & Demand ▾", func() -> void: demand_toggled.emit(), "City needs and zone demand (N)")
	UiTheme.enable_keyboard(_demand_button)
	clock_row.add_child(_demand_button)
	_divider(clock_row, 26.0)

	var weather_box: HBoxContainer = HBoxContainer.new()
	weather_box.add_theme_constant_override("separation", UiTheme.SPACE_6)
	weather_box.alignment = BoxContainer.ALIGNMENT_CENTER
	clock_row.add_child(weather_box)
	_weather_icon = ToolIcon.create("sun", 18.0, UiTheme.MUTED)
	weather_box.add_child(_weather_icon)
	_weather_label = UiTheme.label("", UiTheme.FONT_SMALL, UiTheme.MUTED)
	_bound_label(_weather_label)
	_weather_label.custom_minimum_size = Vector2(100.0, 0.0)
	weather_box.add_child(_weather_label)

	# --- 3. Top-right: City Hall, Graphs, World, Menu, Settings ------------------------
	var nav_pair: Array = _make_card(UiTheme.RADIUS_RAIL, UiTheme.ICON_LABEL_GAP, UiTheme.SPACE_2)
	var nav_card: PanelContainer = nav_pair[0] as PanelContainer
	var nav_body: MarginContainer = nav_pair[1] as MarginContainer
	nav_card.custom_minimum_size = Vector2(0.0, float(metrics["top_height"]))
	_header_cards.append(nav_card)
	header.add_child(nav_card)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", UiTheme.SPACE_2)
	nav_body.add_child(buttons)
	for entry: Array in [
		["hall", "City Hall", func() -> void: budget_toggled.emit(), "Taxes, spending, loans and rules (B)"],
		["graphs", "Graphs", func() -> void: graphs_toggled.emit(), "How the city is changing (G)"],
		["world", "World", func() -> void: world_toggled.emit(), "Land, districts, weather, disasters, scenarios and the region map"],
		["menu", "Menu", func() -> void: menu_requested.emit(), "Save, load, settings and cheats (Esc)"],
		["settings", "Settings", func() -> void: settings_requested.emit(), "Open graphics, interface and sound settings"],
	] as Array[Array]:
		var b: Button = UiTheme.icon_button(str(entry[0]), str(entry[1]), entry[2] as Callable, str(entry[3]), true, UiTheme.ICON_SIZE)
		UiTheme.flat(b)
		b.custom_minimum_size = Vector2(61, float(metrics["top_height"]) - 4.0)
		UiTheme.enable_keyboard(b)
		var caption: Label = b.get_child(0).get_child(1) as Label
		caption.add_theme_font_size_override("font_size", UiTheme.FONT_TINY)
		caption.theme_type_variation = &"PremiumMedium"
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiTheme.attach_motion(b, false)
		buttons.add_child(b)
		_nav_buttons.append(b)
	_settings_button = _nav_buttons.back()

	# --- 5. Banners below the clock card -------------------------------------
	var banner_stack: VBoxContainer = VBoxContainer.new()
	banners = banner_stack
	banner_stack.theme = UiTheme.get_theme()
	banner_stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner_stack.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_stack.offset_top = edge + float(metrics["top_height"]) + UiTheme.ROW_GAP
	banner_stack.add_theme_constant_override("separation", UiTheme.SPACE_6)
	banner_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner_stack)
	_alarm_label = UiTheme.label("", UiTheme.FONT_BODY)
	_alarm_panel = _banner(banner_stack, _alarm_label)
	_power_warning_label = UiTheme.label("", UiTheme.FONT_SMALL)
	_power_warning_panel = _banner(banner_stack, _power_warning_label)
	_status_label = UiTheme.label("", UiTheme.FONT_BODY)
	_status_panel = _banner(banner_stack, _status_label)

	for number: Label in [_funds_label, _net_label, _pop_label, _approval_label, _date_label, _year_label]:
		number.theme_type_variation = &"PremiumNumbers"
	_city_label.theme_type_variation = &"PremiumMedium"
	if is_inside_tree():
		get_viewport().size_changed.connect(_layout_premium_header)
	_build_top_line()
	UiTheme.add_listener(_restyle)
	_restyle()
	_layout_premium_header()


func _layout_premium_header() -> void:
	var metrics: Dictionary = UiTheme.metrics_for_window()
	var edge: float = float(metrics["outer"])
	var height: float = float(metrics["top_height"])
	_header.offset_left = edge
	_header.offset_right = -edge
	_header.offset_top = edge
	for card: PanelContainer in _header_cards:
		card.custom_minimum_size.y = height
	for button: Button in _nav_buttons:
		button.custom_minimum_size.y = height - 4.0
	for button: Button in _speed_buttons:
		button.custom_minimum_size.y = height - 6.0
	banners.offset_top = edge + height + UiTheme.ROW_GAP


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
	_pop_label.add_theme_color_override("font_color", UiTheme.HEADLINE)
	_approval_label.add_theme_color_override("font_color", UiTheme.MUTED)
	_date_label.add_theme_color_override("font_color", UiTheme.HEADLINE)
	_year_label.add_theme_color_override("font_color", UiTheme.MUTED)
	_weather_label.add_theme_color_override("font_color", UiTheme.MUTED)
	_weather_icon.set_tint(UiTheme.MUTED)
	if _sim_world != null:
		var net: int = _sim_world.budget.last_net
		_funds_label.add_theme_color_override("font_color", UiTheme.BAD if _sim_world.funds < 0 else UiTheme.HEADLINE)
		_net_label.add_theme_color_override("font_color", UiTheme.GOOD if net >= 0 else UiTheme.BAD)
	for b: Button in _nav_buttons:
		if not is_instance_valid(b):
			continue
		var col: VBoxContainer = b.get_child(0) as VBoxContainer
		(col.get_child(0) as ToolIcon).set_tint(UiTheme.TEXT)
		(col.get_child(1) as Label).add_theme_color_override("font_color", UiTheme.TEXT)
		b.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.HOVER, UiTheme.RADIUS_BUTTON, 0))
	_paint_speeds()
	_paint_top_line()


func _stack(parent: Control, top: Control, bottom: Control, min_width: int) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SPACE_0)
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
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.ICON_LABEL_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(row)
	# A small warning dot, as on the notice cards; the words stay in the readable text colour.
	var dot: Panel = Panel.new()
	dot.custom_minimum_size = Vector2.ONE * UiTheme.WARNING_DOT_SIZE
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.WARN, UiTheme.RADIUS_BADGE, 0))
	row.add_child(dot)
	row.add_child(content)
	panel.set_meta("dot", dot)
	parent.add_child(panel)
	return panel


func _banner_dot(panel: PanelContainer) -> Panel:
	return panel.get_meta("dot") as Panel


func _build_speeds(parent: Control) -> void:
	var speeds: HBoxContainer = HBoxContainer.new()
	speeds.add_theme_constant_override("separation", UiTheme.SPACE_2)
	speeds.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(speeds)
	var words: Array[String] = ["Pause", "1x", "2x", "4x"]
	for i: int in range(words.size()):
		var spd: int = i
		var btn: Button = UiTheme.icon_button("pause" if i == 0 else "play%d" % i, words[i], func() -> void: select_speed(spd), "Pause or continue (see Controls)" if i == 0 else "Speed %s (see Controls)" % words[i], true, 16.0)
		btn.toggle_mode = true
		UiTheme.flat(btn)
		btn.custom_minimum_size = Vector2(36, 34)
		var caption: Label = btn.get_child(0).get_child(1) as Label
		caption.add_theme_font_size_override("font_size", UiTheme.FONT_TINY)
		caption.theme_type_variation = &"PremiumMedium"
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
	match GameSettings.logical_shortcut(key):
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
