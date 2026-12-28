class_name DemandPanel
extends CanvasLayer
## "What the city wants": opens as a drop-down from the Demand button (or presses N).
## Shows wish and jobs for each kind of building, how close each part of the city is to its growth limit,
## which limits are holding growth back right now with a sentence on what to build, and the tax on offices and farming.

const KIND_ROWS: Array = [
	{"kind": "shops", "label": "Shops", "group": "Homes and shops"},
	{"kind": "offices", "label": "Offices", "group": ""},
	{"kind": "farming", "label": "Farming", "group": "Industry"},
	{"kind": "heavy", "label": "Heavy industry", "group": ""},
	{"kind": "manufacturing", "label": "Manufacturing", "group": ""},
	{"kind": "high_tech", "label": "High-tech", "group": ""},
]
const LIMIT_ROWS: Array = [
	{"key": "homes", "label": "People", "unit": "people"},
	{"key": "shops", "label": "Shop jobs", "unit": "jobs"},
	{"key": "offices", "label": "Office jobs", "unit": "jobs"},
	{"key": "industry", "label": "Industry jobs", "unit": "jobs"},
]
const STAGE_NAMES: Array[String] = ["", "hamlet", "village", "small town", "town", "large town", "small city", "city", "metropolis"]

var _world: SimWorld
var _panel: PanelContainer
var _body: VBoxContainer
var _close_button: Button
var _timer: float = 0.0
var _slider_busy: bool = false


func setup(p_world: SimWorld) -> void:
	_world = p_world
	_build_ui()
	if _panel.visible:
		refresh()


func toggle_visible() -> void:
	if _panel == null:
		return
	_panel.visible = not _panel.visible
	if _panel.visible:
		_panel.add_theme_stylebox_override("panel", UiTheme.window_box(16))
		refresh()


func is_open() -> bool:
	return _panel != null and _panel.visible


func close() -> void:
	if _panel != null:
		_panel.visible = false


func _process(delta: float) -> void:
	if _panel == null or not _panel.visible:
		return
	_timer -= delta
	if _timer <= 0.0 and not _slider_busy:
		_timer = 1.0
		refresh()


## What the player should read about growth right now, one sentence per limit that holds the city back.
static func held_back_notes(demand: DemandModel) -> Array[String]:
	var notes: Array[String] = []
	for key: String in demand.held_back:
		notes.append(str(DemandModel.LIMIT_HELP.get(key, "")))
	return notes


static func wish_text(value: float) -> String:
	if value > 150.0:
		return "wants many more"
	if value > 20.0:
		return "wants more"
	if value < -150.0:
		return "far too many"
	if value < -20.0:
		return "too many"
	return "about right"


func refresh() -> void:
	if _world == null or _body == null:
		return
	for c: Node in _body.get_children():
		c.queue_free()
		_body.remove_child(c)
	var d: DemandModel = _world.demand_model
	_body.add_child(_summary(d))
	var stage: int = GrowthSystem.max_stage_now(_world)
	_body.add_child(UiTheme.label("The city is a %s. Buildings can grow to stage %d of 8." % [STAGE_NAMES[clampi(stage, 1, 8)], stage], 14, UiTheme.MUTED))
	if not d.held_back.is_empty():
		for note: String in held_back_notes(d):
			var warn: Label = UiTheme.label("Growth is held back. " + note, 14, UiTheme.WARN)
			warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			warn.custom_minimum_size = Vector2(560, 0)
			_body.add_child(warn)
	_body.add_child(UiTheme.label("Jobs and wishes by kind", 17))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	for h: String in ["Kind", "Jobs now", "Wish", "Tax"]:
		grid.add_child(UiTheme.label(h, 13, UiTheme.MUTED))
	for row: Dictionary in KIND_ROWS:
		var kind: String = str(row["kind"])
		grid.add_child(UiTheme.label(str(row["label"]), 15))
		grid.add_child(UiTheme.label(UiTheme.number(int(d.jobs_by_kind.get(kind, 0))), 15))
		var wish: float = d.get_kind_demand(kind)
		var wc: Color = UiTheme.GOOD if wish > 20.0 else (UiTheme.BAD if wish < -20.0 else UiTheme.TEXT)
		grid.add_child(UiTheme.label(wish_text(wish), 15, wc))
		if d.kind_tax.has(kind):
			grid.add_child(_tax_slider(kind, float(d.kind_tax[kind])))
		else:
			grid.add_child(UiTheme.label("by wealth", 13, UiTheme.MUTED))
	_body.add_child(grid)
	_body.add_child(UiTheme.label("How close to the limit", 17))
	var lim: GridContainer = GridContainer.new()
	lim.columns = 3
	lim.add_theme_constant_override("h_separation", 18)
	for row: Dictionary in LIMIT_ROWS:
		var key: String = str(row["key"])
		lim.add_child(UiTheme.label(str(row["label"]), 15))
		if d.limits.has(key):
			var cap: float = maxf(1.0, float(d.limits[key]))
			var used: float = _used_of(d, key)
			var bar: ProgressBar = ProgressBar.new()
			bar.custom_minimum_size = Vector2(200, 16)
			bar.max_value = cap
			bar.value = minf(used, cap)
			bar.show_percentage = false
			lim.add_child(bar)
			var full: bool = d.held_back.has(key)
			lim.add_child(UiTheme.label("%s of %s%s" % [UiTheme.number(int(used)), UiTheme.number(int(cap)), "  (full)" if full else ""], 14, UiTheme.WARN if full else UiTheme.TEXT))
		else:
			lim.add_child(UiTheme.label("no limit yet", 14, UiTheme.MUTED))
			lim.add_child(Control.new())
	_body.add_child(lim)


## Headline demand uses the simulation's actual signed wishes and normalized bars.
static func summary_rows(d: DemandModel) -> Array[Dictionary]:
	return [
		{"name": "Homes", "wish": d.raw_r, "bar": d.bar_r, "color": UiTheme.RESIDENTIAL},
		{"name": "Shops", "wish": d.raw_c, "bar": d.bar_c, "color": UiTheme.COMMERCIAL},
		{"name": "Industry", "wish": d.raw_i, "bar": d.bar_i, "color": UiTheme.INDUSTRIAL},
	]


func _summary(d: DemandModel) -> Control:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	for row: Dictionary in summary_rows(d):
		grid.add_child(UiTheme.label(str(row["name"]), 15))
		var bar: TopBar.DemandBar = TopBar.DemandBar.new()
		bar.custom_minimum_size = Vector2(120, 10)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.set_demand(float(row["bar"]), row["color"])
		grid.add_child(bar)
		var wish: float = float(row["wish"])
		grid.add_child(UiTheme.label(wish_text(wish), 15, UiTheme.GOOD if wish > 20.0 else (UiTheme.BAD if wish < -20.0 else UiTheme.TEXT)))
	return grid


func _used_of(d: DemandModel, key: String) -> float:
	match key:
		"homes":
			return float(d.pop_total)
		"shops":
			return float(d.jobs_by_kind.get("shops", 0))
		"offices":
			return float(d.jobs_by_kind.get("offices", 0))
		"industry":
			var total: int = 0
			for k: String in DemandModel.KINDS_I:
				total += int(d.jobs_by_kind.get(k, 0))
			return float(total)
	return 0.0


func _tax_slider(kind: String, pct: float) -> Control:
	var box: HBoxContainer = HBoxContainer.new()
	var lbl: Label = UiTheme.label("%d%%" % int(round(pct)), 14)
	lbl.custom_minimum_size = Vector2(40, 0)
	var s: HSlider = HSlider.new()
	s.min_value = 0
	s.max_value = 20
	s.step = 1
	s.value = pct
	s.custom_minimum_size = Vector2(130, 20)
	s.value_changed.connect(func(v: float) -> void:
		lbl.text = "%d%%" % int(round(v))
		_world.command_bus.dispatch(CommandBus.CommandType.SET_TAX, {"kind": kind, "pct": v}))
	s.drag_started.connect(func() -> void: _slider_busy = true)
	s.drag_ended.connect(func(_c: bool) -> void: _slider_busy = false)
	box.add_child(s)
	box.add_child(lbl)
	return box


func _build_ui() -> void:
	if _panel != null:
		return
	layer = 5
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(16))
	_panel.visible = false
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.offset_top = UiTheme.SCREEN_EDGE + 72.0
	_panel.offset_bottom = _panel.offset_top + 490.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	add_child(_panel)
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	_panel.add_child(root)
	var head: HBoxContainer = HBoxContainer.new()
	var title: Label = UiTheme.label("What the city wants", 22)
	title.remove_theme_color_override("font_color")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_close_button = UiTheme.close_button(close)
	head.add_child(_close_button)
	UiTheme.add_listener(_restyle)
	root.add_child(head)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.x = 620.0
	root.add_child(scroll)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)

func _restyle() -> void:
	if is_instance_valid(_close_button):
		(_close_button.get_child(0) as ToolIcon).set_tint(UiTheme.TEXT)
	if _panel != null:
		_panel.theme = UiTheme.get_theme()
		_panel.add_theme_stylebox_override("panel", UiTheme.window_box(16))


## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel
