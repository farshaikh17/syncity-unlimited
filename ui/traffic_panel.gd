class_name TrafficPanel
extends CanvasLayer
## The ten worst junctions: what controls them, how full they are and how long a car waits. Click one to go there, or fit traffic lights.

const MAX_ROWS: int = 10

var _world: SimWorld
var _camera: CameraRig
var _panel: PanelContainer
var _list: VBoxContainer
var _summary: Label
var _refresh_wait: float = 0.0


func setup(p_world: SimWorld, p_camera: CameraRig) -> void:
	_world = p_world
	_camera = p_camera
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
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = UiTheme.WINDOW_TOP
	_panel.offset_right = -12.0
	_panel.custom_minimum_size = Vector2(430, 0)
	add_child(_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	var head: HBoxContainer = HBoxContainer.new()
	box.add_child(head)
	var title: Label = UiTheme.label("Worst junctions", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.close_button(func() -> void: _panel.visible = false))
	_summary = UiTheme.label("", 13, UiTheme.MUTED)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.custom_minimum_size = Vector2(410, 0)
	box.add_child(_summary)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(410, 340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)


func _rebuild() -> void:
	if _world == null or _list == null:
		return
	for child: Node in _list.get_children():
		child.queue_free()
	var rows: Array[Dictionary] = worst_junctions(_world, MAX_ROWS)
	if rows.is_empty():
		_summary.text = "Nothing counted yet. Cars are counted once a month, so let time run a little. A new town also needs roads between homes and jobs."
		return
	var jammed: int = 0
	for r: Dictionary in rows:
		if float(r["ratio"]) > 1.0:
			jammed += 1
	_summary.text = "%d of these are over their limit. Traffic lights pass the most cars, a roundabout a little fewer, stop signs the fewest. Lanes that suit the traffic add more." % jammed if jammed > 0 else "Every junction is within its limit. These are the busiest ones."
	for r: Dictionary in rows:
		_list.add_child(_row(r))


func _row(info: Dictionary) -> Control:
	var tile: Vector2i = info["tile"] as Vector2i
	var control: String = str(info["control"])
	var ratio: float = float(info["ratio"])
	var box: PanelContainer = PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL_LIGHT, 5, 10))
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	box.add_child(line)
	var color: Color = UiTheme.GOOD if ratio < 0.7 else (UiTheme.WARN if ratio <= 1.0 else UiTheme.BAD)
	var text: VBoxContainer = VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(UiTheme.label(PlaceNames.of(_world, tile), 14))
	var facts: HBoxContainer = HBoxContainer.new()
	facts.add_theme_constant_override("separation", 12)
	text.add_child(facts)
	facts.add_child(UiTheme.label("%d%% full" % roundi(ratio * 100.0), 13, color))
	facts.add_child(UiTheme.label("%d s wait" % roundi(float(info["delay_min"]) * 60.0), 13, UiTheme.MUTED))
	facts.add_child(UiTheme.label(str((RoadGraph.CONTROLS[control] as Dictionary)["name"]), 13, UiTheme.MUTED))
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
