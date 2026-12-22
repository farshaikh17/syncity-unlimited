class_name BottomToolbar
extends CanvasLayer
## Bottom toolbar UI for selecting active build/inspect tools.

var _tool_controller: ToolController
var _utility_view: UtilityView
var _buttons: Dictionary = {}
var _bar: HBoxContainer


func setup(p_controller: ToolController, p_utility_view: UtilityView = null) -> void:
	_tool_controller = p_controller
	_utility_view = p_utility_view
	_build_ui()
	_tool_controller.tool_state.mode_changed.connect(_on_mode_changed)
	_on_mode_changed(_tool_controller.tool_state.mode)


func _build_ui() -> void:
	if _bar != null:
		return
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -680
	panel.offset_right = 680
	panel.offset_top = -54
	panel.offset_bottom = -10
	add_child(panel)

	_bar = HBoxContainer.new()
	_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(_bar)

	_add_tool_button("Inspect (1)", ToolState.Mode.NONE)
	_add_road_button("Street", "street")
	_add_road_button("Road", "road")
	_add_road_button("Avenue", "avenue")
	_add_zone_button("R-Low", Zones.Type.RESIDENTIAL_LOW)
	_add_zone_button("R-High", Zones.Type.RESIDENTIAL_HIGH)
	_add_zone_button("C-Low", Zones.Type.COMMERCIAL_LOW)
	_add_zone_button("I-Low", Zones.Type.INDUSTRIAL_LOW)
	_add_utility_button("Coal", "coal_plant")
	_add_utility_button("Line", "power_line")
	_add_utility_button("Water", "water_tower")
	_add_utility_button("Pipe", "water_pipe")
	_add_service_button("Police", "police_station")
	_add_service_button("Fire", "fire_station")
	_add_service_button("Clinic", "health_clinic")
	_add_service_button("School", "elementary_school")
	_add_service_button("Park", "park")
	var ug_btn: Button = Button.new()
	ug_btn.text = "Pipes"
	ug_btn.toggle_mode = true
	ug_btn.toggled.connect(func(on: bool) -> void:
		if _utility_view != null:
			_utility_view.set_underground_mode(on)
	)
	_bar.add_child(ug_btn)
	_add_tool_button("Bulldoze (4)", ToolState.Mode.BULLDOZE)


func _add_utility_button(label_text: String, u_id: String) -> void:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.pressed.connect(func() -> void:
		if _tool_controller != null:
			_tool_controller.tool_state.service_id = u_id
			_tool_controller.tool_state.set_mode(ToolState.Mode.UTILITY)
	)
	_bar.add_child(btn)


func _add_service_button(label_text: String, s_id: String) -> void:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.pressed.connect(func() -> void:
		if _tool_controller != null:
			_tool_controller.tool_state.service_id = s_id
			_tool_controller.tool_state.set_mode(ToolState.Mode.SERVICE)
	)
	_bar.add_child(btn)


func _add_zone_button(label_text: String, z_type: int) -> void:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.pressed.connect(func() -> void:
		if _tool_controller != null:
			_tool_controller.tool_state.zone_type = z_type
			_tool_controller.tool_state.set_mode(ToolState.Mode.ZONE)
	)
	_bar.add_child(btn)


func _add_road_button(label_text: String, r_type: String) -> void:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.pressed.connect(func() -> void:
		if _tool_controller != null:
			_tool_controller.tool_state.road_type = r_type
			_tool_controller.tool_state.set_mode(ToolState.Mode.ROAD)
	)
	_bar.add_child(btn)


func _add_tool_button(label_text: String, mode: ToolState.Mode) -> void:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.toggle_mode = true
	btn.pressed.connect(func() -> void:
		if _tool_controller != null:
			_tool_controller.tool_state.set_mode(mode)
	)
	_bar.add_child(btn)
	_buttons[mode] = btn


func _on_mode_changed(new_mode: ToolState.Mode) -> void:
	for mode_key: Variant in _buttons.keys():
		var btn: Button = _buttons[mode_key] as Button
		btn.button_pressed = (int(mode_key) == new_mode)
