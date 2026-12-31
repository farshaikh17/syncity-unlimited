class_name UndoBar
extends CanvasLayer
## Bottom-right Daylight floating Undo button (and Redo beside it when there is something to redo).
## Keys: Ctrl+Z, Ctrl+Y or Ctrl+Shift+Z.

signal message(text: String)

var _world: SimWorld
var _undo_btn: Button
var _redo_btn: Button
var _undo_tip: String = ""
var _panel: PanelContainer


func setup(p_world: SimWorld) -> void:
	if _world != null and _world.undo_history != null and _world.undo_history.changed.is_connected(_refresh):
		_world.undo_history.changed.disconnect(_refresh)
	_world = p_world
	_build_ui()
	_world.undo_history.changed.connect(_refresh)
	_refresh()


func do_undo() -> void:
	if _world != null:
		message.emit(_world.undo_history.undo())
		_refresh()


func do_redo() -> void:
	if _world != null:
		message.emit(_world.undo_history.redo())
		_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo or not (k.ctrl_pressed or k.meta_pressed):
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
	_undo_btn.disabled = not h.can_undo()
	_redo_btn.disabled = not h.can_redo()
	_redo_btn.visible = h.can_redo()
	var ucol: Control = _undo_btn.get_child(0) as Control
	ucol.modulate = Color(1, 1, 1, 0.45 if _undo_btn.disabled else 1.0)
	_undo_tip = "Take back the last road, zone, building or lane change and get its money back (Ctrl+Z). %d step%s kept" % [h.undo_count(), "" if h.undo_count() == 1 else "s"]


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
