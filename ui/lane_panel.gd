class_name LanePanel
extends CanvasLayer
## Turning lanes of one junction: a row for each road into it with a button per lane. A click on a lane changes where it leads.

const ARM_NAMES: Array[String] = ["north", "east", "south", "west"]
const BUTTON_SIZE: Vector2 = Vector2(48, 48)

var node: Vector2i = Vector2i(-1, -1)
var _world: SimWorld
var _panel: PanelContainer
var _rows: VBoxContainer
var _summary: Label


## One lane, drawn as the arrows painted on the road.
class LaneButton:
	extends Button

	var mask: int = 0

	func _draw() -> void:
		var mid: Vector2 = size * 0.5
		var foot: Vector2 = mid + Vector2(0, 15)
		var tint: Color = UiTheme.TEXT
		draw_line(foot, mid + Vector2(0, 2), tint, 3.0)
		if (mask & LaneControl.AHEAD) != 0:
			draw_line(mid + Vector2(0, 2), mid + Vector2(0, -9), tint, 3.0)
			draw_colored_polygon(PackedVector2Array([mid + Vector2(-6, -8), mid + Vector2(6, -8), mid + Vector2(0, -17)]), tint)
		for side: float in [-1.0, 1.0]:
			if (mask & (LaneControl.LEFT if side < 0.0 else LaneControl.RIGHT)) != 0:
				draw_line(mid + Vector2(0, 2), mid + Vector2(9 * side, 2), tint, 3.0)
				draw_colored_polygon(PackedVector2Array([mid + Vector2(8 * side, -4), mid + Vector2(8 * side, 8), mid + Vector2(17 * side, 2)]), tint)


func setup(p_world: SimWorld) -> void:
	_world = p_world
	if _panel == null:
		_build_ui()
	_panel.visible = false
	if not _world.road_tiles_changed.is_connected(_on_roads_changed):
		_world.road_tiles_changed.connect(_on_roads_changed)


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
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = UiTheme.WINDOW_TOP
	_panel.offset_right = -12.0
	_panel.custom_minimum_size = Vector2(380, 0)
	add_child(_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	var head: HBoxContainer = HBoxContainer.new()
	box.add_child(head)
	var title: Label = UiTheme.label("Turning lanes", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.button("Close", close))
	_summary = UiTheme.label("", 13, UiTheme.MUTED)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.custom_minimum_size = Vector2(360, 0)
	box.add_child(_summary)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	box.add_child(_rows)
	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	box.add_child(foot)
	foot.add_child(UiTheme.button("Best for this traffic", use_best, "Picks the lanes that pass the most of today's cars. Every turn stays allowed"))
	foot.add_child(UiTheme.button("Usual lanes", func() -> void: _world.command_bus.set_lanes(node, []), "Gives the junction back to the game"))


func _rebuild() -> void:
	for child: Node in _rows.get_children():
		child.queue_free()
	var rg: RoadGraph = _world.road_graph
	var turns: PackedFloat32Array = LaneControl.count_turns(_world, node)
	var at: Dictionary = LaneControl.arms(rg, node)
	for arm: int in range(4):
		if at.has(arm) and LaneControl.comes_in(rg, node, int(at[arm])) and LaneControl.movements(rg, node, at, arm) != 0:
			_rows.add_child(_row(at, arm, turns))
	var widest: int = 1
	for arm_v: Variant in at:
		widest = maxi(widest, LaneControl.lane_count(rg, int(at[arm_v])))
	var gain: int = roundi((float(rg.extras.lane_fit.get(node, 1.0)) - 1.0) * 100.0)
	if not rg.extras.lanes.has(node):
		if widest == 1:
			_summary.text = "Every road here has one lane each way, so you can only forbid turns. Avenues and one-way roads have lanes to share out."
			return
		_summary.text = "The usual lanes. Click a lane to change where it leads. A turn that no lane allows is forbidden."
	elif not LaneControl.bans(rg, node).is_empty():
		var away: int = roundi(float(rg.extras.turned_away.get(node, 0.0)))
		var rest: String = "" if gain == 0 else " For the cars that still come here it passes %d%% %s." % [absi(gain), "more" if gain > 0 else "fewer"]
		_summary.text = ("You forbid a turn. About %s cars a day made it and must now go another way, which can fill other roads." % UiTheme.number(away) if away > 0 else "You forbid a turn that hardly anyone made.") + rest
	elif gain == 0:
		_summary.text = "Your lanes. They pass as many cars as the usual ones."
	else:
		_summary.text = "Your lanes. This junction passes %d%% %s cars than with the usual ones." % [absi(gain), "more" if gain > 0 else "fewer"]


func _row(at: Dictionary, arm: int, turns: PackedFloat32Array) -> Control:
	var rg: RoadGraph = _world.road_graph
	var ways: int = LaneControl.movements(rg, node, at, arm)
	var lanes: Array = LaneControl.lanes(rg, node, at, arm)
	var cars: float = 0.0
	for to: int in range(4):
		cars += turns[arm * 4 + to]
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var text: String = "From the %s\n%s cars a day" % [ARM_NAMES[arm], UiTheme.number(roundi(cars))]
	var missing: PackedStringArray = PackedStringArray()
	for way: Array in [[LaneControl.LEFT, "left"], [LaneControl.AHEAD, "ahead"], [LaneControl.RIGHT, "right"]]:
		if (ways & ~LaneControl.allowed(lanes) & int(way[0])) != 0:
			missing.append(str(way[1]))
	if not missing.is_empty():
		text += "\nNot allowed: " + ", ".join(missing)
	var label: Label = UiTheme.label(text, 13, UiTheme.TEXT if missing.is_empty() else UiTheme.WARN)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	for i: int in range(lanes.size()):
		var btn: LaneButton = LaneButton.new()
		btn.mask = int(lanes[i])
		btn.custom_minimum_size = BUTTON_SIZE
		btn.focus_mode = Control.FOCUS_NONE
		btn.tooltip_text = "Click to change where this lane leads"
		btn.pressed.connect(change_lane.bind(arm, i))
		line.add_child(btn)
	return line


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
