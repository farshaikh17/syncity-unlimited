class_name TrafficPanel
extends CanvasLayer
## How the traffic of the city is doing, one button that widens the full roads, and the ten worst junctions: what controls them, how full they are and how long a car waits. Click one to go there, or fit traffic lights.

const MAX_ROWS: int = 10

var _world: SimWorld
var _camera: CameraRig
var _panel: PanelContainer
var _list: VBoxContainer
var _summary: Label
var _city: Label
var _widen: Button
var _widest: Button
var _since: Label
var _lights: Button
var _scroll: ScrollContainer
var _tolls: HBoxContainer
var _toll_price: OptionButton
var _compare: TrafficCompare
var _worst_road: Vector2i = Vector2i(-1, -1)
var _refresh_wait: float = 0.0


func setup(p_world: SimWorld, p_camera: CameraRig) -> void:
	_world = p_world
	_camera = p_camera
	_compare = TrafficCompare.new(p_world)
	if _panel == null:
		_build_ui()
	_panel.visible = false


func toggle_visible() -> void:
	if _panel == null:
		return
	_panel.visible = not _panel.visible
	_rebuild()


func is_open() -> bool:
	return _panel != null and _panel.visible


func _process(delta: float) -> void:
	if _world == null or _panel == null or not _panel.visible:
		return
	_refresh_wait -= delta
	if _refresh_wait <= 0.0:
		_refresh_wait = 2.0
		_rebuild()


const LIGHTS_RULE: String = "coordinated_lights"


## The monthly cost of timing the lights together, or -1 when there is nothing to offer: it is on, the city is too small, or no junction is over its limit.
static func lights_offer(world: SimWorld, jammed: int) -> int:
	var def: Dictionary = world.policies.get_def(LIGHTS_RULE)
	var pop: int = world.demand_model.pop_total
	if def.is_empty() or jammed <= 0 or world.policies.is_active(LIGHTS_RULE):
		return -1
	if pop < int(def.get("population", 0)) and world.milestones.enforce_unlocks:
		return -1
	return PolicySystem.monthly_cost_of(def, pop)


## The worst junctions, slowest first. Each entry: tile, control, volume, limit, ratio, delay_min.
static func worst_junctions(world: SimWorld, count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rg: RoadGraph = world.road_graph
	var volumes: Dictionary = world.traffic.node_volumes
	for node_v: Variant in rg.nodes.keys():
		var node: Vector2i = node_v as Vector2i
		if not rg.is_junction(node):
			continue
		var info: Dictionary = rg.junction_info(node, volumes)
		if info.is_empty() or float(info["volume"]) <= 0.0:
			continue
		info["tile"] = node
		out.append(info)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["delay_min"]) > float(b["delay_min"]))
	if out.size() > count:
		out.resize(count)
	return out


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = UiTheme.WINDOW_TOP
	_panel.offset_right = -12.0
	_panel.custom_minimum_size = Vector2(430, 0)
	add_child(_panel)
	_panel.visibility_changed.connect(func() -> void:
		if _panel.visible:
			_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14)))
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SPACE_8)
	_panel.add_child(box)
	var head: HBoxContainer = HBoxContainer.new()
	box.add_child(head)
	var title: Label = UiTheme.label("Traffic", UiTheme.FONT_TITLE)
	title.remove_theme_color_override("font_color")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_button: Button = UiTheme.close_button(close)
	head.add_child(close_button)
	UiTheme.add_listener(func() -> void:
		if is_instance_valid(close_button):
			(close_button.get_child(0) as ToolIcon).set_tint(UiTheme.TEXT))
	_city = UiTheme.label("", UiTheme.FONT_BODY)
	_city.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_city.custom_minimum_size = Vector2(410, 0)
	var overview := PanelContainer.new()
	overview.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, UiTheme.RADIUS_PANEL, 10))
	box.add_child(overview)
	UiTheme.add_listener(func() -> void:
		if is_instance_valid(overview):
			overview.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, UiTheme.RADIUS_PANEL, 10)))
	overview.add_child(_city)
	_widen = UiTheme.button("", func() -> void: _widen_roads(), "Streets and roads that are full become wider, the fullest first. Nothing is knocked down, and Undo takes it back")
	box.add_child(_widen)
	_widest = UiTheme.button("Show the fullest main road", func() -> void: _show(_worst_road), "It is as wide as it goes. Give its drivers another way: a road beside it, a highway, or a tram or metro line along it")
	box.add_child(_widest)
	_since = UiTheme.label("", UiTheme.FONT_SMALL)
	_since.remove_theme_color_override("font_color")
	_since.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_since.custom_minimum_size = Vector2(410, 0)
	box.add_child(_since)
	_lights = UiTheme.button("", func() -> void:
		_world.command_bus.set_policy(LIGHTS_RULE, true)
		_rebuild(),
		"Busy junctions with lights pass far more cars. Counted again next month. Switch it off in City Hall, Rules.")
	_lights.visible = false
	box.add_child(_lights)
	_tolls = HBoxContainer.new()
	_tolls.add_theme_constant_override("separation", UiTheme.SPACE_8)
	box.add_child(_tolls)
	var toll_label: Label = UiTheme.label("Toll price", UiTheme.FONT_BODY)
	toll_label.remove_theme_color_override("font_color")
	_tolls.add_child(toll_label)
	_toll_price = OptionButton.new()
	for price: int in Tolls.PRICES:
		_toll_price.add_item(UiTheme.money(price), price)
	_toll_price.tooltip_text = "A dearer toll earns more from each car and sends more drivers another way."
	_toll_price.item_selected.connect(func(i: int) -> void: _world.command_bus.set_toll_price(Tolls.PRICES[i]))
	_tolls.add_child(_toll_price)
	var junctions_title: Label = UiTheme.label("Worst junctions", UiTheme.FONT_SECTION)
	junctions_title.remove_theme_color_override("font_color")
	box.add_child(junctions_title)
	_summary = UiTheme.label("", UiTheme.FONT_SMALL)
	_summary.remove_theme_color_override("font_color")
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.custom_minimum_size = Vector2(410, 0)
	box.add_child(_summary)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(410, 165)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", UiTheme.SPACE_6)
	_scroll.add_child(_list)


func _rebuild() -> void:
	if _world == null or _list == null:
		return
	_rebuild_city()
	_rebuild_since()
	_tolls.visible = not _world.road_graph.extras.toll.is_empty()
	_toll_price.select(Tolls.PRICES.find(_world.road_graph.extras.toll_price))
	for child: Node in _list.get_children():
		child.queue_free()
	var rows: Array[Dictionary] = worst_junctions(_world, MAX_ROWS)
	if rows.is_empty():
		_lights.visible = false
		_summary.text = "Nothing counted yet. Cars are counted once a month, so let time run a little. A new town also needs roads between homes and jobs."
		return
	var jammed: int = 0
	for r: Dictionary in rows:
		if float(r["ratio"]) > 1.0:
			jammed += 1
	_summary.text = "%d of these are over their limit. Where wider roads are not enough, a new road beside a full one helps most." % jammed if jammed > 0 else "Every junction is within its limit. These are the busiest ones."
	var cost: int = lights_offer(_world, jammed)
	_lights.visible = cost >= 0
	_lights.text = "Time the traffic lights together, %s a month" % UiTheme.money(cost)
	for r: Dictionary in rows:
		_list.add_child(_row(r))


func _rebuild_city() -> void:
	var now: Dictionary = RoadWidening.state(_world)
	var full: int = roundi(float(now["full"]) * 100.0)
	_city.text = "%d%% of the roads are full. A trip takes %.1f times as long as on empty roads." % [full, float(now["delay"])]
	_city.add_theme_color_override("font_color", UiTheme.GOOD if full < 5 else (UiTheme.WARN if full < 20 else UiTheme.BAD))
	var plan: Dictionary = RoadWidening.plan(_world, _world.funds)
	var roads: int = int(plan["roads"])
	_widen.visible = roads > 0 or int(plan["left"]) > 0
	_widen.disabled = roads == 0
	if roads == 0:
		_widen.text = "Not enough money to widen the full roads"
	else:
		_widen.text = "Widen %s, %s" % ["1 full road" if roads == 1 else "%d full roads" % roads, UiTheme.money(int(plan["cost"]))]
	_worst_road = now["worst"] as Vector2i
	_widest.visible = _worst_road.x >= 0


## The before and after of the last change to roads or lines. It takes the place of the advice on junctions, so the window stays short.
func _rebuild_since() -> void:
	_since.text = since_text(_compare)
	_since.visible = not _since.text.is_empty()
	_summary.visible = not _since.visible
	_scroll.custom_minimum_size.y = 100 if _since.visible else 165


static func since_text(compare: TrafficCompare) -> String:
	if compare.before.is_empty():
		return ""
	if not compare.ready():
		return "Roads or lines changed. Let time run about a month to see what it did."
	var was: Dictionary = compare.before
	var now: Dictionary = TrafficCompare.numbers(compare._world)
	return "Since your last change, before → now\nJourney to work %.1f → %.1f min\nWorkers with a job %d%% → %d%%\nRiders a day %d → %d\nFull roads %d%% → %d%%\nUpkeep a month %s → %s" % [
		was["minutes"], now["minutes"], roundi(was["jobs"]), roundi(now["jobs"]), roundi(was["riders"]), roundi(now["riders"]),
		roundi(was["full"]), roundi(now["full"]), UiTheme.money(int(was["upkeep"])), UiTheme.money(int(now["upkeep"]))]


func _widen_roads() -> void:
	_world.command_bus.widen_full_roads()
	_rebuild()


func _row(info: Dictionary) -> Control:
	var tile: Vector2i = info["tile"] as Vector2i
	var control: String = str(info["control"])
	var ratio: float = float(info["ratio"])
	var box: PanelContainer = PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, UiTheme.RADIUS_PANEL, 10))
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", UiTheme.SPACE_8)
	box.add_child(line)
	var color: Color = UiTheme.GOOD if ratio < 0.7 else (UiTheme.WARN if ratio <= 1.0 else UiTheme.BAD)
	var text: VBoxContainer = VBoxContainer.new()
	text.add_theme_constant_override("separation", UiTheme.SPACE_0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(UiTheme.label(PlaceNames.of(_world, tile), UiTheme.FONT_BODY))
	var facts: HBoxContainer = HBoxContainer.new()
	facts.add_theme_constant_override("separation", UiTheme.SPACE_12)
	text.add_child(facts)
	facts.add_child(UiTheme.label("%d%% full" % roundi(ratio * 100.0), UiTheme.FONT_SMALL, color))
	facts.add_child(UiTheme.label("%d s wait" % roundi(float(info["delay_min"]) * 60.0), UiTheme.FONT_SMALL, UiTheme.MUTED))
	facts.add_child(UiTheme.label(str((RoadGraph.CONTROLS[control] as Dictionary)["name"]), UiTheme.FONT_SMALL, UiTheme.MUTED))
	line.add_child(text)
	line.add_child(UiTheme.button("Show", func() -> void: _show(tile), "Fly the camera to this junction"))
	if control == "stop":
		line.add_child(UiTheme.button("Lights $800", func() -> void: _fit_lights(tile), "Fit traffic lights here"))
	return box


func _show(tile: Vector2i) -> void:
	if _camera != null:
		_camera.look_at_point(_world.terrain.tile_to_world(tile.x, tile.y), 70.0)


func _fit_lights(tile: Vector2i) -> void:
	_world.command_bus.set_junction(tile, "lights")
	_rebuild()

## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel


func close() -> void:
	if _panel != null:
		_panel.visible = false
