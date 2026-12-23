class_name UndoBar
extends CanvasLayer
## Two small buttons, Undo and Redo, beside the Cheats button at the bottom right. Keys: Ctrl+Z, Ctrl+Y or Ctrl+Shift+Z.

signal message(text: String)

var _world: SimWorld
var _undo_btn: Button
var _undo_tip: String = ""
var _redo_btn: Button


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
	for btn: Button in [_undo_btn, _redo_btn] as Array[Button]:
		(btn.get_child(0) as Control).modulate = Color(1, 1, 1, 0.35 if btn.disabled else 1.0)
	_undo_tip = "Take back the last road, zone, building or lane change and get its money back (Ctrl+Z). %d step%s kept" % [h.undo_count(), "" if h.undo_count() == 1 else "s"]


func _build_ui() -> void:
	if _undo_btn != null:
		return
	layer = 3
	var box: HBoxContainer = HBoxContainer.new()
	box.theme = UiTheme.get_theme()
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_right = -54.0
	box.offset_bottom = -UiTheme.DESK_HEIGHT + 56.0
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	_undo_btn = UiTheme.icon_button("undo", "Undo", do_undo, "", true)
	_redo_btn = UiTheme.icon_button("redo", "Redo", do_redo, "", true)
	for btn: Button in [_undo_btn, _redo_btn] as Array[Button]:
		btn.custom_minimum_size = Vector2(42, 56)
		UiTheme.dock_button(btn)
	DockTip.attach(_undo_btn, func() -> String: return _undo_tip)
	DockTip.attach(_redo_btn, func() -> String: return "Build it again (Ctrl+Y)")
	box.add_child(_undo_btn)
	box.add_child(_redo_btn)
