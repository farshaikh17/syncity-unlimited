class_name WheelMenu
extends CanvasLayer
## The wheel: the Build button, the round menu of every tool, and the reminder of what is in hand.
## It replaces the side rail and drawer of BottomToolbar, which still holds the tools, prices, locks
## and drawing options; the wheel only asks it to pick one.

signal clicked()

const MAX_SIZE: float = 540.0
const TAB_ROOM: float = 96.0

var _toolbar: BottomToolbar
var _controller: ToolController
var _root: Control
var _build: Button
var _veil: ColorRect
var _ring: WheelRing
var _face: Control # pictures and words on the ring
var _middle: VBoxContainer
var _tabs: HFlowContainer
var _bar: PanelContainer
var _bar_row: HBoxContainer
var _catalogue: Dictionary = {}
var _group: String = "" # "" is the first ring
var _tab: int = 0
var _page: int = 0
var _at: Vector2 = Vector2(-1, -1) # where the wheel was asked for, or the middle
var _right_down: Vector2 = Vector2(-1, -1)
var _last_item: Dictionary = {}
var _glow_time: float = 0.0


func setup(p_toolbar: BottomToolbar, p_controller: ToolController) -> void:
	_toolbar = p_toolbar
	_controller = p_controller
	layer = 4
	_build_ui()
	close()
	if not _toolbar.wheel_wanted.is_connected(open_category):
		_toolbar.wheel_wanted.connect(open_category)
		_toolbar.tool_picked.connect(refresh_reminder.call_deferred)
		_controller.tool_state.mode_changed.connect(func(_mode: ToolState.Mode) -> void: refresh_reminder.call_deferred())
	refresh_reminder()


func is_open() -> bool:
	return _ring != null and _ring.visible


## Opens the first ring. `at` puts it under the pointer; the default is the middle of the screen.
func open(at: Vector2 = Vector2(-1, -1)) -> void:
	_at = at
	_group = ""
	_show()


func open_group(id: String, tab_name: String = "") -> void:
	_catalogue = WheelCatalogue.build()
	if not _catalogue.has(id):
		return
	_group = id
	_tab = 0
	_page = 0
	for i: int in (_catalogue[id] as Array).size():
		if str(_catalogue[id][i]["name"]) == tab_name:
			_tab = i
	_show()


## A number key, the T key or the guide asked for a toolbar category.
func open_category(category: String) -> void:
	var items: Array = BottomToolbar.ITEMS.get(category, []) as Array
	if items.is_empty():
		open()
		return
	var spot: Array = WheelCatalogue.place(category, str((items[0] as Dictionary)["label"]))
	_at = Vector2(-1, -1)
	open_group(str(spot[0]), str(spot[1]))


func close() -> void:
	if _ring == null:
		return
	_ring.visible = false
	_veil.visible = false
	_tabs.visible = false
	refresh_reminder()


## The Build button steps aside while a window or a building's pop-up is open.
func set_blocked(blocked: bool) -> void:
	if _build != null:
		_build.visible = not blocked


func back() -> void:
	if _group.is_empty():
		close()
	else:
		open(_at)


func _build_ui() -> void:
	if _root != null:
		return
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_veil = ColorRect.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.color = Color(0.01, 0.03, 0.07, 0.35)
	_veil.gui_input.connect(func(event: InputEvent) -> void:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click != null and click.pressed:
			if click.button_index == MOUSE_BUTTON_LEFT:
				close()
			elif click.button_index == MOUSE_BUTTON_RIGHT:
				back())
	_root.add_child(_veil)
	_ring = WheelRing.new()
	_ring.slice_hovered.connect(_preview)
	_ring.slice_pressed.connect(press_slice)
	_ring.back_pressed.connect(back)
	_root.add_child(_ring)
	_face = Control.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.add_child(_face)
	_middle = VBoxContainer.new()
	_middle.alignment = BoxContainer.ALIGNMENT_CENTER
	_middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_middle.add_theme_constant_override("separation", 2)
	_ring.add_child(_middle)
	_tabs = HFlowContainer.new()
	_tabs.alignment = FlowContainer.ALIGNMENT_CENTER
	_tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tabs.add_theme_constant_override("h_separation", 6)
	_tabs.add_theme_constant_override("v_separation", 6)
	_root.add_child(_tabs)
	_build = WheelStyle.button("", "main")
	_build.name = "BuildButton"
	_build.set_meta("label", "Build")
	_build.tooltip_text = "Build (B, or right-click the ground)"
	_build.anchor_left = 1.0
	_build.anchor_right = 1.0
	_build.anchor_top = 1.0
	_build.anchor_bottom = 1.0
	_build.offset_left = -102.0
	_build.offset_right = -14.0
	_build.offset_top = -170.0
	_build.offset_bottom = -82.0
	var words: VBoxContainer = VBoxContainer.new()
	words.name = "Words"
	words.set_anchors_preset(Control.PRESET_FULL_RECT)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 0)
	_build.add_child(words)
	_build.pressed.connect(func() -> void:
		clicked.emit()
		open())
	_root.add_child(_build)
	_bar = WheelStyle.panel(10.0)
	_bar.anchor_left = 0.5
	_bar.anchor_right = 0.5
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_bar)
	_bar_row = HBoxContainer.new()
	_bar_row.add_theme_constant_override("separation", 10)
	_bar.add_child(_bar_row)
	_style_build()
	UiTheme.add_listener(_restyle)


func _style_build() -> void:
	var color: Color = WheelStyle.accent()
	for state: String in ["normal", "pressed", "hover", "focus"]:
		var sb: StyleBoxFlat = WheelStyle.box(color.lightened(0.15) if state == "hover" else color, 44, 4.0)
		sb.set_border_width_all(3)
		sb.border_color = Color.WHITE
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 10
		_build.add_theme_stylebox_override(state, sb)
	var words: Node = _build.get_node("Words")
	for child: Node in words.get_children():
		child.queue_free()
		words.remove_child(child)
	var icon: ToolIcon = ToolIcon.create("roads", 34.0, WheelStyle.on_accent())
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	words.add_child(icon)
	var label: Label = WheelStyle.label("Build", 18, WheelStyle.on_accent(), true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(label)


func _restyle() -> void:
	if not is_instance_valid(_root):
		return
	_style_build()
	var sb: StyleBoxFlat = (_bar.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	sb.bg_color = WheelStyle.ground()
	_bar.add_theme_stylebox_override("panel", sb)
	if is_open():
		_show()
	refresh_reminder()


## The slices of the ring on screen: {name, price, item, lock} or {name, group} or {name, more}.
func slices() -> Array:
	var out: Array = []
	if _group.is_empty():
		for group: Dictionary in WheelCatalogue.GROUPS:
			if not (_catalogue.get(str(group["id"]), []) as Array).is_empty():
				out.append({"name": group["name"], "icon": group["icon"], "group": group["id"], "text": group["hint"]})
		out.append({"name": "Remove", "icon": "bulldoze", "remove": true, "text": "Knock things down. Drag over them."})
		return out
	var entries: Array = _catalogue[_group][_tab]["entries"] as Array
	for entry: Dictionary in WheelCatalogue.page(entries, _page):
		var item: Dictionary = entry["item"] as Dictionary
		var lock: String = _toolbar._lock_reason(item)
		out.append({"name": WheelCatalogue.plain_name(item), "item": item, "entry": entry, "lock": lock,
			"price": _toolbar._price_text(item)})
	if WheelCatalogue.page_count(entries) > 1:
		out.append({"name": "More", "icon": "next", "more": true,
			"text": "Page %d of %d" % [posmod(_page, WheelCatalogue.page_count(entries)) + 1, WheelCatalogue.page_count(entries)]})
	return out


func _show() -> void:
	_catalogue = WheelCatalogue.build()
	var area: Vector2 = _root.get_viewport_rect().size
	var tabbed: bool = not _group.is_empty() and (_catalogue[_group] as Array).size() > 1
	var room: float = TAB_ROOM if tabbed else 12.0
	var side: float = minf(MAX_SIZE, minf(area.x - 12.0, area.y - room - 64.0))
	var mid: Vector2 = _at if _at.x >= 0.0 else Vector2(area.x * 0.5, area.y * 0.5 - room * 0.4)
	mid.x = clampf(mid.x, side * 0.5 + 6.0, area.x - side * 0.5 - 6.0)
	mid.y = clampf(mid.y, side * 0.5 + 56.0, maxf(side * 0.5 + 56.0, area.y - side * 0.5 - room))
	_ring.size = Vector2(side, side)
	_ring.position = mid - _ring.size * 0.5
	var shown: Array = slices()
	_ring.count = shown.size()
	_ring.lit = -1
	_ring.current = -1
	_ring.glow = -1
	var wanted: String = _toolbar.glowing_category()
	for i: int in shown.size():
		if not _last_item.is_empty() and shown[i].get("item", {}) == _last_item:
			_ring.current = i
		if not wanted.is_empty() and str(shown[i].get("group", "")) == BottomToolbar.group_of_category(wanted):
			_ring.glow = i
	_ring.visible = true
	_veil.visible = true
	_bar.visible = false
	_ring.queue_redraw()
	_fill_face(shown)
	_preview(-1)
	_fill_tabs(mid, side, area)


func _fill_face(shown: Array) -> void:
	for child: Node in _face.get_children():
		_face.remove_child(child)
		child.queue_free()
	var side: float = _ring.size.x
	var wide: float = side * (0.19 if shown.size() > 5 else 0.24)
	for i: int in shown.size():
		var s: Dictionary = shown[i] as Dictionary
		var box: VBoxContainer = VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 0)
		box.size = Vector2(wide, side * 0.22)
		box.position = _ring.size * 0.5 + _ring.slice_centre(i) - box.size * 0.5
		var picture: Control = _picture(s, side * 0.13)
		picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(picture)
		var name: Label = WheelStyle.label(str(s["name"]), maxi(12, int(side * 0.031)), WheelStyle.ink(), true)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.max_lines_visible = 2
		name.custom_minimum_size.x = wide
		name.add_theme_constant_override("line_spacing", -3)
		box.add_child(name)
		var under: String = "Locked" if not str(s.get("lock", "")).is_empty() else str(s.get("price", ""))
		if not under.is_empty():
			var price: Label = WheelStyle.label(under, maxi(11, int(side * 0.024)), WheelStyle.dim())
			price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(price)
		if not str(s.get("lock", "")).is_empty():
			box.modulate.a = 0.45
		_face.add_child(box)


func _picture(s: Dictionary, side: float) -> Control:
	if s.has("item"):
		var picture: CardPicture = CardPicture.create(CardPicture.id_of(s["item"] as Dictionary))
		if picture.has_picture():
			picture.custom_minimum_size = Vector2(side * 1.15, side * 0.8)
			picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			return picture
		picture.free()
		return ToolIcon.create(str(WheelCatalogue.GROUPS[_group_index()]["icon"]), side * 0.6, WheelStyle.ink())
	return ToolIcon.create(str(s["icon"]), side * 0.6, WheelStyle.ink())


func _group_index() -> int:
	for i: int in WheelCatalogue.GROUPS.size():
		if str(WheelCatalogue.GROUPS[i]["id"]) == _group:
			return i
	return 0


## The middle says what the slice under the pointer is; with none, it offers the way back.
func _preview(index: int) -> void:
	for child: Node in _middle.get_children():
		_middle.remove_child(child)
		child.queue_free()
	var side: float = _ring.size.x
	var wide: float = side * 0.33
	var shown: Array = slices()
	var small: int = maxi(11, int(side * 0.025))
	_ring.lit = index
	_ring.queue_redraw()
	for i: int in _face.get_child_count():
		for child: Node in _face.get_child(i).get_children():
			if child is Label:
				(child as Label).add_theme_color_override("font_color", WheelStyle.on_accent() if i == index else WheelStyle.ink())
	if index < 0 or index >= shown.size():
		var back_button: Button = WheelStyle.button("Close" if _group.is_empty() else "Back", "quiet", small + 4)
		back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		back_button.pressed.connect(back)
		_middle.add_child(back_button)
		_middle_line("What do you want?" if _group.is_empty() else str(WheelCatalogue.GROUPS[_group_index()]["hint"]), small, WheelStyle.dim(), wide)
	else:
		var s: Dictionary = shown[index] as Dictionary
		_middle_line(str(s["name"]), int(side * 0.042), WheelStyle.ink(), wide, true)
		if s.has("item"):
			var item: Dictionary = s["item"] as Dictionary
			var lock: String = str(s["lock"])
			_middle_line(_toolbar._unlock_details(item) if not lock.is_empty() else str(item["text"]), small, WheelStyle.dim(), wide)
			_middle_line(str(s["price"]), small + 5, WheelStyle.accent(), wide, true)
			var def: Dictionary = _toolbar._get_def(item)
			if int(def.get("upkeep", 0)) > 0:
				_middle_line("%s a month" % UiTheme.money(int(def["upkeep"])), small, WheelStyle.dim(), wide)
		else:
			_middle_line(str(s.get("text", "")), small, WheelStyle.dim(), wide)
	_middle.size = Vector2(wide, side * 0.36)
	_middle.position = (_ring.size - _middle.size) * 0.5


func _middle_line(text: String, font_size: int, color: Color, wide: float, title: bool = false) -> void:
	if text.is_empty():
		return
	var line: Label = WheelStyle.label(text, font_size, color, title)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.max_lines_visible = 3
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.custom_minimum_size.x = wide
	_middle.add_child(line)


func _fill_tabs(mid: Vector2, side: float, area: Vector2) -> void:
	for child: Node in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	var list: Array = [] if _group.is_empty() else _catalogue[_group] as Array
	_tabs.visible = list.size() > 1
	if not _tabs.visible:
		return
	var wide: float = minf(720.0, area.x - 12.0)
	_tabs.size = Vector2(wide, 0)
	_tabs.position = Vector2(clampf(mid.x - wide * 0.5, 6.0, area.x - wide - 6.0), mid.y + side * 0.5 + 10.0)
	for i: int in list.size():
		var tab: Button = WheelStyle.button(str(list[i]["name"]), "chip_on" if i == _tab else "chip", 14)
		tab.set_meta("label", str(list[i]["name"]))
		tab.pressed.connect(func() -> void:
			clicked.emit()
			_tab = i
			_page = 0
			_show())
		_tabs.add_child(tab)


func press_slice(index: int) -> void:
	var shown: Array = slices()
	if index < 0 or index >= shown.size():
		return
	var s: Dictionary = shown[index] as Dictionary
	if s.has("group"):
		clicked.emit()
		open_group(str(s["group"]))
	elif s.has("more"):
		clicked.emit()
		_page += 1
		_show()
	elif s.has("remove"):
		clicked.emit()
		close()
		_toolbar.open_category("bulldoze")
		refresh_reminder()
	elif str(s["lock"]).is_empty():
		clicked.emit()
		var entry: Dictionary = s["entry"] as Dictionary
		_last_item = s["item"] as Dictionary
		close()
		_toolbar.pick(str(entry["category"]), int(entry["index"]))
		refresh_reminder()
	else:
		_preview(index)


## The small card that says what is in hand, with the ways out.
func refresh_reminder() -> void:
	if _bar == null or _controller == null:
		return
	for child: Node in _bar_row.get_children():
		_bar_row.remove_child(child)
		child.queue_free()
	var mode: ToolState.Mode = _controller.tool_state.mode
	var item: Dictionary = _toolbar.current_item()
	_bar.visible = mode != ToolState.Mode.NONE and not is_open()
	if not _bar.visible:
		return
	var removing: bool = mode == ToolState.Mode.BULLDOZE
	var title: String = "Remove" if removing else "Tool"
	var hint: String = "Drag over anything to knock it down" if removing else "Click the map"
	if not removing and not item.is_empty():
		title = WheelCatalogue.plain_name(item)
		var price: String = _toolbar._price_text(item)
		if not price.is_empty():
			title += "  ·  " + price
		if item.has("road") or item.has("zone") or item.has("waterfront"):
			hint = "Drag on the map to draw it"
		elif item.has("service"):
			hint = "Click the map to place it"
		var picture: CardPicture = CardPicture.create(CardPicture.id_of(item))
		if picture.has_picture():
			picture.custom_minimum_size = Vector2(60, 40)
			_bar_row.add_child(picture)
		else:
			picture.free()
	var words: VBoxContainer = VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.custom_minimum_size.x = 230.0
	words.add_child(WheelStyle.label(title, 19, WheelStyle.ink(), true))
	words.add_child(WheelStyle.label(hint + ". Right-click to stop.", 13, WheelStyle.dim()))
	_bar_row.add_child(words)
	var again: Button = WheelStyle.button("Back")
	again.set_meta("label", "Back")
	again.pressed.connect(func() -> void:
		clicked.emit()
		var spot: Array = [] if item.is_empty() else WheelCatalogue.place(_toolbar.get_open_category(), str(item["label"]))
		_controller.tool_state.set_mode(ToolState.Mode.NONE)
		_at = Vector2(-1, -1)
		if spot.is_empty():
			open()
		else:
			open_group(str(spot[0]), str(spot[1])))
	_bar_row.add_child(again)
	var stop: Button = WheelStyle.button("Stop", "main")
	stop.set_meta("label", "Stop")
	stop.pressed.connect(func() -> void:
		clicked.emit()
		_controller.tool_state.transit_stops.clear()
		_controller.tool_state.set_mode(ToolState.Mode.NONE))
	_bar_row.add_child(stop)


func _process(delta: float) -> void:
	if _bar == null or not visible:
		return
	# Stay clear of the drawing options at the bottom edge.
	var lift: float = _toolbar.options_height()
	_bar.offset_bottom = -maxf(56.0, lift + 8.0)
	_bar.offset_top = _bar.offset_bottom
	if not _toolbar.glowing_category().is_empty() and not is_open():
		_glow_time += delta
		_build.modulate = Color.WHITE.lerp(Color(1.0, 0.72, 0.25), 0.5 + 0.5 * sin(_glow_time * 5.0))
	else:
		_build.modulate = Color.WHITE


## A right click that did not drag (that pans the camera) opens the wheel where the pointer is.
func _unhandled_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_RIGHT or not visible or _controller == null:
		return
	if click.pressed:
		_right_down = click.position if _controller.tool_state.mode == ToolState.Mode.NONE else Vector2(-1, -1)
	elif _right_down.x >= 0.0 and click.position.distance_to(_right_down) < 6.0:
		_right_down = Vector2(-1, -1)
		open(click.position)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and visible and key.keycode == KEY_B and not (key.ctrl_pressed or key.alt_pressed or key.meta_pressed):
		if is_open():
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
