class_name MainMenu
extends CanvasLayer
## Main menu overlay for New City (seed, map size), Load, Graphics Quality presets, and Key Bindings.

signal new_city_requested(seed_val: int, map_size: int)
signal load_city_requested(path: String)
signal settings_changed(settings: GameSettings)

var settings: GameSettings
var _panel: PanelContainer
var _seed_input: LineEdit
var _size_select: OptionButton
var _preset_select: OptionButton
var _auto_check: CheckBox
var _day_night_check: CheckBox
var _tod_select: OptionButton


func setup(p_settings: GameSettings) -> void:
	settings = p_settings
	_build_ui()
	_sync_from_settings()


func toggle_visible() -> void:
	if _panel != null:
		_panel.visible = not _panel.visible


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_F10:
			toggle_visible()


func _sync_from_settings() -> void:
	if settings == null or _preset_select == null:
		return
	_preset_select.selected = int(settings.quality_preset)
	_auto_check.set_pressed_no_signal(settings.auto_performance)
	_day_night_check.button_pressed = settings.day_night_enabled
	if _tod_select != null:
		var modes: Array[String] = ["cycle", "morning", "noon", "sunset", "night"]
		_tod_select.selected = maxi(0, modes.find(settings.time_of_day_mode))


func _build_ui() -> void:
	if _panel != null:
		return
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -220
	_panel.offset_right = 220
	_panel.offset_top = -230
	_panel.offset_bottom = 230
	add_child(_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	_panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "Syncity Unlimited — Menu & Settings"
	vbox.add_child(title)

	var seed_row: HBoxContainer = HBoxContainer.new()
	var s_lbl: Label = Label.new()
	s_lbl.text = "City Seed:"
	seed_row.add_child(s_lbl)
	_seed_input = LineEdit.new()
	_seed_input.text = "42"
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(_seed_input)
	vbox.add_child(seed_row)

	var sz_row: HBoxContainer = HBoxContainer.new()
	var sz_lbl: Label = Label.new()
	sz_lbl.text = "Map Size:"
	sz_row.add_child(sz_lbl)
	_size_select = OptionButton.new()
	_size_select.add_item("128 x 128", 128)
	_size_select.add_item("256 x 256", 256)
	_size_select.selected = 1
	sz_row.add_child(_size_select)
	vbox.add_child(sz_row)

	var new_btn: Button = Button.new()
	new_btn.text = "Start New City"
	new_btn.pressed.connect(func() -> void:
		var s_val: int = int(_seed_input.text) if _seed_input.text.is_valid_int() else 42
		var m_sz: int = _size_select.get_selected_id()
		_panel.visible = false
		new_city_requested.emit(s_val, m_sz)
	)
	vbox.add_child(new_btn)

	var load_btn: Button = Button.new()
	load_btn.text = "Load Quicksave"
	load_btn.pressed.connect(func() -> void:
		_panel.visible = false
		load_city_requested.emit("user://quicksave.json")
	)
	vbox.add_child(load_btn)

	var q_row: HBoxContainer = HBoxContainer.new()
	var q_lbl: Label = Label.new()
	q_lbl.text = "Graphics Quality:"
	q_row.add_child(q_lbl)
	_preset_select = OptionButton.new()
	_preset_select.add_item("Low", GameSettings.QualityPreset.LOW)
	_preset_select.add_item("Medium", GameSettings.QualityPreset.MEDIUM)
	_preset_select.add_item("High", GameSettings.QualityPreset.HIGH)
	_preset_select.add_item("Ultra", GameSettings.QualityPreset.ULTRA)
	_preset_select.item_selected.connect(func(idx: int) -> void:
		if settings != null:
			settings.apply_preset(idx as GameSettings.QualityPreset)
			settings.save_to_file()
			settings_changed.emit(settings)
	)
	q_row.add_child(_preset_select)
	vbox.add_child(q_row)

	_auto_check = CheckBox.new()
	_auto_check.text = "Lower detail when the game runs slowly"
	_auto_check.toggled.connect(func(on: bool) -> void:
		if settings != null:
			settings.auto_performance = on
			settings.save_to_file()
			settings_changed.emit(settings)
	)
	vbox.add_child(_auto_check)

	_day_night_check = CheckBox.new()
	_day_night_check.text = "Day / Night Cycle"
	_day_night_check.toggled.connect(func(on: bool) -> void:
		if settings != null:
			settings.day_night_enabled = on
			if on:
				settings.time_of_day_mode = "cycle"
			settings.save_to_file()
			settings_changed.emit(settings)
	)
	vbox.add_child(_day_night_check)

	var tod_row: HBoxContainer = HBoxContainer.new()
	var tod_lbl: Label = Label.new()
	tod_lbl.text = "Time of Day:"
	tod_row.add_child(tod_lbl)
	_tod_select = OptionButton.new()
	var tod_labels: Array[String] = ["Cycle (12 min)", "Morning", "Noon", "Sunset", "Night"]
	var tod_ids: Array[String] = ["cycle", "morning", "noon", "sunset", "night"]
	for lbl: String in tod_labels:
		_tod_select.add_item(lbl)
	_tod_select.item_selected.connect(func(idx: int) -> void:
		if settings != null and idx >= 0 and idx < tod_ids.size():
			settings.time_of_day_mode = tod_ids[idx]
			settings.day_night_enabled = (tod_ids[idx] == "cycle")
			if _day_night_check != null:
				_day_night_check.button_pressed = settings.day_night_enabled
			settings.save_to_file()
			settings_changed.emit(settings)
	)
	tod_row.add_child(_tod_select)
	vbox.add_child(tod_row)

	var kb_title: Label = Label.new()
	kb_title.text = "Key Bindings:"
	vbox.add_child(kb_title)
	for kb: Dictionary in GameSettings.key_bindings():
		var kb_lbl: Label = Label.new()
		kb_lbl.text = "  %s : %s" % [str(kb["keys"]), str(kb["action"])]
		vbox.add_child(kb_lbl)

	var close_btn: Button = Button.new()
	close_btn.text = "Resume Game"
	close_btn.pressed.connect(func() -> void: _panel.visible = false)
	vbox.add_child(close_btn)
