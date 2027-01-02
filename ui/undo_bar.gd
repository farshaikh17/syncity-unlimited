class_name UndoBar
extends CanvasLayer
## Bottom-right Daylight floating Undo button (and Redo beside it when there is something to redo).
## Keys: Ctrl+Z, Ctrl+Y or Ctrl+Shift+Z.

signal message(text: String)

var _world: SimWorld
var _plan_bar: PlanBar
var _undo_btn: Button
var _redo_btn: Button
var _undo_tip: String = ""
var _panel: PanelContainer
var _round: bool = false


func setup(p_world: SimWorld, p_plan_bar: PlanBar = null) -> void:
	if is_instance_valid(_plan_bar) and _plan_bar.history_changed.is_connected(_refresh):
		_plan_bar.history_changed.disconnect(_refresh)
	_plan_bar = p_plan_bar
	if _plan_bar != null:
		_plan_bar.history_changed.connect(_refresh)
	if _world != null and _world.undo_history != null and _world.undo_history.changed.is_connected(_refresh):
		_world.undo_history.changed.disconnect(_refresh)
	_world = p_world
	_build_ui()
	_world.undo_history.changed.connect(_refresh)
	_refresh()


func _planning() -> bool:
	return is_instance_valid(_plan_bar) and _plan_bar.plan != null


func do_undo() -> void:
	if _planning():
		_plan_bar._remove_last()
		_refresh()
		return
	if _world != null:
		message.emit(_world.undo_history.undo())
		_refresh()


func do_redo() -> void:
	if _planning():
		# PlanMode has no redo stack. Never redo a real-city action in a draft.
		message.emit("Redo is not available while planning. Build or discard the plan first.")
		return
	if _world != null:
		message.emit(_world.undo_history.redo())
		_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo or not visible or not (k.ctrl_pressed or k.meta_pressed):
		return
	if k.keycode == KEY_Z and not k.shift_pressed:
		do_undo()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_Y or (k.keycode == KEY_Z and k.shift_pressed):
		do_redo()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	if _undo_btn == null or _world == null:
		return
	var h: UndoHistory = _world.undo_history
	var planning: bool = _planning()
	_undo_btn.disabled = _plan_bar.plan.commands.is_empty() if planning else not h.can_undo()
	_redo_btn.disabled = planning or not h.can_redo()
	if _round:
		_undo_btn.modulate.a = 0.55 if _undo_btn.disabled else 1.0
		_redo_btn.modulate.a = 0.55 if _redo_btn.disabled else 1.0
	_redo_btn.visible = not planning and h.can_redo()
	var ucol: Control = _undo_btn.get_child(0) as Control
	ucol.modulate = Color(1, 1, 1, 0.45 if _undo_btn.disabled else 1.0)
	var count: int = _plan_bar.plan.commands.size() if planning else h.undo_count()
	_undo_tip = ("Remove the last planned change without changing the city (Ctrl+Z). %d step%s kept" if planning else "Take back the last road, zone, building or lane change and get its money back (Ctrl+Z). %d step%s kept") % [count, "" if count == 1 else "s"]


## The wheel look: Undo and Redo are small round bubbles, beside Map at the bottom left.
func make_round() -> void:
	if _panel == null:
		return
	if not _round:
		_round = true
		_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var frost: Node = _panel.get_node_or_null("FrostBacking")
		if frost != null:
			(frost as CanvasItem).visible = false
		_panel.anchor_left = 0.0
		_panel.anchor_right = 0.0
		_panel.grow_horizontal = Control.GROW_DIRECTION_END
		_panel.offset_left = 86.0
		_panel.offset_right = 86.0
		UiTheme.add_listener(make_round)
	for pair: Array in [[_undo_btn, "undo", "Undo"], [_redo_btn, "redo", "Redo"]]:
		var b: Button = pair[0] as Button
		for child: Node in b.get_children():
			if child is VBoxContainer and child.name != "Face":
				(child as CanvasItem).visible = false
		WheelStyle.round_button(b, 54.0, WheelStyle.ground(0.94), WheelStyle.wash(0.2))
		WheelStyle.round_face(b, str(pair[1]), str(pair[2]), WheelStyle.ink(), 22.0, 11)


func set_buttons_hidden(hidden: bool) -> void:
	if _panel != null:
		_panel.modulate.a = 0.0 if hidden else 1.0
		for b: Button in [_undo_btn, _redo_btn]:
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE if hidden else Control.MOUSE_FILTER_STOP


func _restyle() -> void:
	if _panel == null:
		return
	_panel.theme = UiTheme.get_theme()
	for btn: Button in [_undo_btn, _redo_btn] as Array[Button]:
		if not is_instance_valid(btn):
			continue
		var col: VBoxContainer = btn.get_child(0) as VBoxContainer
		(col.get_child(0) as ToolIcon).set_tint(UiTheme.TEXT)
		(col.get_child(1) as Label).add_theme_color_override("font_color", UiTheme.TEXT)
		btn.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.HOVER, UiTheme.RADIUS_BUTTON, 0))


func _build_ui() -> void:
	if _undo_btn != null:
		return
	layer = 3
	var edge: float = UiTheme.SCREEN_EDGE
	var pair: Array = UiTheme.make_frosted_panel(UiTheme.SPACE_8, UiTheme.SPACE_8, UiTheme.SPACE_8, UiTheme.SPACE_8, UiTheme.RADIUS_PANEL, false)
	_panel = pair[0] as PanelContainer
	var body: MarginContainer = pair[1] as MarginContainer
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_right = -edge
	_panel.offset_bottom = -edge
	add_child(_panel)

	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SPACE_4)
	body.add_child(box)

	_undo_btn = UiTheme.icon_button("undo", "Undo", do_undo, "", true, 24.0)
	_redo_btn = UiTheme.icon_button("redo", "Redo", do_redo, "", true, 24.0)
	for btn: Button in [_undo_btn, _redo_btn] as Array[Button]:
		btn.custom_minimum_size = Vector2(62, 46)
		UiTheme.flat(btn)
		UiTheme.attach_motion(btn, false)
	_redo_btn.visible = false
	DockTip.attach(_undo_btn, func() -> String: return _undo_tip)
	DockTip.attach(_redo_btn, func() -> String: return "Build it again (Ctrl+Y)")
	box.add_child(_undo_btn)
	box.add_child(_redo_btn)
	UiTheme.add_listener(_restyle)
	_restyle()
