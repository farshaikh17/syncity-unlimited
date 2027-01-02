class_name LanePanel
extends CanvasLayer
## Turning lanes of one junction: a row for each road into it with a button per lane. A click on a lane changes where it leads.

const ARM_NAMES: Array[String] = ["north", "east", "south", "west"]
const BUTTON_SIZE: Vector2 = Vector2(48, 48)
const ROAD_BUTTON: Vector2 = Vector2(40, 40)
const PANEL_WIDTH: float = 464.0
const PANEL_TOP: float = 212.0
const PANEL_HEIGHT: float = 510.0

var node: Vector2i = Vector2i(-1, -1)
var _world: SimWorld
var _panel: PanelContainer
var _rows: VBoxContainer
var _scroll: ScrollContainer
var _foot: HBoxContainer
var _build_dock_right: bool = false
var _summary: Label
var _control_summary: Label
var _control_buttons: Dictionary = {}
var _arrows: Control # the arrow buttons that lie on the road itself
var _on_road: Array[Dictionary] = [] # {"button", "arm", "index", "count"}


## One lane, drawn as the arrows painted on the road.
class LaneButton:
	extends Button

	var mask: int = 0

	func _draw() -> void:
		var mid: Vector2 = size * 0.5
		var joint: Vector2 = mid + Vector2(0, 2)
		draw_line(mid + Vector2(0, 12), joint, UiTheme.TEXT, 2.0, true)
		if (mask & LaneControl.AHEAD) != 0:
			_arrow(joint, mid + Vector2(0, -12), Vector2.UP)
		if (mask & LaneControl.LEFT) != 0:
			_arrow(joint, joint + Vector2(-12, 0), Vector2.LEFT)
		if (mask & LaneControl.RIGHT) != 0:
			_arrow(joint, joint + Vector2(12, 0), Vector2.RIGHT)

	func _arrow(start: Vector2, tip: Vector2, direction: Vector2) -> void:
		var back: Vector2 = tip - direction * 5.0
		var wing: Vector2 = direction.orthogonal() * 4.0
		draw_line(start, tip, UiTheme.TEXT, 2.0, true)
		draw_polyline(PackedVector2Array([back + wing, tip, back - wing]), UiTheme.TEXT, 2.0, true)



func setup(p_world: SimWorld) -> void:
	_world = p_world
	if _panel == null:
		_build_ui()
	_panel.visible = false
	_arrows.visible = false
	if not _world.road_tiles_changed.is_connected(_on_roads_changed):
		_world.road_tiles_changed.connect(_on_roads_changed)


## Turning controls belong opposite the build drawer, not on top of it.
func set_build_dock_right(right: bool) -> void:
	_build_dock_right = right
	_position_panel()


func _position_panel() -> void:
	if _panel == null:
		return
	var anchor: float = 0.0 if _build_dock_right else 1.0
	var edge: float = UiTheme.SCREEN_EDGE
	_panel.anchor_left = anchor
	_panel.anchor_right = anchor
	_panel.grow_horizontal = Control.GROW_DIRECTION_END if _build_dock_right else Control.GROW_DIRECTION_BEGIN
	_panel.offset_left = edge if _build_dock_right else -edge - PANEL_WIDTH
	_panel.offset_right = edge + PANEL_WIDTH if _build_dock_right else -edge
	_panel.offset_top = PANEL_TOP
	var height: float = get_viewport().get_visible_rect().size.y if is_inside_tree() else 720.0
	_panel.offset_bottom = PANEL_TOP + minf(PANEL_HEIGHT, maxf(160.0, height - PANEL_TOP - UiTheme.DESK_HEIGHT))


func show_junction(tile: Vector2i) -> void:
	if not LaneControl.can_control(_world.road_graph, tile):
		return
	node = tile
	_panel.visible = true
	_rebuild()


## Undo, a new road or a bulldozer can change the junction while its window is open.
func _on_roads_changed(_tiles: Array[Vector2i]) -> void:
	if not _panel.visible:
		return
	if LaneControl.can_control(_world.road_graph, node):
		_rebuild()
	else:
		close()


func _build_ui() -> void:
	_arrows = Control.new()
	_arrows.theme = UiTheme.get_theme()
	_arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_arrows)
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	add_child(_panel)
	_position_panel()
	if is_inside_tree():
		get_viewport().size_changed.connect(_position_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SPACE_8)
	_panel.add_child(box)
	var head: HBoxContainer = HBoxContainer.new()
	box.add_child(head)
	var title: Label = UiTheme.label("Turning lanes", UiTheme.FONT_TITLE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_lane: Button = UiTheme.close_button(close)
	head.add_child(close_lane)
	WheelStyle.band_header(head, title, close_lane)
	_summary = UiTheme.label("", UiTheme.FONT_SMALL, UiTheme.MUTED)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	box.add_child(_scroll)
	var content: VBoxContainer = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", UiTheme.SPACE_12)
	_scroll.add_child(content)
	_control_summary = UiTheme.label("", UiTheme.FONT_BODY)
	_control_summary.name = "JunctionControlStatus"
	_control_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_control_summary)
	var controls: HBoxContainer = HBoxContainer.new()
	content.add_child(controls)
	for choice: String in ["auto", "stop", "lights"]:
		var label: String = str({"auto": "Auto", "stop": "Stop signs", "lights": "Lights"}[choice])
		var button: Button = UiTheme.button("%s · %s" % [label, UiTheme.money(int(RoadBuilder.JUNCTION_COST[choice]))], _choose_control.bind(choice), "Change the control at this junction")
		button.name = "Control_" + choice
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.enable_keyboard(button)
		controls.add_child(button)
		_control_buttons[choice] = button
	content.add_child(_summary)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", UiTheme.SPACE_10)
	content.add_child(_rows)
	_foot = HBoxContainer.new()
	_foot.add_theme_constant_override("separation", UiTheme.SPACE_8)
	box.add_child(_foot)
	_foot.add_child(UiTheme.button("Best for this traffic", use_best, "Picks the lanes that pass the most of today's cars. Every turn stays allowed"))
	_foot.add_child(UiTheme.button("Back to automatic", func() -> void: _world.command_bus.set_lanes(node, []), "Gives the junction back to the game"))
	for button: Button in _foot.get_children():
		button.custom_minimum_size.y = 42
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.enable_keyboard(button)


func _rebuild() -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var rg: RoadGraph = _world.road_graph
	_refresh_control()
	var turns: PackedFloat32Array = LaneControl.count_turns(_world, node)
	var at: Dictionary = LaneControl.arms(rg, node)
	for arm: int in range(4):
		if at.has(arm) and LaneControl.comes_in(rg, node, int(at[arm])) and LaneControl.movements(rg, node, at, arm) != 0:
			_rows.add_child(_row(at, arm, turns))
	_rebuild_on_road(at)
	var widest: int = 1
	for arm_v: Variant in at:
		widest = maxi(widest, LaneControl.lane_count(rg, int(at[arm_v])))
	var gain: int = roundi((float(rg.extras.lane_fit.get(node, 1.0)) - 1.0) * 100.0)
	if not rg.extras.lanes.has(node):
		if widest == 1:
			_summary.text = "Every road here has one lane each way, so you can only forbid turns. Avenues and one-way roads have lanes to share out."
			return
		_summary.text = ("The game chose lanes for current traffic." if rg.extras.auto_lanes.has(node) else "The usual lanes.") + " Click a lane to change where it leads. A turn that no lane allows is forbidden."
	elif not LaneControl.bans(rg, node).is_empty():
		var away: int = roundi(float(rg.extras.turned_away.get(node, 0.0)))
		var rest: String = "" if gain == 0 else " For the cars that still come here it passes %d%% %s." % [absi(gain), "more" if gain > 0 else "fewer"]
		_summary.text = ("You forbid a turn. About %s cars a day made it and must now go another way, which can fill other roads." % UiTheme.number(away) if away > 0 else "You forbid a turn that hardly anyone made.") + rest
	elif gain == 0:
		_summary.text = "Your lanes. They pass as many cars as the usual ones."
	else:
		_summary.text = "Your lanes. This junction passes %d%% %s cars than with the usual ones." % [absi(gain), "more" if gain > 0 else "fewer"]


## Show what actually controls this junction, independently of who chose its lanes.
func _refresh_control() -> void:
	var rg: RoadGraph = _world.road_graph
	var current: String = rg.junction_control(node)
	var manual: bool = rg.extras.junction.has(node)
	var label: String = str({"stop": "Stop signs", "lights": "Traffic lights", "free": "Free flow", "round": "Roundabout"}.get(current, current))
	_control_summary.text = "%s · %s" % [label, "player choice" if manual else "automatic"]
	if current == "lights" and rg.extras.signal_plans.has(node):
		var plan: Dictionary = rg.extras.signal_plans[node]
		_control_summary.text += " · %.0fs signal cycle" % float(plan.get("cycle_duration_s", 0.0))
	for choice: String in _control_buttons:
		var button: Button = _control_buttons[choice]
		button.disabled = (choice == current and manual) or (choice == "auto" and not manual)
		if CityStart.is_historic_highway(_world, node):
			button.disabled = true
			button.tooltip_text = CityStart.HISTORIC_HIGHWAY_MSG


func _choose_control(choice: String) -> void:
	if not _world.command_bus.set_junction(node, choice):
		_control_summary.text = _world.last_action_error


func _row(at: Dictionary, arm: int, turns: PackedFloat32Array) -> Control:
	var rg: RoadGraph = _world.road_graph
	var ways: int = LaneControl.movements(rg, node, at, arm)
	var lanes: Array = LaneControl.lanes(rg, node, at, arm)
	var cars: float = 0.0
	for to: int in range(4):
		cars += turns[arm * 4 + to]
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", UiTheme.SPACE_6)
	var text: String = "From the %s\n%s cars a day" % [ARM_NAMES[arm], UiTheme.number(roundi(cars))]
	var missing: PackedStringArray = PackedStringArray()
	for way: Array in [[LaneControl.LEFT, "left"], [LaneControl.AHEAD, "ahead"], [LaneControl.RIGHT, "right"]]:
		if (ways & ~LaneControl.allowed(lanes) & int(way[0])) != 0:
			missing.append(str(way[1]))
	if not missing.is_empty():
		text += "\nNot allowed: " + ", ".join(missing)
	var label: Label = UiTheme.label(text, UiTheme.FONT_SMALL, UiTheme.TEXT if missing.is_empty() else UiTheme.WARN)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = 142.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(label)
	for i: int in range(lanes.size()):
		var btn: LaneButton = LaneButton.new()
		btn.mask = int(lanes[i])
		btn.custom_minimum_size = BUTTON_SIZE
		UiTheme.enable_keyboard(btn)
		btn.tooltip_text = "Click to change where this lane leads"
		btn.pressed.connect(change_lane.bind(arm, i))
		line.add_child(btn)
	return line


## A button on every lane just before the junction, so a lane can be changed where it is.
func _rebuild_on_road(at: Dictionary) -> void:
	for child: Node in _arrows.get_children():
		_arrows.remove_child(child)
		child.queue_free()
	_on_road.clear()
	var rg: RoadGraph = _world.road_graph
	for arm_v: Variant in at:
		var arm: int = int(arm_v)
		if not LaneControl.comes_in(rg, node, int(at[arm])) or LaneControl.movements(rg, node, at, arm) == 0:
			continue
		var lanes: Array = LaneControl.lanes(rg, node, at, arm)
		for i: int in range(lanes.size()):
			var btn: LaneButton = LaneButton.new()
			btn.mask = int(lanes[i])
			btn.size = ROAD_BUTTON
			btn.pivot_offset = ROAD_BUTTON * 0.5
			btn.focus_mode = Control.FOCUS_NONE
			btn.tooltip_text = "Click to change where this lane leads"
			var back: StyleBoxFlat = StyleBoxFlat.new()
			back.bg_color = Color(UiTheme.PANEL, 0.90)
			back.set_corner_radius_all(5)
			back.set_border_width_all(1)
			back.border_color = UiTheme.HAIRLINE
			btn.add_theme_stylebox_override("normal", back)
			var hover: StyleBoxFlat = back.duplicate() as StyleBoxFlat
			hover.bg_color = back.bg_color.lightened(0.12)
			btn.add_theme_stylebox_override("hover", hover)
			var pressed: StyleBoxFlat = back.duplicate() as StyleBoxFlat
			pressed.bg_color = back.bg_color.lightened(0.22)
			btn.add_theme_stylebox_override("pressed", pressed)
			btn.pressed.connect(change_lane.bind(arm, i))
			_arrows.add_child(btn)
			_on_road.append({"button": btn, "arm": arm, "index": i, "count": lanes.size()})


## Where the lanes of one road into the junction are in the city: the middle of the lane, two tiles short of the junction.
func lane_spot(arm: int, index: int, count: int) -> Vector3:
	var rg: RoadGraph = _world.road_graph
	var ts: float = _world.terrain.tile_size
	var out: Vector2i = RoadGraph.DIRS[arm]
	var tile: Vector2i = node + out * 2 if rg.has_road(node + out * 2) else node + out
	var eid: int = rg.get_edge_for_tile(node + out)
	var ahead: Vector2 = -Vector2(out)
	var left: Vector2 = Vector2(ahead.y, -ahead.x)
	var half_road: float = StreetEdges.half_width(rg.get_road_type(node + out), ts)
	var inner: float = -half_road if eid >= 0 and int(rg.edges[eid]["flow"]) != 0 else 0.3
	var off: float = lerpf(half_road, inner, (float(index) + 0.5) / float(count))
	var at: Vector2 = (Vector2(tile) + Vector2(0.5, 0.5)) * ts + left * off
	return Vector3(at.x, _world.terrain.get_tile_height(tile.x, tile.y) + 0.3, at.y)


## Keeps the buttons on their lanes as the camera moves, turned the way the cars drive. They never overlap, however far out.
func _process(_delta: float) -> void:
	if _arrows == null:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	_arrows.visible = _panel.visible and camera != null
	if not _arrows.visible:
		return
	for entry: Dictionary in _on_road:
		var btn: Button = entry["button"] as Button
		var arm: int = int(entry["arm"])
		var count: int = int(entry["count"])
		var first: Vector3 = lane_spot(arm, 0, count)
		var last: Vector3 = lane_spot(arm, count - 1, count)
		var middle: Vector3 = (first + last) * 0.5
		btn.visible = not camera.is_position_behind(middle)
		if not btn.visible:
			continue
		var centre: Vector2 = camera.unproject_position(middle)
		var row: Vector2 = camera.unproject_position(last) - camera.unproject_position(first)
		var gap: float = maxf(row.length() / float(maxi(1, count - 1)), ROAD_BUTTON.x + 2.0)
		var across: Vector2 = row.normalized() if count > 1 else Vector2.RIGHT
		btn.position = centre + across * gap * (float(int(entry["index"])) - float(count - 1) * 0.5) - ROAD_BUTTON * 0.5
		var forward: Vector3 = Vector3(-RoadGraph.DIRS[arm].x, 0.0, -RoadGraph.DIRS[arm].y)
		btn.rotation = Vector2.UP.angle_to(camera.unproject_position(middle + forward * 4.0) - centre)


## Moves one lane on to its next set of arrows.
func change_lane(arm: int, index: int) -> void:
	var rg: RoadGraph = _world.road_graph
	var at: Dictionary = LaneControl.arms(rg, node)
	var ways: int = LaneControl.movements(rg, node, at, arm)
	var layout: Array = [[], [], [], []]
	for a_v: Variant in at:
		layout[int(a_v)] = LaneControl.lanes(rg, node, at, int(a_v)).duplicate()
	var mask: int = int((layout[arm] as Array)[index])
	for _i: int in range(7):
		mask = mask % 7 + 1
		if (mask & ways) == mask:
			break
	(layout[arm] as Array)[index] = mask
	_world.command_bus.set_lanes(node, layout)


## Always answers, also when there is nothing better.
func use_best() -> void:
	var rg: RoadGraph = _world.road_graph
	var at: Dictionary = LaneControl.arms(rg, node)
	var best: Array = LaneControl.best(_world, node)
	var same: bool = true
	for arm_v: Variant in at:
		var arm: int = int(arm_v)
		same = same and ((best[arm] as Array).is_empty() or best[arm] == LaneControl.lanes(rg, node, at, arm))
	if same:
		_summary.text = "These lanes are already the best for today's traffic."
	else:
		_world.command_bus.set_lanes(node, best)
		if not rg.extras.lanes.has(node):
			_summary.text = "The usual lanes are the best for today's traffic, so they are back."


## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel


func close() -> void:
	if _panel != null:
		_panel.visible = false
		_arrows.visible = false
