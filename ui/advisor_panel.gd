class_name AdvisorPanel
extends CanvasLayer
## The advisors down the left side. A face shows up when something needs attention; the round button brings out all seven. Click one for specific advice,
## with a button to look at the place and another to open the right build tool.

signal look_requested(tile: Vector2i)
signal tool_requested(category: String, item_label: String)
signal budget_requested()

const MOOD_COLORS: Array[Color] = [Color(0.46, 0.84, 0.52), Color(0.45, 0.70, 0.95), Color(1.0, 0.77, 0.32), Color(1.0, 0.42, 0.36)]
const MOOD_WORDS: Array[String] = ["All is well", "Something to know", "Needs attention", "Urgent"]

var advice: Array[Dictionary] = []

var _world: SimWorld
var _faces: Array[AdvisorFace] = []
var _panel: PanelContainer
var _title: Label
var _list: VBoxContainer
var _open_id: int = -1
var _due: bool = false # a new month: ask the advisors again as soon as a frame has room
var _column: VBoxContainer
var _all: Button
var _scroll: ScrollContainer


func setup(p_world: SimWorld) -> void:
	_world = p_world
	_build_ui()
	_world.month_passed.connect(func(_m: int, _t: int) -> void: _due = true)
	refresh()


func _process(_delta: float) -> void:
	if _due and FrameShare.claim():
		refresh()


func refresh() -> void:
	_due = false
	if _world == null:
		return
	advice = Advisors.advise(_world)
	for i: int in range(_faces.size()):
		_faces[i].mood = Advisors.mood_of(advice, i)
		_faces[i].queue_redraw()
	_show_faces()
	if _open_id >= 0:
		_show_advisor(_open_id)


## At most this many faces stay on the city, the most urgent ones first.
const FACES_SHOWN: int = 3


func _show_faces() -> void:
	var worried: Array[AdvisorFace] = _faces.filter(func(f: AdvisorFace) -> bool: return f.mood >= 2)
	worried.sort_custom(func(a: AdvisorFace, b: AdvisorFace) -> bool: return a.mood > b.mood or (a.mood == b.mood and a.advisor < b.advisor))
	worried = worried.slice(0, FACES_SHOWN)
	for i: int in range(_faces.size()):
		_faces[i].visible = _all.button_pressed or worried.has(_faces[i]) or i == _open_id


func toggle(id: int) -> void:
	if _open_id == id:
		_close()
	else:
		_show_advisor(id)


func is_open() -> bool:
	return _panel != null and _panel.visible


func advice_for(id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a: Dictionary in advice:
		if int(a["advisor"]) == id:
			out.append(a)
	return out


## Category and label of the toolbar card that builds this thing, or an empty array.
static func toolbar_card(tool: String) -> Array[String]:
	if tool.is_empty():
		return []
	for cat_v: Variant in BottomToolbar.ITEMS.keys():
		for item: Dictionary in (BottomToolbar.ITEMS[cat_v] as Array):
			if str(item.get("service", item.get("road", ""))) == tool:
				return [str(cat_v), str(item["label"])]
	return []


func _close() -> void:
	_open_id = -1
	_panel.visible = false
	_show_faces()


func _show_advisor(id: int) -> void:
	_open_id = id
	_panel.visible = true
	_show_faces()
	var items: Array[Dictionary] = advice_for(id)
	var mood: int = Advisors.mood_of(advice, id)
	_title.text = "%s, %s" % [Advisors.NAMES[id], Advisors.TITLES[id]]
	_title.add_theme_color_override("font_color", MOOD_COLORS[mood])
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_list.add_child(UiTheme.label(MOOD_WORDS[mood], 13, MOOD_COLORS[mood]))
	if items.is_empty():
		_list.add_child(_wrapped("I have nothing to report yet. Build something and ask me again."))
	var tall: float = 40.0
	for a: Dictionary in items:
		_list.add_child(_advice_row(a))
		tall += float(str(a["text"]).length() / 40 + 1) * 20.0 + 52.0
	# Wrapped text has no height until it is on screen, so the space is worked out from the length of the words.
	_scroll.custom_minimum_size.y = clampf(tall, 90.0, 430.0)


func _advice_row(a: Dictionary) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.add_child(_wrapped(str(a["text"])))
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	var tile: Vector2i = a["tile"] as Vector2i
	if tile != Advisors.NO_PLACE:
		buttons.add_child(UiTheme.button("Show me", func() -> void: look_requested.emit(tile)))
	var tool: String = str(a["tool"])
	if tool == "budget":
		buttons.add_child(UiTheme.button("Open budget", func() -> void: budget_requested.emit()))
	else:
		var card: Array[String] = toolbar_card(tool)
		if not card.is_empty():
			buttons.add_child(UiTheme.button("Pick the %s" % card[1], func() -> void: tool_requested.emit(card[0], card[1])))
	if buttons.get_child_count() > 0:
		box.add_child(buttons)
	var sep: HSeparator = HSeparator.new()
	box.add_child(sep)
	return box


func _wrapped(text: String) -> Label:
	var l: Label = UiTheme.label(text, 14)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	return l


func _build_ui() -> void:
	if _column != null:
		return
	layer = 2
	var root: Control = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 6)
	_column.position = Vector2(8, UiTheme.WINDOW_TOP)
	root.add_child(_column)
	for i: int in range(Advisors.NAMES.size()):
		var face: AdvisorFace = AdvisorFace.new()
		face.advisor = i
		face.tooltip_text = "%s, %s" % [Advisors.NAMES[i], Advisors.TITLES[i]]
		face.custom_minimum_size = Vector2(46, 46)
		face.gui_input.connect(func(ev: InputEvent) -> void:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				toggle(i))
		_column.add_child(face)
		_faces.append(face)
	_all = UiTheme.icon_button("people", "Advisers", func() -> void: _show_faces(), "Show all seven advisers")
	_all.toggle_mode = true
	_all.custom_minimum_size = Vector2(46, 30)
	_column.add_child(_all)
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.position = Vector2(62, UiTheme.WINDOW_TOP)
	root.add_child(_panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_panel.add_child(vb)
	var header: HBoxContainer = HBoxContainer.new()
	vb.add_child(header)
	_title = UiTheme.label("", 16)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	header.add_child(UiTheme.button("Close", _close))
	var scroll: ScrollContainer = ScrollContainer.new()
	_scroll = scroll
	scroll.custom_minimum_size = Vector2(330, 120)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel


func close() -> void:
	if _panel != null:
		_close()


## A round, hand-drawn face. Each advisor has their own hair, skin and extras. The mouth and ring show the mood.
class AdvisorFace extends Control:
	const SKIN: Array[Color] = [Color(0.55, 0.36, 0.26), Color(0.80, 0.60, 0.46), Color(0.70, 0.50, 0.36), Color(0.93, 0.78, 0.66), Color(0.86, 0.68, 0.50), Color(0.62, 0.43, 0.30), Color(0.90, 0.72, 0.58)]
	const HAIR: Array[Color] = [Color(0.10, 0.08, 0.07), Color(0.20, 0.20, 0.22), Color(0.07, 0.07, 0.08), Color(0.78, 0.62, 0.30), Color(0.12, 0.10, 0.09), Color(0.30, 0.18, 0.10), Color(0.45, 0.20, 0.10)]
	const SUIT: Array[Color] = [Color(0.20, 0.45, 0.62), Color(0.14, 0.20, 0.45), Color(0.90, 0.92, 0.94), Color(0.78, 0.42, 0.22), Color(0.95, 0.80, 0.25), Color(0.25, 0.55, 0.35), Color(0.55, 0.30, 0.55)]

	var advisor: int = 0
	var mood: int = 0

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color(0.06, 0.09, 0.12, 0.95))
		var ring: Color = AdvisorPanel.MOOD_COLORS[mood]
		draw_arc(c, r - 1.5, 0.0, TAU, 40, ring, 3.0, true)
		# Shoulders in the advisor's colour.
		var suit: PackedVector2Array = PackedVector2Array()
		for i: int in range(13):
			suit.append(c + Vector2.from_angle(lerpf(PI * 0.14, PI * 0.86, float(i) / 12.0)) * (r - 3.0))
		draw_colored_polygon(suit, SUIT[advisor])
		var face_c: Vector2 = c + Vector2(0, -r * 0.08)
		var fr: float = r * 0.50
		# Hair behind the head.
		match advisor:
			0, 2: draw_circle(face_c + Vector2(0, -fr * 0.1), fr * 1.15, HAIR[advisor])
			3: draw_circle(face_c + Vector2(0, -fr * 0.45), fr * 1.0, HAIR[advisor])
			6: draw_circle(face_c + Vector2(0, fr * 0.1), fr * 1.2, HAIR[advisor])
			_: pass
		draw_circle(face_c, fr, SKIN[advisor])
		# Hair on top.
		if advisor in [1, 4, 5]:
			draw_arc(face_c, fr * 1.02, PI * 1.05, PI * 1.95, 14, HAIR[advisor], fr * 0.5, true)
		elif advisor == 3:
			draw_arc(face_c, fr * 1.0, PI * 1.0, PI * 2.0, 14, HAIR[advisor], fr * 0.55, true)
		# Eyes.
		var eye_y: float = face_c.y - fr * 0.12
		var look: float = 1.0 if mood < 3 else 0.6
		draw_circle(Vector2(face_c.x - fr * 0.36, eye_y), fr * 0.10 * look, Color(0.1, 0.08, 0.08))
		draw_circle(Vector2(face_c.x + fr * 0.36, eye_y), fr * 0.10 * look, Color(0.1, 0.08, 0.08))
		if mood >= 2:
			var tilt: float = fr * (0.14 if mood == 3 else 0.06)
			draw_line(Vector2(face_c.x - fr * 0.56, eye_y - fr * 0.28 - tilt), Vector2(face_c.x - fr * 0.16, eye_y - fr * 0.28 + tilt), Color(0.12, 0.09, 0.08), 1.6)
			draw_line(Vector2(face_c.x + fr * 0.56, eye_y - fr * 0.28 - tilt), Vector2(face_c.x + fr * 0.16, eye_y - fr * 0.28 + tilt), Color(0.12, 0.09, 0.08), 1.6)
		# Glasses for two of them, a moustache for one.
		if advisor in [0, 2]:
			draw_arc(Vector2(face_c.x - fr * 0.36, eye_y), fr * 0.26, 0.0, TAU, 14, Color(0.15, 0.15, 0.18), 1.4)
			draw_arc(Vector2(face_c.x + fr * 0.36, eye_y), fr * 0.26, 0.0, TAU, 14, Color(0.15, 0.15, 0.18), 1.4)
		if advisor == 5:
			draw_line(Vector2(face_c.x - fr * 0.3, face_c.y + fr * 0.25), Vector2(face_c.x + fr * 0.3, face_c.y + fr * 0.25), HAIR[advisor], 2.4)
		# Mouth: smile when well, flat when informing, frown when worried.
		var my: float = face_c.y + fr * 0.50
		var mw: float = fr * 0.36
		var pts: PackedVector2Array = PackedVector2Array()
		var curve: float = [fr * 0.22, fr * 0.02, -fr * 0.12, -fr * 0.25][mood]
		for i: int in range(9):
			var u: float = float(i) / 8.0
			pts.append(Vector2(face_c.x - mw + u * mw * 2.0, my + curve * (1.0 - pow(2.0 * u - 1.0, 2.0)) + (fr * 0.1 if mood < 2 else 0.0)))
		draw_polyline(pts, Color(0.25, 0.08, 0.08), 1.8, true)
