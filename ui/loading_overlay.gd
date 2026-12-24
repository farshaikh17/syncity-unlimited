class_name LoadingOverlay
extends CanvasLayer
## Covers the city and consumes input while a new world is prepared or opened.

const FADE_SECONDS: float = 0.20

var _cover: ColorRect
var _heading: Label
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
	var content: VBoxContainer = VBoxContainer.new()
	content.custom_minimum_size.x = 360.0
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 14)
	center.add_child(content)
	var mark: ToolIcon = ToolIcon.create("hall", 34.0)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(mark)
	_heading = UiTheme.label("", 22)
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_heading)
	var tip: Label = UiTheme.label("You can plan and build while the city is paused.", 14, UiTheme.MUTED)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(tip)


func begin(message: String) -> void:
	if _transition != null:
		_transition.kill()
	_heading.text = message
	_cover.modulate.a = 1.0
	_cover.show()
	set_process_input(true)


func finish() -> void:
	if _transition != null:
		_transition.kill()
	_transition = create_tween()
	_transition.tween_property(_cover, "modulate:a", 0.0, FADE_SECONDS)
	_transition.tween_callback(_cover.hide)
	_transition.tween_callback(set_process_input.bind(false))


func _input(_event: InputEvent) -> void:
	if _cover != null and _cover.visible:
		get_viewport().set_input_as_handled()
