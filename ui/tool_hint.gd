class_name ToolHint
extends CanvasLayer
## The cost of the current tool, or a building card with the cost and site status.

const TITLE_COLOUR: Color = Color("#FFD083")
const CARD_WIDTH: float = 276.0

var _controller: ToolController
var _toolbar: BottomToolbar
var _panel: PanelContainer
var _label: Label
var _card: VBoxContainer
var _name: Label
var _picture: CardPicture
var _cost: Label
var _purpose: Label
var _coverage: Label
var _status: Label
var _items: Dictionary = {}
var _building_id: String = ""
var _has_preview: bool = false


func setup(controller: ToolController, toolbar: BottomToolbar = null) -> void:
	_toolbar = toolbar
	if _panel != null:
		return
	_controller = controller
	for category: Array in BottomToolbar.ITEMS.values():
		for item: Dictionary in category:
			if item.has("service"):
				_items[item["service"]] = item
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#171B22E0")
	style.border_color = Color("#CF9A5550")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 13.0
	style.content_margin_top = 12.0
	style.content_margin_right = 13.0
	style.content_margin_bottom = 12.0
	_panel.add_theme_stylebox_override("panel", style)
	_panel.hide()
	add_child(_panel)
	_label = UiTheme.label("", UiTheme.FONT_BODY)
	_panel.add_child(_label)
	_card = VBoxContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size.x = CARD_WIDTH
	_card.add_theme_constant_override("separation", UiTheme.SPACE_7)
	_panel.add_child(_card)
	_card.minimum_size_changed.connect(_panel.reset_size, CONNECT_DEFERRED)
	_name = _add_card_label(18)
	_picture = CardPicture.create("")
	_picture.custom_minimum_size.y = 130.0
	_card.add_child(_picture)
	_cost = _add_card_label(14)
	_purpose = _add_card_label(14)
	_coverage = _add_card_label(13)
	_status = _add_card_label(14)
	controller.preview_changed.connect(_on_preview_changed)


func _add_card_label(font_size: int) -> Label:
	var label: Label = UiTheme.label("", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_label.add_theme_color_override("font_color", UiTheme.DARK_INK if ok else UiTheme.DARK_BAD)
	if is_building:
		var id: String = str(building["id"])
		if _building_id != id:
			_building_id = id
			_name.text = str(building["name"])
			var item: Dictionary = _items.get(id, {"service": id}) as Dictionary
			_picture.show_id(CardPicture.id_of(item))
			_picture.visible = _picture.has_picture()
			_purpose.text = str(item.get("text", building.get("description", "")))
			_purpose.visible = not _purpose.text.is_empty()
		var world: SimWorld = _controller.sim_world
		var price: int = int(building.get("cost", 0)) + world.deposits.materials_bill(world, building)
		_cost.text = "Build %s   ·   Monthly %s" % [UiTheme.money(price), UiTheme.money(int(building.get("upkeep", 0)))]
		_name.add_theme_color_override("font_color", TITLE_COLOUR)
		_cost.add_theme_color_override("font_color", UiTheme.DARK_INK)
		_purpose.add_theme_color_override("font_color", UiTheme.DARK_INK)
		var reach: int = _controller.reach_ring.shown_tiles
		var reach_label: String = "Land-value impact" if building.has("bad_bonus") else "Coverage"
		_coverage.text = "%s: %d tiles from the site" % [reach_label, reach]
		_coverage.visible = reach > 0
		_coverage.add_theme_color_override("font_color", UiTheme.DARK_QUIET)
		_status.text = "Click to place" if text.is_empty() and ok else text
		_status.visible = not _status.text.is_empty()
		_status.add_theme_color_override("font_color", TITLE_COLOUR if ok else UiTheme.DARK_BAD)
	_panel.reset_size()


## The drawer already shows the selected tool's cost and purpose. Once it
## folds, the live placement card returns without needing another hover.
func can_show_preview() -> bool:
	return _has_preview and (not is_instance_valid(_toolbar) or not _toolbar.cards_are_open())


func _process(_delta: float) -> void:
	if _panel == null:
		return
	var viewport: Viewport = get_viewport()
	_panel.visible = can_show_preview() and viewport.gui_get_hovered_control() == null
	if not _panel.visible:
		return
	var area: Vector2 = viewport.get_visible_rect().size
	var mouse: Vector2 = viewport.get_mouse_position()
	if _card.visible:
		# Keep the coverage and highlighted site visible while the player moves the cursor.
		var inset: float = UiTheme.SCREEN_EDGE
		var x: float = area.x - _panel.size.x - inset if mouse.x < area.x * 0.58 else inset
		_panel.position = Vector2(maxf(inset, x), maxf(inset, (area.y - _panel.size.y) * 0.5))
		return
	var pos: Vector2 = mouse + Vector2(20, 18)
	if pos.x + _panel.size.x > area.x - 6.0:
		pos.x = mouse.x - _panel.size.x - 20.0
	if pos.y + _panel.size.y > area.y - 6.0:
		pos.y = mouse.y - _panel.size.y - 18.0
	_panel.position = pos.clamp(Vector2(6, 6), (area - _panel.size - Vector2(6, 6)).max(Vector2(6, 6)))
