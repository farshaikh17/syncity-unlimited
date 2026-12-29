class_name GuidePanel
extends CanvasLayer
## Step-by-step start for new players. It watches the city and moves on by itself when a step is done.

signal tool_requested(category: String, item_label: String)
signal hide_requested()
## The build menu that the current step needs, or "" when no step is showing. The toolbar makes that button glow.
signal step_changed(category: String)

const CHECK_SECONDS: float = 0.5
const STEPS: Array[Dictionary] = [
	{"title": "Build a road", "text": "Choose Roads at the bottom, then hold the left mouse button and drag on flat land. Make it about 15 tiles long, and add a few side streets.", "category": "roads", "item": "Street"},
	{"title": "Add power", "text": "Place a Wind Turbine right beside your road. Roads carry power and water to everything next to them. One turbine runs about 25 small buildings, so add a second one soon.", "category": "power", "item": "Wind Turbine"},
	{"title": "Make space for homes", "text": "Drag Small Homes along both sides of the road. People build the houses themselves.", "category": "homes", "item": "Small Homes"},
	{"title": "Give people work", "text": "Drag Workshops along a road a little away from the homes, because they make smoke. They need power too.", "category": "industry", "item": "Workshops"},
	{"title": "Add shops", "text": "Drag some Small Shops near the homes. Open Demand at the top to see what the city wants next.", "category": "shops", "item": "Small Shops"},
	{"title": "Bring water", "text": "Place a Water Tower beside a road. Bigger buildings can't grow without water.", "category": "water", "item": "Water Tower"},
	{"title": "Grow to 60 people", "text": "Let time run, and speed it up at the top. Add more homes and power when the city asks. At 60 people you get police, schools and apartments.", "category": "homes", "item": "Small Homes"},
	{"title": "Add your first services", "text": "Build a police station, school, clinic or fire station beside a road. Land around it becomes worth more. Watch the monthly cost.", "category": "services", "item": "Police"},
]

var _world: SimWorld
var _panel: PanelContainer
var _left_inset: float = 0.0
var _progress: Label
var _title: Label
var _text: Label
var _button: Button
var _step: int = -1
var _completed: int = -1
var _timer: float = 0.0
var _hidden: bool = false


func setup(p_world: SimWorld, p_show: bool) -> void:
	_world = p_world
	_build_ui()
	_step = -1
	_completed = -1
	_timer = 0.0
	# Someone who already has a running town doesn't need the first steps.
	_hidden = not p_show or _world.demand_model.pop_total >= 400
	_panel.visible = not _hidden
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
	_hidden = false
	_panel.visible = true
	_step = -1
	_completed = -1
	_check()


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
	var completed: int = done.count(true)
	if next == _step and completed == _completed:
		return
	_step = next
	_completed = completed
	if _step >= STEPS.size():
		_progress.text = "Guide finished · %d of %d complete" % [_completed, STEPS.size()]
		_title.text = "Your town works!"
		_text.text = "Keep an eye on Demand at the top, your money, and the warnings. Next goal: 200 people opens avenues, gas power and towers."
		_button.visible = false
		step_changed.emit("")
		return
	var step: Dictionary = STEPS[_step]
	step_changed.emit(str(step["category"]))
	_progress.text = "Getting started · %d of %d complete\nStep %d" % [_completed, STEPS.size(), _step + 1]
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
		if str((s_v as Dictionary).get("def_id", "")) != "park":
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
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(14))
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_panel.offset_left = UiTheme.SCREEN_EDGE
	# Leave room for the city summary, demand and the adviser chip.
	_panel.offset_top = UiTheme.WINDOW_TOP + 140.0
	_panel.custom_minimum_size = Vector2(290, 0)
	add_child(_panel)
	set_left_inset(_left_inset)
	_panel.visibility_changed.connect(_apply_theme)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	_panel.add_child(box)
	_progress = UiTheme.label("", 13, UiTheme.MUTED)
	box.add_child(_progress)
	_title = UiTheme.label("", 18)
	box.add_child(_title)
	_text = UiTheme.label("", 14)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(270, 0)
	box.add_child(_text)
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	_button = UiTheme.button("Pick This Tool", func() -> void:
		if _step >= 0 and _step < STEPS.size():
			tool_requested.emit(str(STEPS[_step]["category"]), str(STEPS[_step]["item"])))
	UiTheme.enable_keyboard(_button)
	row.add_child(_button)
	var hide: Button = UiTheme.button("Hide Guide", func() -> void:
		_hidden = true
		_panel.visible = false
		step_changed.emit("")
		hide_requested.emit())
	UiTheme.enable_keyboard(hide)
	row.add_child(hide)
	UiTheme.add_listener(_apply_theme)



func _apply_theme() -> void:
	if not _panel.visible or _progress == null:
		return
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(14))
	_progress.add_theme_color_override("font_color", UiTheme.MUTED)
	_title.add_theme_color_override("font_color", UiTheme.TEXT)
	_text.add_theme_color_override("font_color", UiTheme.TEXT)
