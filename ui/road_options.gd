class_name RoadOptions
extends VBoxContainer
## The row above the road cards: how the road is drawn (straight, curved, diagonal), whether it is a bridge or tunnel, and one-way.

const SHAPES: Array[Dictionary] = [
	{"id": RoadShapes.Shape.STRAIGHT, "label": "Straight", "tip": "A straight road along the longer side"},
	{"id": RoadShapes.Shape.CURVE, "label": "Curve", "tip": "A quarter turn. Press F to turn it the other way"},
	{"id": RoadShapes.Shape.FREE, "label": "Diagonal", "tip": "A road at any angle"},
	{"id": RoadShapes.Shape.BEND, "label": "Bend", "tip": "Three clicks: the start, where it bends, the end. Right click cancels"},
]
## The sizes of the two wide kinds of road, picked after the Avenue or Highway card.
const SIZES: Array = [
	[{"id": "avenue", "label": "4 lanes"}, {"id": "boulevard", "label": "6 lanes"}, {"id": "grand_boulevard", "label": "8 lanes"}],
	[{"id": "highway", "label": "6 lanes"}, {"id": "expressway", "label": "8 lanes"}],
]
const LEVELS: Array[Dictionary] = [
	{"id": "auto", "label": "Auto", "tip": "On the ground, and a bridge over water or a tunnel through a hill by itself. The price is shown before you build"},
	{"id": "ground", "label": "Ground", "tip": "On the ground"},
	{"id": "bridge", "label": "Bridge", "tip": "Raised over water, valleys or steep land. Needs three tiles or more. Costs 4 times as much"},
	{"id": "tunnel", "label": "Tunnel", "tip": "Under steep land. Needs three tiles or more. Costs 6 times as much"},
]

var _state: ToolState
var _world: SimWorld
var _shape_buttons: Dictionary = {}
var _level_buttons: Dictionary = {}
var _lane_buttons: Dictionary = {}
var _lane_row: HBoxContainer
var _one_way: Button
var _flip: bool = false
var _bridge_choice: OptionButton
var _bridge_row: HBoxContainer
var _priced_road: String = ""


func setup(state: ToolState, world: SimWorld) -> void:
	_state = state
	_world = world
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_priced_road = ""
	_shape_buttons.clear()
	_level_buttons.clear()
	_lane_buttons.clear()
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.SPACE_6)
	add_child(row)
	add_theme_constant_override("separation", UiTheme.SPACE_6)
	row.add_child(UiTheme.label("Draw", UiTheme.FONT_SMALL, UiTheme.MUTED))
	for item: Dictionary in SHAPES:
		var id: RoadShapes.Shape = item["id"] as RoadShapes.Shape
		var b: Button = UiTheme.button(str(item["label"]), func() -> void: _pick_shape(id), str(item["tip"]))
		b.toggle_mode = true
		_shape_buttons[id] = b
		row.add_child(b)
	row.add_child(VSeparator.new())
	row.add_child(UiTheme.label("Build as", UiTheme.FONT_SMALL, UiTheme.MUTED))
	for item: Dictionary in LEVELS:
		var lid: String = str(item["id"])
		var b2: Button = UiTheme.button(str(item["label"]), func() -> void: _pick_level(lid), str(item["tip"]))
		b2.toggle_mode = true
		_level_buttons[lid] = b2
		row.add_child(b2)
	row.add_child(VSeparator.new())
	_one_way = UiTheme.button("One-way", func() -> void: _toggle_one_way(), "Cars go one way only, the way you draw the road (O)")
	_one_way.toggle_mode = true
	row.add_child(_one_way)
	_lane_row = HBoxContainer.new()
	_lane_row.add_theme_constant_override("separation", UiTheme.SPACE_6)
	row.add_child(_lane_row)
	_lane_row.add_child(VSeparator.new())
	for group: Array in SIZES:
		for item: Dictionary in group:
			var rid: String = str(item["id"])
			var b3: Button = UiTheme.button(str(item["label"]), func() -> void: _pick_size(rid), "How many lanes in all")
			b3.toggle_mode = true
			_lane_buttons[rid] = b3
			_lane_row.add_child(b3)
	_bridge_row = HBoxContainer.new()
	add_child(_bridge_row)
	_bridge_row.add_child(UiTheme.label("Bridge type", UiTheme.FONT_SMALL, UiTheme.MUTED))
	_bridge_choice = OptionButton.new()
	_bridge_choice.item_selected.connect(func(index: int) -> void:
		_state.bridge_style = str(_bridge_choice.get_item_metadata(index)))
	_bridge_row.add_child(_bridge_choice)
	_bridge_row.add_child(UiTheme.label("Extra cost per deck tile · full price while drawing", UiTheme.FONT_SMALL, UiTheme.MUTED))

	refresh()


func refresh() -> void:
	if _state == null:
		return
	_bridge_row.visible = _state.road_level in ["auto", "bridge"]
	if _priced_road != _state.road_type:
		BridgeChoice.fill(_bridge_choice, _world.road_graph, _state.road_type, _state.bridge_style)
		_priced_road = _state.road_type
	for id_v: Variant in _shape_buttons.keys():
		var is_curve: bool = _state.road_shape == RoadShapes.Shape.CURVE or _state.road_shape == RoadShapes.Shape.CURVE_FLIP
		var on: bool = id_v == _state.road_shape or (id_v == RoadShapes.Shape.CURVE and is_curve)
		(_shape_buttons[id_v] as Button).set_pressed_no_signal(on)
	for lid_v: Variant in _level_buttons.keys():
		var locked: bool = _world != null and not _world.milestones.is_unlocked(str(lid_v)) and str(lid_v) not in ["ground", "auto"]
		(_level_buttons[lid_v] as Button).disabled = locked
		(_level_buttons[lid_v] as Button).set_pressed_no_signal(str(lid_v) == _state.road_level)
	var one_way_locked: bool = _world != null and not _world.milestones.is_unlocked("one_way")
	_one_way.disabled = one_way_locked
	_one_way.set_pressed_no_signal(_state.one_way)
	var shown: Array = []
	for group: Array in SIZES:
		if group.any(func(item: Dictionary) -> bool: return str(item["id"]) == _state.road_type):
			shown = group
	_lane_row.visible = not shown.is_empty()
	for rid_v: Variant in _lane_buttons.keys():
		var b: Button = _lane_buttons[rid_v] as Button
		b.visible = shown.any(func(item: Dictionary) -> bool: return str(item["id"]) == str(rid_v))
		b.disabled = _world != null and not _world.milestones.is_unlocked(str(rid_v))
		b.set_pressed_no_signal(str(rid_v) == _state.road_type)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or not is_visible_in_tree() or _state == null:
		return
	if key.keycode == KEY_F and (_state.road_shape == RoadShapes.Shape.CURVE or _state.road_shape == RoadShapes.Shape.CURVE_FLIP):
		_flip = not _flip
		_state.road_shape = RoadShapes.Shape.CURVE_FLIP if _flip else RoadShapes.Shape.CURVE
		refresh()
	elif key.keycode == KEY_O:
		call_deferred("refresh")


func _pick_shape(id: RoadShapes.Shape) -> void:
	if id == RoadShapes.Shape.CURVE and _flip:
		id = RoadShapes.Shape.CURVE_FLIP
	_state.road_shape = id
	refresh()


func _pick_size(road_type: String) -> void:
	_state.road_type = road_type
	refresh()


func _pick_level(level_id: String) -> void:
	_state.road_level = level_id
	refresh()


func _toggle_one_way() -> void:
	_state.one_way = not _state.one_way
	refresh()
