class_name GuidePanel
extends CanvasLayer
## Step-by-step start for new players. It watches the city and moves on by itself when a step is done.

signal tool_requested(category: String, item_label: String)
signal hide_requested()
## The build menu that the current step needs, or "" when no step is showing. The toolbar makes that button glow.
signal step_changed(category: String)

const CHECK_SECONDS: float = 0.5
const STEPS: Array[Dictionary] = [
	{"title": "Build a road", "text": "Choose Roads in the build menu, then hold the left mouse button and drag on flat land. Make it about 15 tiles long, and add a few side streets.", "category": "roads", "item": "Street"},
	{"title": "Add power", "text": "Place a Wind Turbine right beside your road. Roads carry power and water to everything next to them. One turbine runs about 25 small buildings, so add a second one soon.", "category": "power", "item": "Wind Turbine"},
	{"title": "Make space for homes", "text": "Drag Small Homes along both sides of the road. People build the houses themselves.", "category": "homes", "item": "Small Homes"},
	{"title": "Give people work", "text": "Drag Workshops along a road a little away from the homes, because they make smoke. They need power too.", "category": "industry", "item": "Workshops"},
	{"title": "Add shops", "text": "Drag some Small Shops near the homes. Open Needs & Demand at the top to see what the city wants next.", "category": "shops", "item": "Small Shops"},
	{"title": "Bring water", "text": "Place a Water Tower beside a road. Bigger buildings can't grow without water.", "category": "water", "item": "Water Tower"},
	{"title": "Grow to 60 people", "text": "Let time run, and speed it up at the top. Add more homes and power when the city asks. You can add police, schools and apartments whenever needed.", "category": "homes", "item": "Small Homes"},
	{"title": "Add your first services", "text": "Build a police station, school, clinic or fire station beside a road. Land around it becomes worth more. Watch the monthly cost.", "category": "services", "item": "Police"},
]

var _world: SimWorld
var _panel: PanelContainer
var _left_inset: float = 0.0
var _progress: Label
var _title: Label
var _text: Label
var _button: Button
var _next_button: Button
var _replay_index: int = -1
var _replay_waiting: bool = false
var _step: int = -1
var _completed: int = -1
var _timer: float = 0.0
var _hidden: bool = false
var _build_dock_right: bool = false
var _obscured: bool = false


func setup(p_world: SimWorld, p_show: bool) -> void:
	_world = p_world
	_build_ui()
	_step = -1
	_completed = -1
	_timer = 0.0
	_replay_index = -1
	_replay_waiting = false
	# Someone who already has a running town doesn't need the first steps.
	_hidden = not p_show or _world.history.tutorial_skipped or _world.demand_model.pop_total >= 400
	_update_visibility()
	if _hidden:
		step_changed.emit("")
	_check()


func get_step() -> int:
	return _step


## Resume the actual city progress, even for a city that has grown past the
## automatic first-time guide threshold.
func resume() -> void:
	if _world == null:
		return
	_world.history.tutorial_skipped = false
	_hidden = false
	_replay_index = -1
	_replay_waiting = false
	_update_visibility()
	_step = -1
	_completed = -1
	_check()


## Review the instructions from step one without changing the city.
## Already completed goals can be reviewed with Next; new goals tick off automatically.
func replay() -> void:
	if _world == null:
		return
	resume()
	_replay_index = 0
	_replay_waiting = false
	_step = -1
	_check()


func skip() -> void:
	if _world != null:
		_world.history.tutorial_skipped = true
	_hidden = true
	_update_visibility()
	step_changed.emit("")
	hide_requested.emit()


func _next_replay_step() -> void:
	if _replay_index < 0 or _replay_index >= STEPS.size():
		return
	if not _step_states(_world)[_replay_index]:
		return
	_replay_index += 1
	_replay_waiting = false
	_check()


## Keep the guide reachable while the build rail is open on either side.
func set_build_dock_right(right: bool) -> void:
	_build_dock_right = right
	if _panel == null:
		return
	var anchor: float = 0.0 if right else 1.0
	var width: float = _panel.get_combined_minimum_size().x
	_panel.anchor_left = anchor
	_panel.anchor_right = anchor
	_panel.grow_horizontal = Control.GROW_DIRECTION_END if right else Control.GROW_DIRECTION_BEGIN
	_panel.offset_left = UiTheme.SCREEN_EDGE if right else -UiTheme.SCREEN_EDGE - width
	_panel.offset_right = UiTheme.SCREEN_EDGE + width if right else -UiTheme.SCREEN_EDGE


## Opening another panel on the same edge must not hide its controls behind
## this guide. This does not dismiss the guide or lose its completed steps.
func set_obscured(obscured: bool) -> void:
	_obscured = obscured
	_update_visibility()


func _update_visibility() -> void:
	if _panel != null:
		_panel.visible = not _hidden and not _obscured


func _process(delta: float) -> void:
	if _world == null or _hidden:
		return
	_timer += delta
	if _timer >= CHECK_SECONDS:
		_timer = 0.0
		_check()


func _check() -> void:
	if _hidden:
		return
	var done: Array[bool] = _step_states(_world)
	var next: int = done.find(false)
	if next < 0:
		next = STEPS.size()
	if _replay_index >= 0:
		if _replay_index < STEPS.size():
			if _replay_waiting and done[_replay_index]:
				_replay_index += 1
				_replay_waiting = false
			if _replay_index < STEPS.size() and not done[_replay_index]:
				_replay_waiting = true
		next = _replay_index
	var completed: int = done.count(true)
	if next == _step and completed == _completed and (_replay_index < 0 or next >= STEPS.size() or _next_button.visible == done[next]):
		return
	_step = next
	_completed = completed
	if _step >= STEPS.size():
		_progress.text = "Guide finished · %d of %d complete" % [_completed, STEPS.size()]
		_title.text = "Your town works!"
		_text.text = "Keep an eye on Needs & Demand, your money and the warnings. Expand roads and services as your city grows."
		_button.visible = false
		_next_button.visible = false
		step_changed.emit("")
		return
	var step: Dictionary = STEPS[_step]
	step_changed.emit(str(step["category"]))
	var heading: String = "Review guide" if _replay_index >= 0 else "Getting started"
	_progress.text = "%s · %d of %d complete\nStep %d" % [heading, _completed, STEPS.size(), _step + 1]
	_next_button.visible = _replay_index >= 0 and done[_step]
	if _next_button.visible:
		_progress.text += " · Already done"
	_title.text = str(step["title"])
	_text.text = str(step["text"])
	_button.visible = true


## The first thing on the list this city doesn't have yet.
static func first_open_step(world: SimWorld) -> int:
	var first: int = _step_states(world).find(false)
	return STEPS.size() if first < 0 else first


static func _step_states(world: SimWorld) -> Array[bool]:
	var lots: Array[int] = [0, 0, 0, 0]
	for lot_v: Variant in world.lot_subdivider.lots.values():
		lots[Zones.category_of(int((lot_v as Dictionary)["zone_type"]))] += 1
	var has_service: bool = false
	for s_v: Variant in world.services.service_buildings.values():
		var service: Dictionary = s_v as Dictionary
		var definition: Dictionary = world.services.get_def(str(service.get("def_id", "")))
		if str(definition.get("category", "")) in ["police", "fire", "health", "education"]:
			has_service = true
	var player_roads: int = world.road_graph.road_tiles.size() - world.road_graph.extras.historic.size()
	return [
		player_roads >= 12,
		_has_connected(world, "power_plant"),
		lots[Zones.Category.RESIDENTIAL] >= 6,
		lots[Zones.Category.INDUSTRIAL] >= 2,
		lots[Zones.Category.COMMERCIAL] >= 2,
		_has_connected(world, "water_source"),
		world.demand_model.pop_total >= 60,
		has_service,
	]


## True when a plant of this kind stands beside a road.
static func _has_connected(world: SimWorld, kind: String) -> bool:
	for u_v: Variant in world.utilities.utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		if str(u["kind"]) != kind:
			continue
		var area: Rect2i = Rect2i(u["origin"] as Vector2i, u["size"] as Vector2i)
		for y: int in range(area.position.y, area.end.y):
			for x: int in range(area.position.x, area.end.x):
				for d: Vector2i in RoadGraph.DIRS:
					if world.road_graph.has_road(Vector2i(x, y) + d):
						return true
	return false


## Keeps the guide beside the build dock instead of on top of it.
func set_left_inset(inset: float) -> void:
	_left_inset = inset
	if _panel != null:
		_panel.offset_left = UiTheme.SCREEN_EDGE + inset
		_panel.offset_right = _panel.offset_left + _panel.custom_minimum_size.x


func _build_ui() -> void:
	if _panel != null:
		return
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_panel.offset_left = UiTheme.SCREEN_EDGE
	# Leave room for the city summary, demand and the adviser chip.
	_panel.offset_top = UiTheme.WINDOW_TOP + 140.0
	_panel.custom_minimum_size = Vector2(320, 0)
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	add_child(_panel)
	set_left_inset(_left_inset)
	_panel.visibility_changed.connect(_apply_theme)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SPACE_10)
	_panel.add_child(box)
	_progress = UiTheme.label("", UiTheme.FONT_SMALL, UiTheme.MUTED)
	box.add_child(_progress)
	_title = UiTheme.label("", UiTheme.FONT_TITLE_SMALL)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var guide_head: HBoxContainer = HBoxContainer.new()
	guide_head.add_child(_title)
	box.add_child(guide_head)
	WheelStyle.band_header(guide_head, _title)
	_text = UiTheme.label("", UiTheme.FONT_BODY)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(292, 0)
	box.add_child(_text)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.SPACE_8)
	box.add_child(row)
	_button = UiTheme.button("Pick This Tool", func() -> void:
		if _step >= 0 and _step < STEPS.size():
			tool_requested.emit(str(STEPS[_step]["category"]), str(STEPS[_step]["item"])))
	_button.custom_minimum_size.y = 42
	_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.enable_keyboard(_button)
	row.add_child(_button)
	var hide: Button = UiTheme.button("Hide Guide", skip)
	hide.tooltip_text = "Skip this tutorial for this city. Resume or replay it from Help."
	hide.custom_minimum_size.y = 42
	UiTheme.enable_keyboard(hide)
	row.add_child(hide)
	_next_button = UiTheme.button("Next step", _next_replay_step)
	_next_button.custom_minimum_size.y = 42
	UiTheme.enable_keyboard(_next_button)
	_next_button.visible = false
	box.add_child(_next_button)
	set_build_dock_right(_build_dock_right)
	UiTheme.add_listener(_apply_theme)



func _apply_theme() -> void:
	if not _panel.visible or _progress == null:
		return
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))
	_progress.add_theme_color_override("font_color", UiTheme.MUTED)
	_title.add_theme_color_override("font_color", WheelStyle.on_accent())
	_text.add_theme_color_override("font_color", UiTheme.TEXT)
