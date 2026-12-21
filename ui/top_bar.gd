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
var _bar_r: ProgressBar
var _bar_c: ProgressBar
var _bar_i: ProgressBar
var _speed_buttons: Array[Button] = []


func setup(p_world: SimWorld) -> void:
	_sim_world = p_world
	_build_ui()
	_sim_world.tick_passed.connect(func(_t: int) -> void: refresh())
	_sim_world.month_passed.connect(func(_m: int, _t: int) -> void: refresh())
	refresh()


func refresh() -> void:
	if _sim_world == null or _funds_label == null:
		return
	_funds_label.text = "$%d" % _sim_world.funds
	_pop_label.text = "Pop: %d" % _sim_world.demand_model.pop_total
	var next_m: int = _sim_world.milestones.next_threshold(_sim_world.demand_model.pop_total)
	_milestone_label.text = _sim_world.milestones.current_name if next_m < 0 else "%s (%d)" % [_sim_world.milestones.current_name, next_m]
	var year: int = (_sim_world.month_count / 12) + 1
	var month: int = (_sim_world.month_count % 12) + 1
	var day: int = (_sim_world.tick_count % _sim_world.ticks_per_month) + 1
	_date_label.text = "Y%d M%d D%d" % [year, month, day]
	_bar_r.value = (_sim_world.demand_model.bar_r + 1.0) * 50.0
	_bar_c.value = (_sim_world.demand_model.bar_c + 1.0) * 50.0
	_bar_i.value = (_sim_world.demand_model.bar_i + 1.0) * 50.0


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
