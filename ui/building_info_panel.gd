class_name BuildingInfoPanel
extends CanvasLayer
## Side popup showing selected building details, desirability, wealth tier, and problems.

var _sim_world: SimWorld
var _panel: PanelContainer
var _title_label: Label
var _body_label: Label
var _selected_tile: Vector2i = Vector2i(-1, -1)


func setup(p_world: SimWorld, p_controller: ToolController) -> void:
	_sim_world = p_world
	_build_ui()
	if not p_controller.tile_clicked.is_connected(inspect_tile):
		p_controller.tile_clicked.connect(inspect_tile)
	_sim_world.month_passed.connect(func(_m: int, _t: int) -> void:
		if _panel != null and _panel.visible and _selected_tile.x >= 0:
			inspect_tile(_selected_tile)
	)


func inspect_tile(tile: Vector2i) -> void:
	if _sim_world == null or _panel == null:
		return
	var info: Dictionary = _sim_world.get_building_inspection(tile.x, tile.y)
	if info.is_empty():
		_panel.visible = false
		_selected_tile = Vector2i(-1, -1)
		return
	_selected_tile = tile
	_panel.visible = true
	_title_label.text = str(info["name"])
	var zone_name: String = _zone_label(int(info["zone_cat"]))
	var occ: String = "Residents: %d" % int(info["residents"]) if int(info["zone_cat"]) == Zones.Category.RESIDENTIAL else "Jobs: %d" % int(info["jobs"])
	var probs: Array[String] = info["problems"] as Array[String]
	var prob_str: String = "Healthy" if probs.is_empty() else ", ".join(probs)
	_body_label.text = "Zone: %s (Density %d, Wealth T%d)\n%s\nDesirability: %.0f\nStatus: %s" % [
		zone_name, int(info["density"]), int(info["tier"]), occ, float(info["desirability"]), prob_str
	]


func _zone_label(cat: int) -> String:
	match cat:
		Zones.Category.RESIDENTIAL:
			return "Residential"
		Zones.Category.COMMERCIAL:
			return "Commercial"
		Zones.Category.INDUSTRIAL:
			return "Industrial"
		_:
			return "Unknown"


func _build_ui() -> void:
	if _panel != null:
		return
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.offset_left = -280
	_panel.offset_right = -10
	_panel.offset_top = 60
	_panel.offset_bottom = 220
	add_child(_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	_panel.add_child(vbox)
	var header: HBoxContainer = HBoxContainer.new()
	vbox.add_child(header)
	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_label)
	var close_btn: Button = Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(func() -> void: _panel.visible = false)
	header.add_child(close_btn)

	_body_label = Label.new()
	vbox.add_child(_body_label)
