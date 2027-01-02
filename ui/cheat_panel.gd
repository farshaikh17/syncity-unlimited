class_name CheatPanel
extends CanvasLayer
## The cheat menu, behind its own button at the bottom right. For relaxed play: money, power and water that never run out,
## everything unlocked, always-high demand, disasters on or off, buildings finished at once, and brushes for water
## and (when the world has deposits) coal, oil and ore. Nothing here is on in a new city.

signal brush_chosen()
signal brush_changed(active: bool)

const RESOURCES: Array = [["coal", "Coal"], ["oil", "Oil"], ["ore", "Ore"], ["farmland", "Farmland"]]

var _world: SimWorld
var _tools: WorldTools
var _buildings: BuildingView
var _camera_rig: CameraRig
var _button: Button
var _panel: PanelContainer
var _checks: Dictionary = {} # flag -> CheckBox
var _note: Label
var _eligibility: Label
var _actions: VBoxContainer
var _scroll: ScrollContainer
var _quiet_labels: Array[Label] = []
var _brush_box: VBoxContainer
var _brush_kind: String = ""
var _brush_radius: int = 3
var _stop_brush: Button


func setup(p_world: SimWorld, p_tools: WorldTools, p_buildings: BuildingView, p_camera_rig: CameraRig = null) -> void:
	cancel_deposit_brush()
	_world = p_world
	_camera_rig = p_camera_rig
	_tools = p_tools
	_buildings = p_buildings
	_build_ui()
	_sync()


func toggle_visible() -> void:
	if _panel == null:
		return
	if _panel.visible:
		close()
	else:
		_panel.show()
		_sync()


func is_open() -> bool:
	return _panel != null and _panel.visible


func close() -> void:
	cancel_deposit_brush()
	if _panel != null:
		_panel.visible = false


func has_deposits() -> bool:
	var d: Variant = _world.get("deposits") if _world != null else null
	return d != null and (d as Object).has_method("paint")


## The overlay and input owner use the same selection, not panel visibility.
func active_deposit_brush() -> String:
	return _brush_kind if visible else ""


func choose_deposit_brush(kind: String) -> void:
	if not ResourceSystem.KINDS.has(kind) or not has_deposits():
		return
	if _tools != null:
		_tools.set_none()
	_brush_kind = kind
	_stop_brush.disabled = false
	_note.text = "Click dry land to add %s. The coloured tiles show %s. Esc stops." % [kind, kind]
	brush_changed.emit(true)
	brush_chosen.emit()


func cancel_deposit_brush() -> void:
	if _brush_kind.is_empty():
		return
	_brush_kind = ""
	if _stop_brush != null:
		_stop_brush.disabled = true
	if _note != null:
		_note.text = "Brush put away."
	brush_changed.emit(false)


## Put a deposit where the player clicked. Only does anything when the world has deposits.
func paint_at(tile: Vector2i) -> bool:
	if _brush_kind == "" or not has_deposits():
		return false
	_world.cheats.used = true
	_update_eligibility()
	return bool((_world.get("deposits") as Object).call("paint", _brush_kind, tile, _brush_radius, 150.0))


func _unhandled_input(event: InputEvent) -> void:
	if active_deposit_brush().is_empty() or _camera_rig == null or not has_deposits():
		return
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		cancel_deposit_brush()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = (event as InputEventMouseButton).position
		var cam: Camera3D = _camera_rig.camera
		var t: Vector2i = TilePicking.ray_to_tile(cam.project_ray_origin(pos), cam.project_ray_normal(pos), _world.terrain)
		if t.x >= 0 and paint_at(t):
			_note.text = "%s added. Press Esc to stop." % _brush_kind.capitalize()
		else:
			_note.text = "Nothing added here. Choose dry land that is not full. Esc stops."
		# A click with this brush must not also select or place a building.
		get_viewport().set_input_as_handled()


func _sync() -> void:
	if _world == null or _checks.is_empty():
		return
	var c: Cheats = _world.cheats
	(_checks["unlimited_money"] as CheckBox).set_pressed_no_signal(c.unlimited_money)
	(_checks["unlimited_power"] as CheckBox).set_pressed_no_signal(c.unlimited_power)
	(_checks["unlimited_water"] as CheckBox).set_pressed_no_signal(c.unlimited_water)
	(_checks["high_demand"] as CheckBox).set_pressed_no_signal(c.high_demand)
	(_checks["disasters"] as CheckBox).set_pressed_no_signal(_world.wide.disasters.enabled)
	(_checks["lasting"] as CheckBox).set_pressed_no_signal(not _world.options.resources_run_out)
	_brush_box.visible = has_deposits()
	if _brush_kind.is_empty():
		_note.text = "Cheats used in this city." if c.has_used() else "No cheat has been used."
	_update_eligibility()


func _flag(flag: String, text: String) -> void:
	var cb: CheckBox = CheckBox.new()
	cb.text = text
	cb.toggled.connect(func(on: bool) -> void:
		_world.cheats.set_flag(_world, flag, on)
		_sync())
	_checks[flag] = cb
	_actions.add_child(cb)


func _build_ui() -> void:
	if _panel != null:
		return
	layer = 6
	visibility_changed.connect(func() -> void:
		if not visible:
			cancel_deposit_brush())
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	_button = UiTheme.icon_button("cheats", "Cheats", toggle_visible, "")
	DockTip.attach(_button, func() -> String: return "" if _panel.visible else "Cheats — unlimited money, resources and more")
	UiTheme.dock_button(_button)
	_button.anchor_left = 1.0
	_button.anchor_right = 1.0
	_button.anchor_top = 1.0
	_button.anchor_bottom = 1.0
	_button.offset_left = -40.0
	_button.offset_right = -8.0
	_button.offset_top = -UiTheme.DESK_HEIGHT + 12.0
	_button.offset_bottom = -UiTheme.DESK_HEIGHT + 44.0
	_button.visible = false
	root.add_child(_button)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_left = -438.0
	_panel.offset_right = -10.0
	_panel.offset_top = UiTheme.WINDOW_TOP
	_panel.offset_bottom = UiTheme.WINDOW_TOP
	_panel.visible = false
	root.add_child(_panel)
	_panel.minimum_size_changed.connect(func() -> void:
		if _panel.visible:
			_fit_panel.call_deferred())
	_panel.visibility_changed.connect(func() -> void:
		if _panel.visible:
			_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))
			_fit_panel.call_deferred())
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SPACE_6)
	box.custom_minimum_size = Vector2(400, 0)
	_panel.add_child(box)
	var title: Label = UiTheme.label("Cheats", UiTheme.FONT_TITLE_SMALL)
	title.remove_theme_color_override("font_color")
	var header: HBoxContainer = HBoxContainer.new()
	box.add_child(header)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button: Button = UiTheme.close_button(close)
	close_button.name = "CloseCheats"
	header.add_child(close_button)
	WheelStyle.band_header(header, title, close_button)
	_eligibility = UiTheme.label("", UiTheme.FONT_BODY, UiTheme.WARN)
	_eligibility.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_eligibility)
	_note = _quiet_label("", 13)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_note)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_actions = VBoxContainer.new()
	_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_actions.add_theme_constant_override("separation", UiTheme.SPACE_6)
	_scroll.add_child(_actions)
	_resize_scroll()
	if is_inside_tree():
		get_viewport().size_changed.connect(_resize_scroll)
	var money: HBoxContainer = HBoxContainer.new()
	for amount: int in [100_000, 1_000_000, 10_000_000]:
		money.add_child(UiTheme.button("+" + UiTheme.money(amount), func() -> void:
			_world.cheats.add_money(_world, amount)
			_sync()))
	_actions.add_child(money)
	_flag("unlimited_money", "Unlimited money")
	_flag("unlimited_power", "Power never runs short")
	_flag("unlimited_water", "Water never runs short")
	_flag("high_demand", "Always high demand")
	var dis: CheckBox = CheckBox.new()
	dis.text = "Disasters happen"
	dis.toggled.connect(func(on: bool) -> void:
		_world.cheats.set_disasters(_world, on)
		_sync())
	_checks["disasters"] = dis
	_actions.add_child(dis)
	_actions.add_child(UiTheme.button("Clear slums, homes for everyone", func() -> void:
		_world.cheats.used = true
		_world.housing.clear(_world)
		_world.slums.clear()
		_update_eligibility()
		_note.text = "Everyone has a home again. They can lose it again if nothing changes."))
	_actions.add_child(UiTheme.button("Unlock everything", func() -> void:
		_world.cheats.unlock_everything(_world)
		_update_eligibility()
		_note.text = "Everything is unlocked."))
	_actions.add_child(UiTheme.button("Finish all building at once", func() -> void:
		_world.cheats.used = true
		_update_eligibility()
		if _buildings != null:
			_buildings.finish_construction()))
	var water: HBoxContainer = HBoxContainer.new()
	water.add_child(_quiet_label("Dig a", 15))
	water.add_child(UiTheme.button("Pond", func() -> void: _use_terrain(TerrainTools.Tool.LAKE), "Click the map to dig a lake"))
	water.add_child(UiTheme.button("River", func() -> void: _use_terrain(TerrainTools.Tool.RIVER), "Drag on the map to dig a river"))
	_actions.add_child(water)
	_brush_box = VBoxContainer.new()
	_brush_box.add_theme_constant_override("separation", UiTheme.SPACE_4)
	var res: HBoxContainer = HBoxContainer.new()
	res.add_child(_quiet_label("Add", 15))
	for pair: Array in RESOURCES:
		var kind: String = str(pair[0])
		res.add_child(UiTheme.button(str(pair[1]), choose_deposit_brush.bind(kind)))
	_brush_box.add_child(res)
	_stop_brush = UiTheme.button("Stop painting", cancel_deposit_brush)
	_stop_brush.disabled = true
	_brush_box.add_child(_stop_brush)
	var lasting: CheckBox = CheckBox.new()
	lasting.text = "Coal, oil and ore never run out"
	lasting.toggled.connect(func(on: bool) -> void:
		_world.cheats.set_resources_lasting(_world, on)
		_sync())
	_checks["lasting"] = lasting
	_brush_box.add_child(lasting)
	_brush_box.add_child(UiTheme.button("Fill the ground again", func() -> void:
		_world.cheats.used = true
		_world.deposits.refill()
		_update_eligibility()
		_note.text = "Coal, oil and ore are back as they were at the start.", "Puts back the coal, oil and ore your mines and wells took out"))
	_actions.add_child(_brush_box)
	UiTheme.add_listener(_refresh_label_colours)
	tree_exited.connect(func() -> void: UiTheme.remove_listener(_refresh_label_colours))


func _update_eligibility() -> void:
	_eligibility.text = ("New achievements are permanently disabled in this city. Previously earned achievements stay." if _world.cheats.has_used()
		else "Using any cheat permanently blocks new achievements in this city. Previously earned achievements stay.")


func _resize_scroll() -> void:
	var height: float = get_viewport().get_visible_rect().size.y if is_inside_tree() else 720.0
	_scroll.custom_minimum_size.y = clampf(height - UiTheme.TOP_HEIGHT - UiTheme.DESK_HEIGHT - 165.0, 150.0, 510.0)
	_fit_panel.call_deferred()


## Wrapped labels get their real line count after the hidden panel opens.
func _fit_panel() -> void:
	if _panel != null and _panel.visible:
		_panel.size = _panel.get_combined_minimum_size()


func _quiet_label(text: String, font_size: int) -> Label:
	var label: Label = UiTheme.label(text, font_size, UiTheme.MUTED)
	_quiet_labels.append(label)
	return label


func _refresh_label_colours() -> void:
	_eligibility.add_theme_color_override("font_color", UiTheme.WARN)
	for label: Label in _quiet_labels:
		label.add_theme_color_override("font_color", UiTheme.MUTED)


func _use_terrain(tool_id: int) -> void:
	cancel_deposit_brush()
	if _tools != null:
		_world.cheats.used = true
		_tools.use_terrain(tool_id, _brush_radius)
		_update_eligibility()

## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel
