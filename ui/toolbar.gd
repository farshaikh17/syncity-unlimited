class_name BottomToolbar
extends CanvasLayer
## Bottom toolbar UI for selecting active build/inspect tools.

var _tool_controller: ToolController
var _utility_view: UtilityView
var _buttons: Dictionary = {}
var _button_texts: Array[String] = []
var _vbox: VBoxContainer
var _row_top: HBoxContainer
var _row_bottom: HBoxContainer


func setup(p_controller: ToolController, p_utility_view: UtilityView = null) -> void:
	_tool_controller = p_controller
	_utility_view = p_utility_view
	_build_ui()
	if not _tool_controller.tool_state.mode_changed.is_connected(_on_mode_changed):
		_tool_controller.tool_state.mode_changed.connect(_on_mode_changed)
	_on_mode_changed(_tool_controller.tool_state.mode)


func has_button_label(label_text: String) -> bool:
	return _button_texts.has(label_text)


func _build_ui() -> void:
	if _vbox != null:
		return
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -610
	panel.offset_right = 610
	panel.offset_top = -90
	panel.offset_bottom = -8
	add_child(panel)

	_vbox = VBoxContainer.new()
	_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_vbox.add_theme_constant_override("separation", 4)
	panel.add_child(_vbox)

	_row_top = HBoxContainer.new()
	_row_top.alignment = BoxContainer.ALIGNMENT_CENTER
	_row_top.add_theme_constant_override("separation", 6)
	_vbox.add_child(_row_top)

	_row_bottom = HBoxContainer.new()
	_row_bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	_row_bottom.add_theme_constant_override("separation", 6)
	_vbox.add_child(_row_bottom)

	_add_tool_button(_row_top, "Inspect (1)", ToolState.Mode.NONE)
	_add_road_button(_row_top, "Street", "street")
	_add_road_button(_row_top, "Road", "road")
	_add_road_button(_row_top, "Avenue", "avenue")
	_add_zone_button(_row_top, "R-Low", Zones.Type.RESIDENTIAL_LOW)
	_add_zone_button(_row_top, "R-Med", Zones.Type.RESIDENTIAL_MEDIUM)
	_add_zone_button(_row_top, "R-High", Zones.Type.RESIDENTIAL_HIGH)
	_add_zone_button(_row_top, "C-Low", Zones.Type.COMMERCIAL_LOW)
	_add_zone_button(_row_top, "C-Med", Zones.Type.COMMERCIAL_MEDIUM)
	_add_zone_button(_row_top, "C-High", Zones.Type.COMMERCIAL_HIGH)
	_add_zone_button(_row_top, "I-Low", Zones.Type.INDUSTRIAL_LOW)
	_add_zone_button(_row_top, "I-Med", Zones.Type.INDUSTRIAL_MEDIUM)
	_add_zone_button(_row_top, "I-High", Zones.Type.INDUSTRIAL_HIGH)

	_add_utility_button(_row_bottom, "Coal", "coal_plant", "Coal Power Plant (200 cap, high pollution)")
	_add_utility_button(_row_bottom, "Gas", "gas_plant", "Gas Power Plant (500 cap, lower pollution)")
	_add_utility_button(_row_bottom, "Wind", "wind_turbine", "Wind Turbine (50 cap, clean power)")
	_add_utility_button(_row_bottom, "Line", "power_line", "Power Line (roads do NOT carry power)")
	_add_utility_button(_row_bottom, "Water Tower", "water_tower", "Water Tower (100 cap, works anywhere)")
	_add_utility_button(_row_bottom, "Water Pump", "water_pump", "Water Pump (400 cap, place near water)")
	_add_utility_button(_row_bottom, "Pipe", "water_pipe", "Underground Water Pipe")
	var ug_btn: Button = Button.new()
	ug_btn.text = "Pipes"
	ug_btn.tooltip_text = "Toggle Underground Pipes view"
	ug_btn.toggle_mode = true
	ug_btn.toggled.connect(func(on: bool) -> void:
		if _utility_view != null:
			_utility_view.set_underground_mode(on)
	)
	_row_bottom.add_child(ug_btn)
	_button_texts.append(ug_btn.text)
	_add_service_button(_row_bottom, "Police", "police_station")
	_add_service_button(_row_bottom, "Fire", "fire_station")
	_add_service_button(_row_bottom, "Clinic", "health_clinic")
	_add_service_button(_row_bottom, "School", "elementary_school")
	_add_service_button(_row_bottom, "Park", "park")
	_add_tool_button(_row_bottom, "Bulldoze (4)", ToolState.Mode.BULLDOZE)


func _add_utility_button(row: HBoxContainer, label_text: String, u_id: String, tip: String = "") -> void:
	var btn: Button = Button.new()
	btn.text = label_text
	if not tip.is_empty():
		btn.tooltip_text = tip
	btn.pressed.connect(func() -> void:
		if _tool_controller != null:
			_tool_controller.tool_state.service_id = u_id
			_tool_controller.tool_state.set_mode(ToolState.Mode.UTILITY)
	)
	row.add_child(btn)
	_button_texts.append(label_text)


func _add_service_button(row: HBoxContainer, label_text: String, s_id: String) -> void:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.pressed.connect(func() -> void:
		if _tool_controller != null:
			_tool_controller.tool_state.service_id = s_id
			_tool_controller.tool_state.set_mode(ToolState.Mode.SERVICE)
	)
	row.add_child(btn)
	_button_texts.append(label_text)


func _add_zone_button(row: HBoxContainer, label_text: String, z_type: int) -> void:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.pressed.connect(func() -> void:
		if _tool_controller != null:
			_tool_controller.tool_state.zone_type = z_type
			_tool_controller.tool_state.set_mode(ToolState.Mode.ZONE)
	)
	row.add_child(btn)
	_button_texts.append(label_text)


func _add_road_button(row: HBoxContainer, label_text: String, r_type: String) -> void:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.tooltip_text = "Road (does not carry power — run Power Lines separately)"
	btn.pressed.connect(func() -> void:
		if _tool_controller != null:
			_tool_controller.tool_state.road_type = r_type
			_tool_controller.tool_state.set_mode(ToolState.Mode.ROAD)
	)
	row.add_child(btn)
	_button_texts.append(label_text)


func _add_tool_button(row: HBoxContainer, label_text: String, mode: ToolState.Mode) -> void:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.toggle_mode = true
	btn.pressed.connect(func() -> void:
		if _tool_controller != null:
			_tool_controller.tool_state.set_mode(mode)
	)
	row.add_child(btn)
	_buttons[mode] = btn
	_button_texts.append(label_text)


func _on_mode_changed(new_mode: ToolState.Mode) -> void:
	for mode_key: Variant in _buttons.keys():
		var btn: Button = _buttons[mode_key] as Button
		btn.button_pressed = (int(mode_key) == new_mode)
