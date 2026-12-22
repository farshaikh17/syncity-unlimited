class_name FpsLabel
extends CanvasLayer
## F3 toggles a small frame-rate and draw-call readout, for checking speed on real hardware.

var _label: Label


func _ready() -> void:
	layer = 50
	visible = false
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_label.offset_top = 60.0
	_label.offset_right = -12.0
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	add_child(_label)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F3:
		visible = not visible


func _process(_delta: float) -> void:
	if visible:
		_label.text = "%d FPS   %d draws   %d%% scale   %s" % [
			Engine.get_frames_per_second(),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			roundi(get_viewport().scaling_3d_scale * 100.0),
			RenderingServer.get_video_adapter_name(),
		]
