class_name ToolHint
extends CanvasLayer
## The cost of the current tool, or a building card with the cost and site status.

var _controller: ToolController
var _panel: PanelContainer
var _label: Label
var _card: VBoxContainer
var _name: Label
var _cost: Label
var _purpose: Label
var _status: Label
var _descriptions: Dictionary = {}
var _building_id: String = ""
var _has_preview: bool = false


func setup(controller: ToolController) -> void:
	if _panel != null:
		return
	_controller = controller
	for category: Array in BottomToolbar.ITEMS.values():
		for item: Dictionary in category:
			if item.has("service"):
				_descriptions[item["service"]] = item["text"]
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.hide()
	add_child(_panel)
	_label = UiTheme.label("", 14)
	_panel.add_child(_label)
	_card = VBoxContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size.x = 248.0
	_card.add_theme_constant_override("separation", 5)
	_panel.add_child(_card)
	_card.minimum_size_changed.connect(_panel.reset_size, CONNECT_DEFERRED)
	_name = _add_card_label(18)
	_cost = _add_card_label(14)
	_purpose = _add_card_label(14)
	_status = _add_card_label(14)
	controller.preview_changed.connect(_on_preview_changed)


func _add_card_label(font_size: int) -> Label:
	var label: Label = UiTheme.label("", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card.add_child(label)
	return label


func _on_preview_changed(text: String, ok: bool) -> void:
	var building: Dictionary = _controller.preview_building
	var is_building: bool = not building.is_empty()
	_has_preview = is_building or not text.is_empty()
	if not _has_preview:
		_panel.hide()
		return
	_card.visible = is_building
	_label.visible = not is_building
	_label.text = text
	_label.add_theme_color_override("font_color", UiTheme.TEXT if ok else UiTheme.BAD)
	if is_building:
		var id: String = str(building["id"])
		if _building_id != id:
			_building_id = id
			_name.text = str(building["name"])
			_purpose.text = str(_descriptions.get(id, ""))
			if str(building.get("kind", "")) == "power_plant":
				_purpose.text = ("Generates power. " + _purpose.text).strip_edges()
			_purpose.visible = not _purpose.text.is_empty()
		var world: SimWorld = _controller.sim_world
		var price: int = int(building.get("cost", 0)) + world.deposits.materials_bill(world, building)
		_cost.text = "Build %s   ·   Upkeep %s/mo" % [UiTheme.money(price), UiTheme.money(int(building.get("upkeep", 0)))]
		_name.add_theme_color_override("font_color", UiTheme.TEXT)
		_cost.add_theme_color_override("font_color", UiTheme.MUTED)
		_purpose.add_theme_color_override("font_color", UiTheme.TEXT)
		_status.text = text
		_status.visible = not text.is_empty()
		_status.add_theme_color_override("font_color", UiTheme.TEXT if ok else UiTheme.BAD)
	_panel.reset_size()


func _process(_delta: float) -> void:
	if _panel == null:
		return
	var viewport: Viewport = get_viewport()
	_panel.visible = _has_preview and viewport.gui_get_hovered_control() == null
	if not _panel.visible:
		return
	var area: Vector2 = viewport.get_visible_rect().size
	var mouse: Vector2 = viewport.get_mouse_position()
	var pos: Vector2 = mouse + Vector2(20, 18)
	if pos.x + _panel.size.x > area.x - 6.0:
		pos.x = mouse.x - _panel.size.x - 20.0
	if pos.y + _panel.size.y > area.y - 6.0:
		pos.y = mouse.y - _panel.size.y - 18.0
	_panel.position = pos.clamp(Vector2(6, 6), (area - _panel.size - Vector2(6, 6)).max(Vector2(6, 6)))
