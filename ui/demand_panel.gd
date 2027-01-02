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
var _date: Label
var _scroll: ScrollContainer
var _details_button: Button
var _show_details: bool = false
var _anchor: Control
var _timer: float = 0.0
var _slider_busy: bool = false


func setup(p_world: SimWorld) -> void:
	_world = p_world
	_build_ui()
	if _panel.visible:
		refresh()


func set_anchor(control: Control) -> void:
	_anchor = control


func toggle_visible() -> void:
	if _panel == null:
		return
	_panel.visible = not _panel.visible
	if _panel.visible:
		_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_16))
		refresh()
		_place_panel.call_deferred()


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
	_date.text = UiTheme.date_text(_world.month_count)
	_body.add_child(_section("Zone demand"))
	_body.add_child(_summary(d))
	_body.add_child(HSeparator.new())
	_body.add_child(_section("City needs"))
	var needs: Array[Dictionary] = needs_rows(_world)
	for row: Dictionary in needs:
		var line: HBoxContainer = HBoxContainer.new()
		var label: Label = UiTheme.label(str(row["name"]), UiTheme.FONT_EMPHASIS)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		var result: Label = UiTheme.label(str(row["value"]), UiTheme.FONT_BODY, row["color"])
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(result)
		_body.add_child(line)
	_body.add_child(HSeparator.new())
	_body.add_child(_section("What people want"))
	var wants: Array[String] = people_wants(_world, needs)
	if wants.is_empty():
		_body.add_child(UiTheme.label("No current unmet-needs warnings.", UiTheme.FONT_SMALL, UiTheme.MUTED))
	for want: String in wants:
		var line: Label = UiTheme.label("• " + want, UiTheme.FONT_SMALL)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(line)
	if _show_details:
		_append_details(d)


func _section(caption: String) -> Label:
	return UiTheme.label(caption.to_upper(), UiTheme.FONT_CAPTION, UiTheme.ACCENT)


func _append_details(d: DemandModel) -> void:
	var stage: int = GrowthSystem.max_stage_now(_world)
	_body.add_child(UiTheme.label("The city is a %s. Buildings can grow to stage %d of 8." % [STAGE_NAMES[clampi(stage, 1, 8)], stage], UiTheme.FONT_BODY, UiTheme.MUTED))
	if not d.held_back.is_empty():
		for note: String in held_back_notes(d):
			var warn: Label = UiTheme.label("Growth is held back. " + note, UiTheme.FONT_BODY, UiTheme.WARN)
			warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			warn.custom_minimum_size = Vector2(560, 0)
			_body.add_child(warn)
	_body.add_child(UiTheme.label("Jobs and wishes by kind", UiTheme.FONT_SUBHEADING))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	for h: String in ["Kind", "Jobs now", "Wish", "Tax"]:
		grid.add_child(UiTheme.label(h, UiTheme.FONT_SMALL, UiTheme.MUTED))
	for row: Dictionary in KIND_ROWS:
		var kind: String = str(row["kind"])
		grid.add_child(UiTheme.label(str(row["label"]), UiTheme.FONT_EMPHASIS))
		grid.add_child(UiTheme.label(UiTheme.number(int(d.jobs_by_kind.get(kind, 0))), UiTheme.FONT_EMPHASIS))
		var wish: float = d.get_kind_demand(kind)
		var wc: Color = UiTheme.GOOD if wish > 20.0 else (UiTheme.BAD if wish < -20.0 else UiTheme.TEXT)
		grid.add_child(UiTheme.label(wish_text(wish), UiTheme.FONT_EMPHASIS, wc))
		if d.kind_tax.has(kind):
			grid.add_child(_tax_slider(kind, float(d.kind_tax[kind])))
		else:
			grid.add_child(UiTheme.label("by wealth", UiTheme.FONT_SMALL, UiTheme.MUTED))
	_body.add_child(grid)
	_body.add_child(UiTheme.label("How close to the limit", UiTheme.FONT_SUBHEADING))
	var lim: GridContainer = GridContainer.new()
	lim.columns = 3
	lim.add_theme_constant_override("h_separation", 18)
	for row: Dictionary in LIMIT_ROWS:
		var key: String = str(row["key"])
		lim.add_child(UiTheme.label(str(row["label"]), UiTheme.FONT_EMPHASIS))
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
			lim.add_child(UiTheme.label("%s of %s%s" % [UiTheme.number(int(used)), UiTheme.number(int(cap)), "  (full)" if full else ""], UiTheme.FONT_BODY, UiTheme.WARN if full else UiTheme.TEXT))
		else:
			lim.add_child(UiTheme.label("no limit yet", UiTheme.FONT_BODY, UiTheme.MUTED))
			lim.add_child(Control.new())
	_body.add_child(lim)


## Headline demand uses the simulation's actual signed wishes and normalized bars.
static func summary_rows(d: DemandModel) -> Array[Dictionary]:
	return [
		{"name": "Homes", "wish": d.raw_r, "bar": d.bar_r, "color": UiTheme.RESIDENTIAL},
		{"name": "Shops", "wish": d.raw_c, "bar": d.bar_c, "color": UiTheme.COMMERCIAL},
		{"name": "Industry", "wish": d.raw_i, "bar": d.bar_i, "color": UiTheme.INDUSTRIAL},
	]


## Signed, normalized demand index (not a growth prediction). Shops and offices
## use their own wishes, rather than displaying aggregate commerce twice.
static func zone_rows(d: DemandModel) -> Array[Dictionary]:
	var norm: float = d.demand_normalizer()
	var shop: float = d.get_kind_demand("shops")
	var office: float = d.get_kind_demand("offices")
	return [
		{"name": "Homes (Residential)", "bar": d.bar_r, "color": UiTheme.RESIDENTIAL},
		{"name": "Shops (Commercial)", "bar": 1.0 if d.force_high else clampf(shop / norm, -1.0, 1.0), "color": UiTheme.COMMERCIAL},
		{"name": "Industry (Factories)", "bar": d.bar_i, "color": UiTheme.INDUSTRIAL},
		{"name": "Offices (Services)", "bar": 1.0 if d.force_high else clampf(office / norm, -1.0, 1.0), "color": UiTheme.COMMERCIAL},
	]


static func needs_rows(world: SimWorld) -> Array[Dictionary]:
	var power: Dictionary = world.utilities.get_balance(world, "power_plant")
	var surplus: int = int(power["supply"]) - int(power["use"])
	var water: Dictionary = world.utilities.get_balance(world, "water_source")
	var water_surplus: int = int(water["supply"]) - int(water["use"])
	var residents: int = 0
	var water_people: int = 0
	var homes_without_fire: int = 0
	var homes_without_police: int = 0
	var homes_without_either: int = 0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var n: int = int(b.get("residents", 0))
		if n <= 0 or bool(b.get("abandoned", false)):
			continue
		var tile: Vector2i = b["origin"] as Vector2i
		residents += n
		if world.cheats.unlimited_water or world.lot_has_water(tile):
			water_people += n
		var no_fire: bool = world.coverage_fire_layer.get_value(tile.x, tile.y) <= 0.0
		var no_police: bool = world.coverage_police_layer.get_value(tile.x, tile.y) <= 0.0
		homes_without_fire += int(no_fire)
		homes_without_police += int(no_police)
		homes_without_either += int(no_fire or no_police)
	var education: Dictionary = world.services.count_places(world.budget)
	var children: int = int(world.aging.city_mix().get("children", 0))
	var seats: int = int(education.get("high_places", 0)) - ceili(world.aging.high_school_demand(children))
	var school_seats: int = roundi(world.services.sum_bonus("school_places") * world.budget.get_funding("education")) - children
	var college_seats: int = int(education.get("college_places", 0)) - ceili(float(world.demand_model.pop_total) * float(world.civics.get_part("education").get("college_share", 0.05)))
	return [
		{"name": "Power grid", "value": "Unlimited" if world.cheats.unlimited_power else _balance_text(surplus), "color": UiTheme.GOOD if surplus >= 0 or world.cheats.unlimited_power else UiTheme.BAD},
		{"name": "Water supply", "value": "No residents yet" if residents == 0 else "%d%% residents covered" % roundi(100.0 * water_people / residents), "color": UiTheme.GOOD if residents > 0 and water_people == residents else UiTheme.TEXT},
		{"name": "Fire & police", "value": _reach_text(residents, homes_without_either), "color": UiTheme.WARN if homes_without_either > 0 else UiTheme.TEXT},
		_seat_row("High school", seats, "More high school places"),
		{"name": "Water capacity", "value": "Unlimited" if world.cheats.unlimited_water else _balance_text(water_surplus), "color": UiTheme.GOOD if water_surplus >= 0 or world.cheats.unlimited_water else UiTheme.BAD},
		{"name": "Fire reach", "value": _reach_text(residents, homes_without_fire), "color": UiTheme.WARN if homes_without_fire > 0 else UiTheme.TEXT, "want": "Fire coverage for more homes" if homes_without_fire > 0 else "", "warning_id": "fire"},
		{"name": "Police reach", "value": _reach_text(residents, homes_without_police), "color": UiTheme.WARN if homes_without_police > 0 else UiTheme.TEXT, "want": "Police coverage for more homes" if homes_without_police > 0 else "", "warning_id": "police"},
		_seat_row("School places", school_seats, "More school places"),
		_seat_row("College places", college_seats, "More college places"),
	]


static func _balance_text(surplus: int) -> String:
	return "%d units surplus" % surplus if surplus >= 0 else "%d units short" % -surplus


static func _reach_text(residents: int, missing: int) -> String:
	if residents == 0:
		return "No occupied homes"
	return "%d homes lack reach" % missing if missing > 1 else ("1 home lacks reach" if missing == 1 else "All homes reached")


static func _seat_row(name: String, surplus: int, want: String) -> Dictionary:
	return {"name": name, "value": "%d seats open" % surplus if surplus >= 0 else "%d seats short" % -surplus, "color": UiTheme.GOOD if surplus >= 0 else UiTheme.WARN, "want": want if surplus < 0 else "", "warning_id": "school"}


## Keep the warning system's real priorities first, then use unmet coverage and
## funded school capacity to fill unused slots. Never invent a wish for an empty city.
static func people_wants(world: SimWorld, needs: Array[Dictionary] = []) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	for warning: Dictionary in Notices.find_warnings(world):
		var id: String = str(warning["id"])
		if id in ["debt", "money"]:
			continue
		if (id == "power" and world.cheats.unlimited_power) or (id == "water" and world.cheats.unlimited_water):
			continue
		seen[id] = true
		out.append(str(warning["title"]))
		if out.size() == 3:
			return out
	if needs.is_empty():
		needs = needs_rows(world)
	for row: Dictionary in needs:
		var want: String = str(row.get("want", ""))
		var id: String = str(row.get("warning_id", ""))
		if want.is_empty() or seen.has(id):
			continue
		seen[id] = true
		out.append(want)
		if out.size() == 3:
			break
	return out


func _summary(d: DemandModel) -> Control:
	var content: VBoxContainer = VBoxContainer.new()
	content.add_theme_constant_override("separation", UiTheme.SPACE_6)
	for row: Dictionary in zone_rows(d):
		var amount: float = float(row["bar"])
		var line: HBoxContainer = HBoxContainer.new()
		var name_label: Label = UiTheme.label(str(row["name"]), UiTheme.FONT_BODY)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		var index: Label = UiTheme.label(("%+d%%" % roundi(amount * 100.0)), UiTheme.FONT_SMALL, UiTheme.BAD if amount < 0.0 else row["color"])
		index.tooltip_text = "Normalized demand index, not a prediction of percentage growth"
		line.add_child(index)
		content.add_child(line)
		var bar: ProgressBar = ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 8)
		bar.max_value = 1.0
		bar.value = absf(amount)
		bar.show_percentage = false
		bar.add_theme_stylebox_override("background", UiTheme.box(UiTheme.WELL, 3, 0))
		bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.BAD if amount < 0.0 else row["color"], 3, 0))
		bar.tooltip_text = index.tooltip_text
		content.add_child(bar)
	return content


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
	var lbl: Label = UiTheme.label("%d%%" % int(round(pct)), UiTheme.FONT_BODY)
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
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_16))
	_panel.visible = false
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.offset_top = UiTheme.SCREEN_EDGE + 72.0
	_panel.offset_bottom = _panel.offset_top + 490.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	add_child(_panel)
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", UiTheme.SPACE_8)
	_panel.add_child(root)
	var head: HBoxContainer = HBoxContainer.new()
	var title: Label = UiTheme.label("City Needs & Demand", UiTheme.FONT_TITLE_SMALL)
	title.remove_theme_color_override("font_color")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_date = UiTheme.label("", UiTheme.FONT_CAPTION, UiTheme.MUTED)
	head.add_child(_date)
	_close_button = UiTheme.close_button(close)
	head.add_child(_close_button)
	UiTheme.add_listener(_restyle)
	root.add_child(head)
	WheelStyle.band_header(head, title, _close_button)
	_date.add_theme_color_override("font_color", WheelStyle.on_accent())
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size.x = 356.0
	root.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", UiTheme.SPACE_8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_body)
	_details_button = UiTheme.button("Detailed jobs, taxes and limits", _toggle_details)
	root.add_child(_details_button)
	if is_inside_tree():
		get_viewport().size_changed.connect(_place_panel)


func _toggle_details() -> void:
	_show_details = not _show_details
	_details_button.text = "Hide detailed jobs, taxes and limits" if _show_details else "Detailed jobs, taxes and limits"
	_scroll.custom_minimum_size.x = 620.0 if _show_details else 356.0
	refresh()
	_place_panel.call_deferred()


func _place_panel() -> void:
	if _panel == null or not _panel.visible or not is_inside_tree():
		return
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var wanted: Vector2 = Vector2(652.0 if _show_details else 404.0, minf(520.0, screen.y - 174.0))
	_panel.size = wanted
	var center: float = screen.x * 0.5
	var top: float = UiTheme.SCREEN_EDGE + 72.0
	if is_instance_valid(_anchor) and _anchor.is_inside_tree():
		var bounds: Rect2 = _anchor.get_global_rect()
		center = bounds.get_center().x
		top = bounds.end.y + 10.0
	_panel.position = Vector2(clampf(center - _panel.size.x * 0.5, UiTheme.SCREEN_EDGE, screen.x - _panel.size.x - UiTheme.SCREEN_EDGE), top)


func _restyle() -> void:
	if is_instance_valid(_date):
		_date.add_theme_color_override("font_color", WheelStyle.on_accent())
	if _panel != null:
		_panel.theme = UiTheme.get_theme()
		_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_16))


## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel
