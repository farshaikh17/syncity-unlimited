class_name TopBar
extends CanvasLayer
## Top HUD bar showing funds, population, date, simulation speed, and R/C/I demand bars.

signal speed_selected(speed_level: int)
signal budget_toggled()
signal save_requested()
signal load_requested()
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
var _bar_r: ProgressBar
var _bar_c: ProgressBar
var _bar_i: ProgressBar
var _speed_buttons: Array[Button] = []


func setup(p_world: SimWorld) -> void:
	_sim_world = p_world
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
	refresh()


func _on_simple_refresh() -> void:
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
	_funds_label.text = "$%d" % _sim_world.funds
	_pop_label.text = "Pop: %d" % _sim_world.demand_model.pop_total
	var next_m: Dictionary = _sim_world.milestones.next_milestone(_sim_world.demand_model.pop_total)
	if next_m.is_empty():
		_milestone_label.text = "%s (Max)" % _sim_world.milestones.current_name
	else:
		_milestone_label.text = "Next: %s at %d" % [str(next_m.get("name", "")), int(next_m.get("population", 0))]
	var year: int = (_sim_world.month_count / 12) + 1
	var month: int = (_sim_world.month_count % 12) + 1
	var day: int = (_sim_world.tick_count % _sim_world.ticks_per_month) + 1
	_date_label.text = "Y%d M%d D%d" % [year, month, day]
	_bar_r.value = (_sim_world.demand_model.bar_r + 1.0) * 50.0
	_bar_c.value = (_sim_world.demand_model.bar_c + 1.0) * 50.0
	_bar_i.value = (_sim_world.demand_model.bar_i + 1.0) * 50.0
	var unpowered: int = _sim_world.count_unpowered_zoned_tiles()
	if _power_warning_panel != null and _power_warning_label != null:
		_power_warning_panel.visible = unpowered > 0
		if unpowered > 0:
			_power_warning_label.text = "No Power on %d zoned tile(s) — roads do not carry power; run a Power Line into each block." % unpowered


func _build_ui() -> void:
	if _funds_label != null:
		return
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.offset_left = 8
	panel.offset_right = -8
	panel.offset_top = 8
	panel.offset_bottom = 48
	add_child(panel)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	panel.add_child(hbox)

	_funds_label = Label.new()
	_pop_label = Label.new()
	_milestone_label = Label.new()
	_date_label = Label.new()
	hbox.add_child(_funds_label)
	hbox.add_child(_pop_label)
	hbox.add_child(_milestone_label)
	hbox.add_child(_date_label)

	_bar_r = _make_demand_bar(hbox, "R", Color(0.25, 0.85, 0.35))
	_bar_c = _make_demand_bar(hbox, "C", Color(0.25, 0.55, 0.95))
	_bar_i = _make_demand_bar(hbox, "I", Color(0.95, 0.80, 0.20))

	var labels: Array[String] = ["||", "1x", "2x", "4x"]
	for i: int in range(labels.size()):
		var btn: Button = Button.new()
		btn.text = labels[i]
		btn.toggle_mode = true
		btn.button_pressed = (i == 1)
		var spd: int = i
		btn.pressed.connect(func() -> void:
			_set_active_speed_btn(spd)
			speed_selected.emit(spd)
		)
		hbox.add_child(btn)
		_speed_buttons.append(btn)

	var budget_btn: Button = Button.new()
	budget_btn.text = "Budget"
	budget_btn.pressed.connect(func() -> void: budget_toggled.emit())
	hbox.add_child(budget_btn)

	var save_btn: Button = Button.new()
	save_btn.text = "Save"
	save_btn.pressed.connect(func() -> void: save_requested.emit())
	hbox.add_child(save_btn)

	var load_btn: Button = Button.new()
	load_btn.text = "Load"
	load_btn.pressed.connect(func() -> void: load_requested.emit())
	hbox.add_child(load_btn)

	var menu_btn: Button = Button.new()
	menu_btn.text = "Menu"
	menu_btn.pressed.connect(func() -> void: menu_requested.emit())
	hbox.add_child(menu_btn)

	var banner_stack: VBoxContainer = VBoxContainer.new()
	banner_stack.anchor_left = 0.0
	banner_stack.anchor_right = 1.0
	banner_stack.anchor_top = 0.0
	banner_stack.offset_left = 8
	banner_stack.offset_right = -8
	banner_stack.offset_top = 52
	banner_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner_stack)

	_power_warning_panel = PanelContainer.new()
	_power_warning_panel.visible = false
	_power_warning_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_warning_label = Label.new()
	_power_warning_label.modulate = Color(1.0, 0.45, 0.35)
	_power_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_power_warning_panel.add_child(_power_warning_label)
	banner_stack.add_child(_power_warning_panel)

	_status_panel = PanelContainer.new()
	_status_panel.visible = false
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label = Label.new()
	_status_label.modulate = Color(1.0, 0.85, 0.30)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_panel.add_child(_status_label)
	banner_stack.add_child(_status_panel)


func _make_demand_bar(parent: HBoxContainer, title: String, tint: Color) -> ProgressBar:
	var lbl: Label = Label.new()
	lbl.text = title
	parent.add_child(lbl)
	var bar: ProgressBar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(56, 18)
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 50.0
	bar.show_percentage = false
	bar.modulate = tint
	parent.add_child(bar)
	return bar


func _set_active_speed_btn(spd: int) -> void:
	for i: int in range(_speed_buttons.size()):
		_speed_buttons[i].button_pressed = (i == spd)
