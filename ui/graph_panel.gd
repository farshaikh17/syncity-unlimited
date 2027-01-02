class_name GraphPanel
extends CanvasLayer
## Graphs of how the city has changed: every statistic the simulation keeps, over 1, 10 or 100 years.
## Click a statistic on the left; hover the chart to read any month.

const RANGES: Array[Dictionary] = [
	{"label": "1 year", "months": 12},
	{"label": "10 years", "months": 120},
	{"label": "100 years", "months": 0},
]
const MONEY_STATS: Array[String] = ["funds", "net", "taxes", "costs"]
const PERCENT_STATS: Array[String] = ["unemployment", "traffic"]
const GROUP_COLORS: Dictionary = {
	"People": Color(0.46, 0.78, 0.95), "Work": Color(0.95, 0.76, 0.30), "Money": Color(0.55, 0.88, 0.50), "City": Color(0.86, 0.62, 0.95),
}

signal warning_location_requested(tile: Vector2i)

var _world: SimWorld
var _panel: PanelContainer
var _chart: Chart
var _stat: String = "population"
var _range: int = 0
var _list: VBoxContainer
var _stat_scroll: ScrollContainer
var _title: Label
var _summary: Label
var _rows: Dictionary = {} # stat -> {"button", "value", "spark"}
var _range_buttons: Array[Button] = []
var _graphs: HBoxContainer
var _timeline: ScrollContainer
var _timeline_list: VBoxContainer
var _timeline_button: Button
var _news_first: bool = false
var _warnings_only: bool = false


func setup(p_world: SimWorld) -> void:
	if _world != null and _world.history.warning_recorded.is_connected(_on_warning_recorded):
		_world.history.warning_recorded.disconnect(_on_warning_recorded)
	_world = p_world
	_warnings_only = false
	_world.history.warning_recorded.connect(_on_warning_recorded)
	_build_ui()
	_panel.visible = false
	if not _world.month_passed.is_connected(_on_month):
		_world.month_passed.connect(_on_month)


func _on_month(_m: int, _t: int) -> void:
	if _panel.visible:
		refresh()


func toggle_visible() -> void:
	if _panel == null:
		return
	_panel.visible = not _panel.visible
	if _panel.visible:
		refresh()


func is_open() -> bool:
	return _panel != null and _panel.visible


func select_stat(stat: String) -> void:
	if not CityHistory.STATS.has(stat):
		return
	_stat = stat
	refresh()


## The city's story year by year, in place of the graphs.
func show_timeline(on: bool) -> void:
	_resize_graph()
	_graphs.visible = not on
	_timeline.visible = on
	_timeline_button.set_pressed_no_signal(on)
	for b: Button in _range_buttons:
		b.visible = not on
	refresh()


func open_news() -> void:
	_warnings_only = false
	_news_first = true
	if not is_open():
		toggle_visible()
	show_timeline(true)
	_timeline.scroll_vertical = 0


func open_warnings() -> void:
	_warnings_only = true
	if not is_open():
		toggle_visible()
	show_timeline(true)
	_timeline.scroll_vertical = 0


func _on_warning_recorded() -> void:
	if is_open() and _timeline.visible and _warnings_only:
		_fill_timeline()


func _fill_warnings() -> void:
	_timeline_list.add_child(UiTheme.label("City warnings (newest first)", UiTheme.FONT_SECTION, UiTheme.ACCENT))
	if _world.history.warnings.is_empty():
		_timeline_list.add_child(UiTheme.label("No warnings recorded yet.", UiTheme.FONT_SMALL, UiTheme.MUTED))
	for i: int in range(_world.history.warnings.size() - 1, -1, -1):
		var item: Dictionary = _world.history.warnings[i]
		var tile: Vector2i = item.get("tile", CityHistory.NO_WARNING_TILE)
		var local: bool = _world.terrain.in_tile_bounds(tile.x, tile.y)
		var heading: Label = UiTheme.label("%s · %s" % [UiTheme.date_text(int(item["month"])), str(item["title"])], UiTheme.FONT_SECTION)
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_timeline_list.add_child(heading)
		var line: Label = UiTheme.label(str(item["text"]), UiTheme.FONT_SMALL, UiTheme.MUTED)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_timeline_list.add_child(line)
		var locate: Button = UiTheme.button("Go to location" if local else "City-wide overview", func() -> void:
			_panel.hide()
			warning_location_requested.emit(tile if local else CityHistory.NO_WARNING_TILE))
		locate.name = "WarningLocation%d" % i
		UiTheme.enable_keyboard(locate)
		_timeline_list.add_child(locate)


func _fill_timeline() -> void:
	for c: Node in _timeline_list.get_children():
		_timeline_list.remove_child(c)
		c.queue_free()
	if _warnings_only:
		_fill_warnings()
		return
	if _news_first:
		_fill_news_archive()
	var years: Array[Dictionary] = timeline_rows(_world)
	for row: Dictionary in years:
		_timeline_list.add_child(UiTheme.label(str(row["title"]), UiTheme.FONT_SECTION, UiTheme.ACCENT))
		for line: String in row["lines"] as Array:
			_timeline_list.add_child(UiTheme.label(line, UiTheme.FONT_SMALL, UiTheme.MUTED))
	if years.is_empty():
		_timeline_list.add_child(UiTheme.label("The story starts when the city has run for a month.", UiTheme.FONT_BODY, UiTheme.MUTED))
	if not _news_first:
		_fill_news_archive()


func _fill_news_archive() -> void:
	_timeline_list.add_child(UiTheme.label("Recent city news (newest first)", UiTheme.FONT_SECTION, UiTheme.ACCENT))
	for i: int in range(_world.history.news.size() - 1, -1, -1):
		var item: Dictionary = _world.history.news[i]
		var line: Label = UiTheme.label("%s · %s" % [UiTheme.date_text(int(item["month"])), str(item["text"])], UiTheme.FONT_SMALL, UiTheme.MUTED)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_timeline_list.add_child(line)
	if _world.history.news.is_empty():
		_timeline_list.add_child(UiTheme.label("No headlines recorded yet.", UiTheme.FONT_SMALL, UiTheme.MUTED))


## Newest year first: {"title": "Year 3: 1,240 people, $52,000", "lines": what happened that year}.
static func timeline_rows(world: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var h: CityHistory = world.history
	var people: PackedFloat32Array = h.get_last("population")
	var money: PackedFloat32Array = h.get_last("funds")
	for i: int in range(people.size() - 1, -1, -1):
		var month: int = h.first_month + i
		# One row for each year, with the numbers of its last month.
		if i < people.size() - 1 and month % 12 != 11:
			continue
		var year: int = month / 12
		var lines: Array = h.events.filter(func(e: Dictionary) -> bool: return int(e["month"]) / 12 == year).map(func(e: Dictionary) -> String: return "%s  %s" % [UiTheme.date_text(int(e["month"])).get_slice(",", 0), e["text"]])
		out.append({"title": "Year %d: %s people, %s" % [year + 1, UiTheme.number(roundi(people[i])), UiTheme.money(roundi(money[i]))], "lines": lines})
	return out


func select_range(index: int) -> void:
	_range = clampi(index, 0, RANGES.size() - 1)
	refresh()


static func format_value(stat: String, v: float) -> String:
	if MONEY_STATS.has(stat):
		return UiTheme.money(roundi(v))
	if PERCENT_STATS.has(stat):
		return "%.1f%%" % v
	if absf(v) >= 100.0:
		return UiTheme.number(roundi(v))
	return "%.1f" % v


func refresh() -> void:
	if _world == null or _panel == null:
		return
	if _timeline.visible:
		_fill_timeline()
		return
	var months: int = int(RANGES[_range]["months"])
	for stat_v: Variant in _rows.keys():
		var stat: String = str(stat_v)
		var row: Dictionary = _rows[stat] as Dictionary
		var data: PackedFloat32Array = _world.history.get_last(stat, months if months > 0 else 0)
		(row["value"] as Label).text = format_value(stat, data[data.size() - 1]) if data.size() > 0 else "-"
		var spark: Sparkline = row["spark"] as Sparkline
		spark.values = _world.history.get_last(stat, 24)
		spark.queue_redraw()
		(row["button"] as Button).set_pressed_no_signal(stat == _stat)
	for i: int in range(_range_buttons.size()):
		_range_buttons[i].set_pressed_no_signal(i == _range)
	var info: Array = CityHistory.STATS[_stat] as Array
	_title.text = str(info[0])
	var series: PackedFloat32Array = _world.history.get_last(_stat, months)
	_chart.stat = _stat
	_chart.values = series
	_chart.first_month = _world.history.first_month_for(_stat, months)
	_chart.color = GROUP_COLORS.get(str(info[1]), UiTheme.ACCENT) as Color
	_chart.queue_redraw()
	if series.size() < 2:
		_summary.text = "Not enough history yet. Let the city run for a month or two."
	else:
		var lo: float = series[0]
		var hi: float = series[0]
		var sum: float = 0.0
		for v: float in series:
			lo = minf(lo, v)
			hi = maxf(hi, v)
			sum += v
		var change: float = series[series.size() - 1] - series[0]
		var span_text: String = "the last %s" % _span_words(series.size())
		_summary.text = "Over %s: lowest %s, highest %s, average %s. Change %s%s." % [span_text, format_value(_stat, lo), format_value(_stat, hi), format_value(_stat, sum / float(series.size())), "+" if change >= 0.0 else "", format_value(_stat, change)]


static func _span_words(months: int) -> String:
	if months < 12:
		return "%d month%s" % [months, "" if months == 1 else "s"]
	var years: float = float(months) / 12.0
	return "%.1f years" % years if months % 12 != 0 else "%d year%s" % [months / 12, "" if months == 12 else "s"]


func _build_ui() -> void:
	if _panel != null:
		return
	layer = 5
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))
	_panel.visible = false
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_panel.offset_left = -UiTheme.SCREEN_EDGE
	_panel.offset_right = -UiTheme.SCREEN_EDGE
	_panel.offset_top = (UiTheme.TOP_HEIGHT - UiTheme.DESK_HEIGHT) * 0.5
	_panel.offset_bottom = _panel.offset_top
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	_panel.resized.connect(func() -> void: _center_vertically.call_deferred())
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", UiTheme.SPACE_8)
	_panel.add_child(root)
	root.add_child(WheelStyle.title_band("City trends", toggle_visible, UiTheme.FONT_TITLE_MEDIUM))
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", UiTheme.SPACE_6)
	root.add_child(head)
	for i: int in range(RANGES.size()):
		var idx: int = i
		var rb: Button = UiTheme.button(str(RANGES[i]["label"]), func() -> void: select_range(idx))
		rb.toggle_mode = true
		head.add_child(rb)
		_range_buttons.append(rb)
	_timeline_button = UiTheme.button("Timeline", func() -> void:
		_news_first = false
		_warnings_only = false
		show_timeline(not _timeline.visible), "The city's story, year by year")
	_timeline_button.name = "Timeline"
	_timeline_button.toggle_mode = true
	head.add_child(_timeline_button)
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override("separation", UiTheme.SPACE_12)
	root.add_child(body)
	_graphs = body
	_timeline = ScrollContainer.new()
	_timeline.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_timeline.visible = false
	root.add_child(_timeline)
	_timeline_list = VBoxContainer.new()
	_timeline_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timeline.add_child(_timeline_list)

	_stat_scroll = ScrollContainer.new()
	_stat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_stat_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", UiTheme.SPACE_2)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stat_scroll.add_child(_list)
	var group: String = ""
	for stat_v: Variant in CityHistory.STATS.keys():
		var stat: String = str(stat_v)
		var info: Array = CityHistory.STATS[stat] as Array
		if str(info[1]) != group:
			group = str(info[1])
			var group_margin: MarginContainer = MarginContainer.new()
			group_margin.add_theme_constant_override("margin_left", 8)
			group_margin.add_theme_constant_override("margin_top", 6)
			group_margin.add_child(UiTheme.label(group, UiTheme.FONT_BODY))
			_list.add_child(group_margin)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", UiTheme.SPACE_6)
		var btn: Button = UiTheme.button(str(info[0]), func() -> void: select_stat(stat))
		if stat == "happiness":
			btn.tooltip_text = "City Hall age-group happiness, weighted by resident counts; the baseline rating before residents arrive."
		elif stat == "traffic":
			btn.tooltip_text = "Road capacity used by the latest counted traffic, weighted by road length. Over 100% means overloaded."
		elif stat == "jobs":
			btn.tooltip_text = "All shop, office, industry and landmark jobs."
		btn.toggle_mode = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(155, 0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_text = true
		btn.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL)
		UiTheme.flat(btn, 10)
		row.add_child(btn)
		var value: Label = UiTheme.label("", UiTheme.FONT_CAPTION, UiTheme.MUTED)
		value.custom_minimum_size = Vector2(54, 0)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		var spark: Sparkline = Sparkline.new()
		spark.custom_minimum_size = Vector2(44, 22)
		spark.clip_contents = true
		spark.color = GROUP_COLORS.get(group, UiTheme.ACCENT) as Color
		row.add_child(spark)
		_list.add_child(row)
		_rows[stat] = {"button": btn, "value": value, "spark": spark}

	var right: VBoxContainer = VBoxContainer.new()
	right.add_theme_constant_override("separation", UiTheme.SPACE_6)
	body.add_child(right)
	_title = UiTheme.label("", UiTheme.FONT_HEADING)
	right.add_child(_title)
	_chart = Chart.new()
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_chart)
	_summary = UiTheme.label("", UiTheme.FONT_SMALL, UiTheme.MUTED)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_summary)
	_resize_graph()
	if is_inside_tree():
		get_viewport().size_changed.connect(_resize_graph)

	UiTheme.add_listener(_refresh_palette)
	_refresh_palette()


## Leave a strip of the city visible beside the chart; use extra room on larger displays.
static func chart_size(viewport_size: Vector2) -> Vector2:
	return Vector2(clampf(viewport_size.x * 0.68 - 150.0, 320.0, 1150.0), clampf(viewport_size.y - 330.0, 220.0, 650.0))


func _resize_graph() -> void:
	var available: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var chart_min: Vector2 = chart_size(available)
	_chart.custom_minimum_size = chart_min
	_summary.custom_minimum_size.x = chart_min.x
	_stat_scroll.custom_minimum_size = Vector2(283, chart_min.y + 54.0)
	_timeline.custom_minimum_size = Vector2(chart_min.x + 295.0, chart_min.y + 54.0)
	# Reapply the side dock after resizing; minimum size changes alone only grow a Control.
	_panel.set_deferred("size", Vector2.ZERO)
	_center_vertically.call_deferred()


func _center_vertically() -> void:
	if _panel == null or not _panel.is_inside_tree():
		return
	var height: float = _panel.get_viewport_rect().size.y
	_panel.position.y = (height + UiTheme.TOP_HEIGHT - UiTheme.DESK_HEIGHT - _panel.size.y) * 0.5


func _refresh_palette() -> void:
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))
	_title.add_theme_color_override("font_color", UiTheme.TEXT)
	_summary.add_theme_color_override("font_color", UiTheme.MUTED)
	for row: Dictionary in _rows.values():
		(row["value"] as Label).add_theme_color_override("font_color", UiTheme.MUTED)
	for node: Node in _panel.find_children("*", "", true, false):
		if node is ToolIcon and not WheelStyle.in_band(node):
			(node as ToolIcon).set_tint(UiTheme.TEXT)
		elif node is Label and not node in [_title, _summary] and node.get_parent() in [_list, _panel.get_child(0).get_child(0)]:
			(node as Label).remove_theme_color_override("font_color")


## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel


func close() -> void:
	if _panel != null:
		_panel.visible = false


## The big chart: grid, a filled line, labelled ends and a read-out under the mouse.
class Chart extends Control:
	const AXIS_INK: Color = Color("#C8C5B9")

	var values: PackedFloat32Array = PackedFloat32Array()
	var stat: String = "population"
	var first_month: int = 0
	var color: Color = Color(0.4, 0.8, 0.9)
	var _hover: int = -1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if mm != null and values.size() > 1:
			var left: float = axis_left(stat, _bounds())
			var right: float = size.x - 12.0
			_hover = clampi(roundi((mm.position.x - left) / (right - left) * float(values.size() - 1)), 0, values.size() - 1)
			queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			_hover = -1
			queue_redraw()

	static func nice_bounds(lo: float, hi: float) -> Vector2:
		if hi - lo < 0.0001:
			return Vector2(lo - 1.0, hi + 1.0)
		var span: float = hi - lo
		var step: float = pow(10.0, floor(log(span) / log(10.0)))
		for m: float in [1.0, 2.0, 5.0, 10.0]:
			if span / (step * m) <= 5.0:
				step *= m
				break
		return Vector2(floor(lo / step) * step, ceil(hi / step) * step)

	## Use the same measured gutter for drawing and pointer-to-month mapping.
	static func axis_left(stat_key: String, bounds: Vector2) -> float:
		var widest: float = 0.0
		for g: int in range(5):
			var label: String = GraphPanel.format_value(stat_key, lerpf(bounds.x, bounds.y, float(g) / 4.0))
			widest = maxf(widest, UiTheme.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
		return maxf(62.0, ceilf(widest) + 12.0)

	func _bounds() -> Vector2:
		var lo: float = values[0]
		var hi: float = values[0]
		for v: float in values:
			lo = minf(lo, v)
			hi = maxf(hi, v)
		if lo > 0.0 and lo < hi * 0.5:
			lo = 0.0
		return nice_bounds(lo, hi)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiTheme.PANEL, 0.95))
		var font: Font = UiTheme.FONT
		if values.size() < 2:
			draw_string(font, Vector2(20, size.y * 0.5), "Not enough history yet", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, AXIS_INK)
			return
		var bounds: Vector2 = _bounds()
		var left: float = axis_left(stat, bounds)
		var right: float = size.x - 12.0
		var top: float = 14.0
		var bottom: float = size.y - 26.0
		var span: float = maxf(0.0001, bounds.y - bounds.x)
		for g: int in range(5):
			var f: float = float(g) / 4.0
			var y: float = lerpf(bottom, top, f)
			draw_line(Vector2(left, y), Vector2(right, y), Color(1, 1, 1, 0.14), 1.0)
			draw_string(font, Vector2(4, y + 4), GraphPanel.format_value(stat, bounds.x + span * f), HORIZONTAL_ALIGNMENT_LEFT, left - 8.0, 12, AXIS_INK)
		var pts: PackedVector2Array = PackedVector2Array()
		var n: int = values.size()
		var stride: int = maxi(1, n / 600)
		var i: int = 0
		while i < n:
			pts.append(Vector2(lerpf(left, right, float(i) / float(n - 1)), lerpf(bottom, top, (values[i] - bounds.x) / span)))
			i += stride
		if (i - stride) != n - 1:
			pts.append(Vector2(right, lerpf(bottom, top, (values[n - 1] - bounds.x) / span)))
		var fill: PackedVector2Array = pts.duplicate()
		fill.append(Vector2(right, bottom))
		fill.append(Vector2(left, bottom))
		draw_colored_polygon(fill, Color(color, 0.16))
		draw_polyline(pts, color, 2.4, true)
		# Year marks along the bottom.
		var first_year: int = first_month / 12
		var years: int = maxi(1, n / 12)
		var every: int = maxi(1, years / 6)
		for m_i: int in range(n):
			var month: int = first_month + m_i
			if month % 12 == 0 and (month / 12 - first_year) % every == 0:
				var x: float = lerpf(left, right, float(m_i) / float(n - 1))
				draw_line(Vector2(x, bottom), Vector2(x, bottom + 4), AXIS_INK, 1.0)
				var year_label: String = "Yr %d" % (month / 12 + 1)
				var label_width: float = font.get_string_size(year_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				draw_string(font, Vector2(clampf(x - label_width * 0.5, 4.0, size.x - label_width - 4.0), bottom + 18), year_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, AXIS_INK)
		if _hover >= 0 and _hover < n:
			var hx: float = lerpf(left, right, float(_hover) / float(n - 1))
			var hy: float = lerpf(bottom, top, (values[_hover] - bounds.x) / span)
			draw_line(Vector2(hx, top), Vector2(hx, bottom), Color(1, 1, 1, 0.35), 1.0)
			draw_circle(Vector2(hx, hy), 4.0, Color.WHITE)
			var text: String = "%s: %s" % [UiTheme.date_text(first_month + _hover), GraphPanel.format_value(stat, values[_hover])]
			var text_width: float = ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
			var tx: float = clampf(hx + 8.0, 8.0, maxf(8.0, right - text_width - 4.0))
			draw_rect(Rect2(tx - 4, top + 2, text_width + 8.0, 20), Color(0, 0, 0, 0.75))
			draw_string(font, Vector2(tx, top + 17), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)


## A tiny line for the list on the left.
class Sparkline extends Control:
	var values: PackedFloat32Array = PackedFloat32Array()
	var color: Color = Color.WHITE

	func _draw() -> void:
		if values.size() < 2:
			return
		var lo: float = values[0]
		var hi: float = values[0]
		for v: float in values:
			lo = minf(lo, v)
			hi = maxf(hi, v)
		var span: float = maxf(0.0001, hi - lo)
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(values.size()):
			pts.append(Vector2(float(i) / float(values.size() - 1) * size.x, size.y - 3.0 - (values[i] - lo) / span * (size.y - 6.0)))
		draw_polyline(pts, Color(color, 0.9), 1.6, true)
