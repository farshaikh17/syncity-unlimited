class_name PersonPanel
extends CanvasLayer
## A clicked person on foot: their day (home, work or school, shops, home) and where they are now.
## Follow takes the camera to the place they are at for the hour on the clock, so it moves on through the day. The text is worked out when clicked and when the hour changes; nothing is stored.

var _world: SimWorld
var _camera: CameraRig
var _day_night: DayNightController
var _panel: PanelContainer
var _title: Label
var _body: Label
var _follow_btn: Button
var _day: Dictionary = {}
var _hour_shown: int = -1
var _stop_shown: int = -1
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
	_stop_shown = -1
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


## Called every frame: refreshes the text when the hour changes and, while following, moves the camera when the person moves on.
func update_follow() -> void:
	if _panel == null or not _panel.visible:
		return
	_refresh()
	if is_following():
		var stop: int = PersonDay.stop_at(_day, _hour())
		if stop != _stop_shown:
			_stop_shown = stop
			_look_at_stop(stop)


func _hour() -> float:
	return _day_night.time_of_day * 24.0 if _day_night != null else 12.0


func _refresh() -> void:
	var h: int = int(_hour() * 4.0) # a quarter hour
	if h == _hour_shown:
		return
	_hour_shown = h
	_body.text = PersonDay.describe(_day, _hour())


func _look_at_stop(stop: int) -> void:
	var s: Dictionary = (_day["stops"] as Array)[stop] as Dictionary
	var t: Vector2i = s["tile"] as Vector2i
	_camera.look_at_point(_world.terrain.tile_to_world(t.x, t.y), 60.0)


func _set_follow(on: bool) -> void:
	following = on and bool(_day.get("ok", false))
	_stop_shown = -1
	if following:
		update_follow()
	if _follow_btn != null:
		_follow_btn.text = "Stop following" if following else "Follow through the day"


func close() -> void:
	_close()


func _close() -> void:
	following = false
	_day = {}
	if _panel != null:
		_panel.visible = false


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_right = -12.0
	_panel.offset_bottom = -100.0 # above Undo and Redo
	_panel.custom_minimum_size = Vector2(300, 0)
	add_child(_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)
	_title = UiTheme.label("", 17)
	box.add_child(_title)
	_body = UiTheme.label("", 13, UiTheme.MUTED)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(280, 0)
	box.add_child(_body)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	_follow_btn = UiTheme.button("Follow through the day", func() -> void: _set_follow(not following), "The camera goes to where this person is for the hour on the clock")
	row.add_child(_follow_btn)
	row.add_child(UiTheme.button("Close", _close))
