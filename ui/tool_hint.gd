class_name ToolHint
extends CanvasLayer
## Price, size or the reason something can't be built, right next to the mouse while a tool is in use.

var _controller: ToolController
var _panel: PanelContainer
var _label: Label


func setup(p_controller: ToolController) -> void:
	_controller = p_controller
	if _panel != null:
		return
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	_label = UiTheme.label("", 14)
	_panel.add_child(_label)
	_controller.preview_changed.connect(_on_preview_changed)


func _on_preview_changed(text: String, ok: bool) -> void:
	_panel.visible = not text.is_empty()
	_label.text = text
	_label.add_theme_color_override("font_color", UiTheme.TEXT if ok else UiTheme.BAD)
	_panel.reset_size()


func _process(_delta: float) -> void:
	if _panel == null or not _panel.visible:
		return
	if get_viewport().gui_get_hovered_control() != null:
		_panel.visible = false
		return
	var area: Vector2 = get_viewport().get_visible_rect().size
	var mouse: Vector2 = get_viewport().get_mouse_position()
	_panel.position = (mouse + Vector2(20, 18)).min(area - _panel.size - Vector2(6, 6))
