class_name WheelMenu
extends CanvasLayer
## The wheel: the Build button (drag it anywhere), the group bubbles round it, the round menu of
## every tool, and the reminder of what is in hand.
## It replaces the side rail and drawer of BottomToolbar, which still holds the tools, prices, locks
## and drawing options; the wheel only asks it to pick one.

signal clicked()
## The bubbles or the wheel came up or went away: other things on screen make room.
signal opened_changed(open: bool)

const MAX_SIZE: float = 392.0
const BUILD_SIZE: float = 66.0
const DRAG_START: float = 8.0
const HOLD_TIME: float = 0.5
const SPOT_FILE: String = "user://wheel.cfg"
const TAB_ROOM: float = 96.0

var _toolbar: BottomToolbar
var _controller: ToolController
var _root: Control
var _build: Button
var _veil: ColorRect
var _ring: WheelRing
var _face: Control # pictures and words on the ring
var _middle: Control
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
var _bubbles: WheelBubbles
var _spot: Vector2 = Vector2(0.95, 0.91) # middle of the Build button, as a share of the screen
var _press_at: Vector2 = Vector2.ZERO
var _grab: Vector2 = Vector2.ZERO
var _held: bool = false
var _dragged: bool = false
var _touch_at: Vector2 = Vector2(-1, -1)
var _touch_time: float = 0.0
var _was_open: bool = false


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


## True while the bubbles or the wheel are up.
func is_open() -> bool:
	return _ring != null and (_ring.visible or _bubbles.visible)


## The bubbles alone, round the Build button.
func show_bubbles() -> void:
	_catalogue = WheelCatalogue.build()
	_group = ""
	_ring.visible = false
	_tabs.visible = false
	_veil.color.a = 0.0
	_veil.visible = true
	_bar.visible = false
	_lay_bubbles()
	_announce()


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
	_bubbles.visible = false
	_bubbles.clear()
	refresh_reminder()
	_announce()


## The Build button steps aside while a window or a building's pop-up is open.
func set_blocked(blocked: bool) -> void:
	if _build != null:
		_build.visible = not blocked
		if blocked and is_open():
			close()


func back() -> void:
	if _group.is_empty() or not _ring.visible:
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
	_veil.color = Color(0.01, 0.03, 0.07, 0.12)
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
	_middle = Control.new()
	_middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.add_child(_middle)
	_tabs = HFlowContainer.new()
	_tabs.alignment = FlowContainer.ALIGNMENT_CENTER
	_tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tabs.add_theme_constant_override("h_separation", 6)
	_tabs.add_theme_constant_override("v_separation", 6)
	_root.add_child(_tabs)
	_bubbles = WheelBubbles.new()
	_bubbles.visible = false
	_bubbles.chosen.connect(_choose)
	_root.add_child(_bubbles)
	_build = Button.new()
	_build.name = "BuildButton"
	_build.focus_mode = Control.FOCUS_NONE
	_build.set_meta("label", "Build")
	_build.tooltip_text = "Build (B, or right-click the ground). Drag to move."
	_build.gui_input.connect(_drag_build)
	_build.pressed.connect(func() -> void:
		if _dragged:
			return # the button was moved, not pressed
		clicked.emit()
		if is_open():
			close()
		else:
			show_bubbles())
	_root.add_child(_build)
	_load_spot()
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
	_place_build()
	_root.resized.connect(func() -> void:
		_place_build()
		if is_open():
			close())
	UiTheme.add_listener(_restyle)


func _style_build() -> void:
	WheelStyle.round_button(_build, BUILD_SIZE, WheelStyle.accent(), Color.WHITE)
	WheelStyle.round_face(_build, "roads", "Build", WheelStyle.on_accent(), 28.0, 15)
	_build.size = Vector2(BUILD_SIZE, BUILD_SIZE)


## The middle of the Build button on screen, kept wholly inside it and clear of the top line
## and of the drawing options at the bottom.
func hub() -> Vector2:
	var area: Vector2 = _root.get_viewport_rect().size
	var half: float = BUILD_SIZE * 0.5
	var floor_room: float = _toolbar.options_height() if _toolbar != null else 0.0
	var at: Vector2 = _spot * area
	at.x = clampf(at.x, half + 8.0, maxf(half + 8.0, area.x - half - 8.0))
	at.y = clampf(at.y, half + 52.0, maxf(half + 52.0, area.y - half - 8.0 - floor_room))
	return at


func _place_build() -> void:
	if _build != null and _build.is_inside_tree():
		_build.position = hub() - Vector2(BUILD_SIZE, BUILD_SIZE) * 0.5


## Mouse and touch alike (a finger arrives as the left button): a move past a few pixels is a drag.
func _drag_build(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			_held = true
			_dragged = false
			_press_at = click.global_position
			_grab = hub() - click.global_position
		else:
			if _held and _dragged:
				_save_spot()
			_held = false
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion == null or not _held:
		return
	if not _dragged and motion.global_position.distance_to(_press_at) < DRAG_START:
		return
	if not _dragged and is_open():
		close()
	_dragged = true
	var area: Vector2 = _root.get_viewport_rect().size
	_spot = (motion.global_position + _grab) / area
	_spot = hub() / area
	_place_build()


func _load_spot() -> void:
	var file: ConfigFile = ConfigFile.new()
	if file.load(SPOT_FILE) == OK:
		_spot = file.get_value("build", "spot", _spot) as Vector2


func _save_spot() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("build", "spot", _spot)
	file.save(SPOT_FILE)


func _lay_bubbles() -> void:
	var current: String = _group
	if current.is_empty() and _controller.tool_state.mode == ToolState.Mode.BULLDOZE:
		current = "remove"
	var wanted: String = _toolbar.glowing_category()
	var glowing: String = "" if wanted.is_empty() else BottomToolbar.group_of_category(wanted)
	_bubbles.lay(WheelCatalogue.choices(_catalogue), hub(), _root.get_viewport_rect().size, current, glowing)


## A bubble, or a slice of the wheel of groups, was picked.
func _choose(choice: Dictionary) -> void:
	clicked.emit()
	if choice.has("remove"):
		close()
		_toolbar.open_category("bulldoze")
		refresh_reminder()
		return
	if not _ring.visible:
		_at = Vector2(-1, -1)
	open_group(str(choice["group"]))


func _announce() -> void:
	var open_now: bool = is_open()
	if open_now != _was_open:
		_was_open = open_now
		opened_changed.emit(open_now)


func _restyle() -> void:
	if not is_instance_valid(_root):
		return
	_style_build()
	var sb: StyleBoxFlat = (_bar.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	sb.bg_color = WheelStyle.ground()
	_bar.add_theme_stylebox_override("panel", sb)
	if _ring.visible:
		_show()
	elif is_open():
		show_bubbles()
	refresh_reminder()


## The slices of the ring on screen: {name, price, item, lock} or {name, group} or {name, more}.
func slices() -> Array:
	if _group.is_empty():
		return WheelCatalogue.choices(_catalogue)
	var out: Array = []
	var entries: Array = _catalogue[_group][_tab]["entries"] as Array
	for entry: Dictionary in WheelCatalogue.page(entries, _page):
		var item: Dictionary = entry["item"] as Dictionary
		var lock: String = _toolbar._lock_reason(item)
		out.append({"name": str(entry.get("name", WheelCatalogue.plain_name(item))), "item": item, "entry": entry, "lock": lock,
			"price": _toolbar._price_text(item)})
	if WheelCatalogue.page_count(entries) > 1:
		out.append({"name": "More", "icon": "more_next", "more": true,
			"text": "Page %d of %d" % [posmod(_page, WheelCatalogue.page_count(entries)) + 1, WheelCatalogue.page_count(entries)]})
	return out


func _show() -> void:
	_catalogue = WheelCatalogue.build()
	var area: Vector2 = _root.get_viewport_rect().size
	var tabbed: bool = not _group.is_empty() and (_catalogue[_group] as Array).size() > 1
	var room: float = TAB_ROOM if tabbed else 12.0
	var side: float = minf(MAX_SIZE, minf(area.x - 12.0, area.y - room - 64.0))
	var mid: Vector2 = _at if _at.x >= 0.0 else Vector2(area.x * 0.44, area.y * 0.52)
	mid = _keep_clear(mid, side, room, area)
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
	_veil.color.a = 0.12
	_veil.visible = true
	_bar.visible = false
	_lay_bubbles()
	_announce()
	_ring.queue_redraw()
	_fill_face(shown)
	_preview(-1)
	_fill_tabs(mid, side, area)


## On screen, and off the bubbles where there is room to be.
func _keep_clear(mid: Vector2, side: float, room: float, area: Vector2) -> Vector2:
	var half: float = side * 0.5
	var low: Vector2 = Vector2(half + 6.0, half + 52.0)
	var high: Vector2 = Vector2(maxf(low.x, area.x - half - 6.0), maxf(low.y, area.y - half - room))
	mid = mid.clamp(low, high)
	var at: Vector2 = hub()
	var strips: Array[Rect2] = WheelBubbles.strips(WheelCatalogue.choices(_catalogue).size(), at, area)
	var row: Rect2 = strips[0].grow(8.0)
	var column: Rect2 = strips[1].grow(8.0)
	if Rect2(mid - Vector2(half, half), Vector2(side, side)).intersects(column):
		mid.x = column.position.x - half if at.x > area.x * 0.5 else column.end.x + half
	if Rect2(mid - Vector2(half, half), Vector2(side, side)).intersects(row):
		mid.y = row.position.y - half if at.y > area.y * 0.5 else row.end.y + half
	return mid.clamp(low, high)


func _fill_face(shown: Array) -> void:
	for child: Node in _face.get_children():
		_face.remove_child(child)
		child.queue_free()
	var side: float = _ring.size.x
	var wide: float = side * (0.21 if shown.size() > 5 else 0.26)
	for i: int in shown.size():
		var s: Dictionary = shown[i] as Dictionary
		var box: VBoxContainer = VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 0)
		box.size = Vector2(wide, side * 0.22)
		box.position = _ring.size * 0.5 + _ring.slice_centre(i) - box.size * 0.5
		var picture: Control = _picture(s, side * 0.115)
		picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(picture)
		var name: Label = WheelStyle.label(str(s["name"]), WheelStyle.size_to_fit(str(s["name"]), maxi(12, int(side * 0.034)), wide, 2, true), WheelStyle.ink(), true)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.custom_minimum_size.x = wide
		name.add_theme_constant_override("line_spacing", -3)
		box.add_child(name)
		var under: String = "Locked" if not str(s.get("lock", "")).is_empty() else str(s.get("price", "")).trim_suffix("/tile")
		if not under.is_empty():
			var price: Label = WheelStyle.label(under, maxi(11, int(side * 0.028)), WheelStyle.dim())
			price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(price)
		if not str(s.get("lock", "")).is_empty():
			box.modulate.a = 0.45
		_face.add_child(box)


func _picture(s: Dictionary, side: float) -> Control:
	if s.has("item") and RoadSwatch.fits(s["item"] as Dictionary):
		return RoadSwatch.create(str((s["item"] as Dictionary)["road"]), side * 1.05, (s["item"] as Dictionary).has("one_way"))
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


## The middle says what the slice under the pointer is (or the tool in hand); with neither, the way back.
## Tapping the middle always goes back.
func _preview(index: int) -> void:
	for child: Node in _middle.get_children():
		_middle.remove_child(child)
		child.queue_free()
	var side: float = _ring.size.x
	var shown: Array = slices()
	var small: int = maxi(11, int(side * 0.029))
	_ring.lit = index
	_ring.queue_redraw()
	var chosen: int = index if index >= 0 else _ring.current
	for i: int in _face.get_child_count():
		for child: Node in _face.get_child(i).get_children():
			if child is Label:
				(child as Label).add_theme_color_override("font_color", WheelStyle.on_accent() if i == chosen else WheelStyle.ink())
	var back_words: String = "Close" if _group.is_empty() else "Back"
	# Every line of the middle is laid out by WheelStyle.circle_stack: clear room on both sides at its own height, long names on two lines.
	var items: Array[Dictionary] = []
	var colours: Array[Color] = []
	if chosen < 0 or chosen >= shown.size():
		var back_button: Button = WheelStyle.button(back_words, "quiet", small + 4)
		back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		back_button.pressed.connect(back)
		items.append({"fixed": back_button.get_combined_minimum_size(), "node": back_button})
		colours.append(Color.WHITE)
		_stack_line(items, colours, "What do you want?" if _group.is_empty() else str(WheelCatalogue.GROUPS[_group_index()]["hint"]), small, WheelStyle.dim())
	else:
		var s: Dictionary = shown[chosen] as Dictionary
		_stack_line(items, colours, str(s["name"]), int(side * 0.054), WheelStyle.ink(), true)
		if s.has("item"):
			var item: Dictionary = s["item"] as Dictionary
			var lock: String = str(s["lock"])
			_stack_line(items, colours, _toolbar._unlock_details(item) if not lock.is_empty() else WheelCatalogue.plain_text(item, _toolbar._get_def(item)), small, WheelStyle.dim(), false, 1)
			_stack_line(items, colours, str(s["price"]).replace("/tile", " a tile"), small + 6, WheelStyle.accent(), true)
			var def: Dictionary = _toolbar._get_def(item)
			if int(def.get("upkeep", 0)) > 0:
				_stack_line(items, colours, "%s a month" % UiTheme.money(int(def["upkeep"])), small, WheelStyle.dim(), false, 2)
		else:
			_stack_line(items, colours, str(s.get("text", "")), small, WheelStyle.dim())
		_stack_line(items, colours, "‹ " + back_words, small + 2, WheelStyle.ink(), true)
	var diameter: float = side * WheelRing.INNER - 12.0
	var fit: Dictionary = WheelStyle.circle_stack(items, diameter)
	var kept: Array = fit["items"] as Array
	# Each line is put where the layout worked it out, so what was measured is what is drawn.
	var y: float = 0.0
	for i: int in kept.size():
		var it: Dictionary = kept[i] as Dictionary
		var w: float = float((fit["widths"] as Array)[i])
		var h: float = float((fit["heights"] as Array)[i])
		if it.has("node"):
			var node: Control = it["node"] as Control
			_middle.add_child(node)
			node.size = it["fixed"] as Vector2
			node.position = Vector2((diameter - node.size.x) * 0.5, y)
		else:
			var line: Label = WheelStyle.label(str(it["text"]), int((fit["sizes"] as Array)[i]), it["colour"] as Color, bool(it.get("title", false)), bool(it.get("strong", false)))
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.add_theme_constant_override("line_spacing", 0)
			_middle.add_child(line)
			line.size = Vector2(w, h)
			line.position = Vector2((diameter - w) * 0.5, y)
		y += h + 2.0
	_middle.size = Vector2(diameter, maxf(1.0, -2.0 * float(fit["top"])))
	_middle.position = (_ring.size - _middle.size) * 0.5


func _stack_line(items: Array[Dictionary], colours: Array[Color], text: String, font_size: int, color: Color, title: bool = false, optional: int = 0) -> void:
	if text.is_empty():
		return
	items.append({"text": text, "size": font_size, "title": title, "optional": optional, "colour": color})
	colours.append(color)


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
	if s.has("group") or s.has("remove"):
		_choose(s)
	elif s.has("more"):
		clicked.emit()
		_page += 1
		_show()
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
	_place_build()
	if _touch_at.x >= 0.0:
		_touch_time += delta
		if _touch_time >= HOLD_TIME:
			var at: Vector2 = _touch_at
			_touch_at = Vector2(-1, -1)
			open(at)
	if not _toolbar.glowing_category().is_empty() and not is_open():
		_glow_time += delta
		_build.modulate = Color.WHITE.lerp(Color(1.0, 0.72, 0.25), 0.5 + 0.5 * sin(_glow_time * 5.0))
	else:
		_build.modulate = Color.WHITE


## A right click that did not drag (that pans the camera) opens the wheel where the pointer is.
func _unhandled_input(event: InputEvent) -> void:
	# A long press on touch is the right click of a finger.
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null:
		_touch_at = touch.position if touch.pressed and touch.index == 0 and visible and _controller != null and _controller.tool_state.mode == ToolState.Mode.NONE else Vector2(-1, -1)
		_touch_time = 0.0
		return
	var slide: InputEventScreenDrag = event as InputEventScreenDrag
	if slide != null:
		if slide.position.distance_to(_touch_at) > 12.0:
			_touch_at = Vector2(-1, -1)
		return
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


## A small drawing of a road seen from above: its lanes, and trees down the middle where it has them.
class RoadSwatch extends Control:
	const SHAPES: Dictionary = {"street": [2, false], "road": [2, false], "avenue": [4, true],
		"boulevard": [6, true], "grand_boulevard": [8, true], "highway": [4, true], "expressway": [8, true]}
	var _lanes: int = 2
	var _median: bool = false
	var _one_way: bool = false

	static func fits(item: Dictionary) -> bool:
		return item.has("road") and SHAPES.has(str(item["road"])) and not item.has("level")

	static func create(road: String, wide: float, one_way: bool = false) -> RoadSwatch:
		var out: RoadSwatch = RoadSwatch.new()
		out._one_way = one_way
		out._lanes = int(SHAPES[road][0])
		out._median = bool(SHAPES[road][1])
		out.custom_minimum_size = Vector2(wide, wide * 0.68)
		out.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return out

	func _draw() -> void:
		var box: Vector2 = custom_minimum_size
		var start: float = (size.x - box.x) * 0.5
		draw_rect(Rect2(start, 0, box.x, box.y), Color("#7c9a55"))
		var kerb: float = box.y * 0.1
		draw_rect(Rect2(start, kerb, box.x, box.y - kerb * 2.0), Color("#c9c4b4"))
		var tar: Rect2 = Rect2(start, kerb + 2.0, box.x, box.y - kerb * 2.0 - 4.0)
		draw_rect(tar, Color("#3b3f46"))
		var middle: float = tar.position.y + tar.size.y * 0.5
		var lane: float = tar.size.y / float(_lanes)
		for i: int in range(1, _lanes):
			if i * 2 != _lanes:
				draw_dashed_line(Vector2(start, tar.position.y + lane * i), Vector2(start + box.x, tar.position.y + lane * i), Color("#f2efe4"), 1.0, box.x / 8.0)
		if _one_way:
			# Both lanes run the same way: a dashed line between them and an arrow on each.
			draw_dashed_line(Vector2(start, middle), Vector2(start + box.x, middle), Color("#f2efe4"), 1.0, box.x / 8.0)
			for row: float in [middle - tar.size.y * 0.25, middle + tar.size.y * 0.25]:
				var head: float = tar.size.y * 0.16
				var tip: float = start + box.x * 0.68
				draw_line(Vector2(start + box.x * 0.3, row), Vector2(tip - head, row), Color("#f2efe4"), 2.0)
				draw_colored_polygon(PackedVector2Array([Vector2(tip - head, row - head), Vector2(tip, row), Vector2(tip - head, row + head)]), Color("#f2efe4"))
		elif _median:
			draw_rect(Rect2(start, middle - 2.5, box.x, 5.0), Color("#5e8a46"))
			for t: int in 4:
				draw_circle(Vector2(start + box.x * (0.14 + 0.24 * t), middle), 3.0, Color("#2f6b33"))
		else:
			draw_line(Vector2(start, middle), Vector2(start + box.x, middle), Color("#f0b429"), 1.6)
