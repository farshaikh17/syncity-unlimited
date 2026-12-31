class_name LoadingOverlay
extends CanvasLayer
## Covers the city and consumes input while a new world is prepared or opened.

const FADE_SECONDS: float = 0.20
const CITY_STEPS: int = 14

var _cover: ColorRect
var _card: PanelContainer
var _heading: Label
var _progress: ProgressBar
var _phase: Label
var _active: bool = false
var _mark: ToolIcon
var _transition: Tween


func _ready() -> void:
	layer = 30
	_cover = ColorRect.new()
	_cover.color = Color(UiTheme.PANEL, 0.98)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.hide()
	add_child(_cover)
	var center: CenterContainer = CenterContainer.new()
	center.theme = UiTheme.get_theme()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.add_child(center)
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_card)
	var content: VBoxContainer = VBoxContainer.new()
	content.custom_minimum_size.x = 360.0
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", UiTheme.SPACE_14)
	_card.add_child(content)
	_mark = ToolIcon.create("hall", 34.0)
	_mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(_mark)
	_heading = UiTheme.label("", UiTheme.FONT_TITLE)
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_heading)
	_progress = ProgressBar.new()
	_progress.indeterminate = false
	_progress.show_percentage = false
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_progress)
	_phase = UiTheme.label("", UiTheme.FONT_SMALL, UiTheme.MUTED)
	_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_phase)
	set_process_input(false)


func begin(message: String, total_steps: int = CITY_STEPS) -> void:
	if _transition != null:
		_transition.kill()
	_cover.color = Color(UiTheme.PANEL, 0.98)
	_card.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_20))
	_mark.set_tint(UiTheme.TEXT)
	_heading.add_theme_color_override("font_color", UiTheme.TEXT)
	_active = true
	_progress.max_value = maxi(1, total_steps)
	_progress.value = 0
	_progress.visible = true
	step(0, message)
	_cover.modulate.a = 1.0
	_cover.show()
	set_process_input(true)


## Counts actually finished stages, not elapsed time or a guessed percentage.
func step(completed: int, message: String) -> void:
	if not _active:
		return
	_progress.value = maxi(int(_progress.value), clampi(completed, 0, int(_progress.max_value)))
	_heading.text = message
	_phase.text = "%d of %d steps complete" % [int(_progress.value), int(_progress.max_value)]


func is_loading() -> bool:
	return _active


func finish(success: bool = true) -> void:
	if not _active:
		return
	if success:
		step(int(_progress.max_value), "Ready")
	_active = false
	if _transition != null:
		_transition.kill()
	if UiTheme.reduce_motion or not success:
		_cover.hide()
		set_process_input(false)
		return
	_transition = create_tween()
	_transition.tween_property(_cover, "modulate:a", 0.0, FADE_SECONDS)
	_transition.tween_callback(_cover.hide)
	_transition.tween_callback(set_process_input.bind(false))


func _input(_event: InputEvent) -> void:
	if _cover != null and _cover.visible:
		get_viewport().set_input_as_handled()
