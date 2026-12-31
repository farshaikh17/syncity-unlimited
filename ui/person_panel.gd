class_name PersonPanel
extends CanvasLayer
## A clicked person on foot: their day (home, work or school, shops, home) and where they are now.
## Follow plays their day: a marker goes from place to place along their roads and the camera goes with it (see PersonJourney). Nothing is stored.

var _world: SimWorld
var _camera: CameraRig
var _day_night: DayNightController
var _panel: PanelContainer
var _title: Label
var _body: Label
var _tracking: Label
var _follow_btn: Button
var _day: Dictionary = {}
var _hour_shown: int = -1
var _steps: Array[Dictionary] = []
var _played: float = 0.0
var _marker: MeshInstance3D
var following: bool = false


func setup(p_world: SimWorld, p_camera: CameraRig, p_day_night: DayNightController) -> void:
	_world = p_world
	_camera = p_camera
	_day_night = p_day_night
	if _panel == null:
		_build_ui()
	_close()


func show_person(info: Dictionary) -> void:
	if _world == null or info.is_empty():
		return
	_day = PersonDay.plan(_world, info["tile"] as Vector2i, int(info["seed"]))
	_title.text = str(_day.get("name", "Someone on foot"))
	_hour_shown = -1
	_refresh()
	_panel.visible = true
	_set_follow(false)


## The window itself, so the game can keep one open at a time.
func get_window_control() -> Control:
	return _panel


func is_open() -> bool:
	return _panel != null and _panel.visible and visible


func is_following() -> bool:
	return following and bool(_day.get("ok", false))


## Called every frame: while following, moves the person along their day; otherwise refreshes the text when the hour changes.
func update_follow(delta: float = 0.0) -> void:
	if _marker != null:
		_marker.visible = visible and is_following()
	if not visible or _panel == null or not _panel.visible:
		return
	if not is_following():
		_refresh()
		return
	_played += delta
	var now: Dictionary = PersonJourney.sample(_steps, _played)
	var at: Vector2 = now["at"] as Vector2
	var point: Vector3 = _ground(at)
	_camera.look_at_point(point)
	_marker.position = point + Vector3.UP * _world.terrain.tile_size * 1.4
	_body.text = PersonDay.describe(_day, float(now["hour"]), bool(now["go"]))
	if bool(now["done"]):
		_set_follow(false)


## The world point of a position between tiles.
func _ground(at: Vector2) -> Vector3:
	var a: Vector2i = Vector2i(at.floor())
	var b: Vector2i = Vector2i(at.ceil())
	return _world.terrain.tile_to_world(a.x, a.y).lerp(_world.terrain.tile_to_world(b.x, b.y), maxf(at.x - floorf(at.x), at.y - floorf(at.y)))


func _hour() -> float:
	return _day_night.time_of_day * 24.0 if _day_night != null else 12.0


func _refresh() -> void:
	var h: int = int(_hour() * 4.0) # a quarter hour
	if h == _hour_shown:
		return
	_hour_shown = h
	_body.text = PersonDay.describe(_day, _hour())


func _set_follow(on: bool) -> void:
	following = on and bool(_day.get("ok", false))
	if following:
		_steps = PersonJourney.steps(_day)
		_played = 0.0
		_make_marker()
		var start: Vector2 = PersonJourney.sample(_steps, 0.0)["at"] as Vector2
		_camera.look_at_point(_ground(start), 60.0)
		update_follow()
	else:
		_hour_shown = -1
		if _marker != null:
			_marker.visible = false
	if _follow_btn != null:
		_follow_btn.text = "Stop following" if following else "Follow resident"
		_follow_btn.disabled = not bool(_day.get("ok", false))
		_tracking.text = "Following resident" if following else "Resident"
		_tracking.add_theme_color_override("font_color", UiTheme.GOOD if following else UiTheme.MUTED)


## A pin that points down at the person, seen through buildings.
func _make_marker() -> void:
	if _marker != null:
		return
	var size: float = _world.terrain.tile_size
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = size * 0.35
	cone.bottom_radius = 0.0
	cone.height = size
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = UiTheme.PICKED
	mat.no_depth_test = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA # drawn after everything solid
	cone.material = mat
	_marker = MeshInstance3D.new()
	_marker.mesh = cone
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marker)


func close() -> void:
	_close()


func _close() -> void:
	following = false
	_day = {}
	if _marker != null:
		_marker.visible = false
	if _panel != null:
		_panel.visible = false


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_right = -12.0
	_panel.offset_bottom = -100.0 # above the desk
	_panel.custom_minimum_size = Vector2(320, 0)
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))
	add_child(_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SPACE_6)
	_panel.add_child(box)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", UiTheme.SPACE_8)
	box.add_child(head)
	head.add_child(ToolIcon.create("people", 20.0))
	var title_stack: VBoxContainer = VBoxContainer.new()
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.add_theme_constant_override("separation", UiTheme.SPACE_1)
	head.add_child(title_stack)
	_tracking = UiTheme.label("Resident", UiTheme.FONT_SMALL, UiTheme.MUTED)
	title_stack.add_child(_tracking)
	_title = UiTheme.label("", UiTheme.FONT_HEADING)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_stack.add_child(_title)
	var close_button: Button = UiTheme.close_button(_close)
	UiTheme.enable_keyboard(close_button)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(close_button)
	box.add_child(HSeparator.new())
	_body = UiTheme.label("", UiTheme.FONT_BODY)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(288, 0)
	box.add_child(_body)
	_follow_btn = UiTheme.button("Follow resident", func() -> void: _set_follow(not following), "Watch the resident travel between home, work and shops")
	UiTheme.enable_keyboard(_follow_btn)
	_follow_btn.custom_minimum_size.y = 32.0
	box.add_child(_follow_btn)
