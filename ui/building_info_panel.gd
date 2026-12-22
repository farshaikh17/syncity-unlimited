class_name BuildingInfoPanel
extends CanvasLayer
## Details of the building that was clicked: who uses it, how good the place is, what is wrong and what to do about it.

const ADVICE: Dictionary = {
	"Abandoned": "Everyone left. Fix the problem below, or bulldoze it.",
	"No Power": "No power. Build another power plant beside a road that reaches here.",
	"No Water": "No water. Build a water tower or pump beside a road that reaches here.",
	"No Jobs": "People here can't find work. Zone more industry and shops.",
	"Pollution": "The air is dirty. Move industry and coal plants away, or add parks.",
	"Bad Surroundings": "People don't like this area. Add parks and services, and calm the traffic.",
}
const WEALTH: Array[String] = ["", "low", "middle", "high"]
const DENSITY: Array[String] = ["", "Small", "Medium", "Large"]

var _sim_world: SimWorld
var _panel: PanelContainer
var _title_label: Label
var _body_label: Label
var _problem_label: Label
var _selected_tile: Vector2i = Vector2i(-1, -1)


func setup(p_world: SimWorld, p_controller: ToolController) -> void:
	_sim_world = p_world
	_build_ui()
	_hide()
	if not p_controller.tile_clicked.is_connected(inspect_tile):
		p_controller.tile_clicked.connect(inspect_tile)
	_sim_world.month_passed.connect(func(_m: int, _t: int) -> void:
		if _panel.visible and _selected_tile.x >= 0:
			inspect_tile(_selected_tile)
	)


func inspect_tile(tile: Vector2i) -> void:
	if _sim_world == null or _panel == null:
		return
	var info: Dictionary = _sim_world.get_building_inspection(tile.x, tile.y)
	if info.is_empty():
		if not _inspect_public_building(tile):
			_hide()
		return
	_show(tile, str(info["name"]))
	var cat: int = int(info["zone_cat"])
	var lines: PackedStringArray = PackedStringArray()
	lines.append("%s %s, %s wealth" % [DENSITY[clampi(int(info["density"]), 1, 3)], _zone_label(cat), WEALTH[clampi(int(info["tier"]), 1, 3)]])
	if cat == Zones.Category.RESIDENTIAL:
		lines.append("People living here: %d" % int(info["residents"]))
	else:
		lines.append("Jobs: %d" % int(info["jobs"]))
	lines.append("How good this place is: %d" % roundi(float(info["desirability"])))
	_body_label.text = "\n".join(lines)
	var problems: PackedStringArray = PackedStringArray()
	for p: String in (info["problems"] as Array[String]):
		problems.append(str(ADVICE.get(p, p)))
	_problem_label.text = "Everything is fine here." if problems.is_empty() else "\n".join(problems)
	_problem_label.add_theme_color_override("font_color", UiTheme.GOOD if problems.is_empty() else UiTheme.WARN)


## Plants and services have running costs instead of residents.
func _inspect_public_building(tile: Vector2i) -> bool:
	var i: int = tile.y * _sim_world.width + tile.x
	if i < 0 or i >= _sim_world.tile_to_building.size():
		return false
	var uid: int = _sim_world.utilities.tile_to_utility[i]
	var sid: int = _sim_world.services.tile_to_service[i]
	var def: Dictionary = {}
	if uid >= 0:
		def = _sim_world.utilities.get_def(str((_sim_world.utilities.utility_buildings[uid] as Dictionary)["def_id"]))
	elif sid >= 0:
		def = _sim_world.services.get_def(str((_sim_world.services.service_buildings[sid] as Dictionary)["def_id"]))
	else:
		return false
	_show(tile, str(def.get("name", "")))
	_body_label.text = "Costs %s per month" % UiTheme.money(int(def.get("upkeep", 0)))
	_problem_label.text = ""
	var kind: String = str(def.get("kind", ""))
	if kind == "power_plant" or kind == "water_source":
		var all: Dictionary = _sim_world.utilities.get_balance(_sim_world, kind)
		_body_label.text += "\nMakes %d\nWhole city: %d used of %d" % [int(def["capacity"]), int(all["use"]), int(all["supply"])]
	return true


func _show(tile: Vector2i, title: String) -> void:
	_selected_tile = tile
	_panel.visible = true
	_title_label.text = title


func _hide() -> void:
	_panel.visible = false
	_selected_tile = Vector2i(-1, -1)


func _zone_label(cat: int) -> String:
	match cat:
		Zones.Category.RESIDENTIAL:
			return "homes"
		Zones.Category.COMMERCIAL:
			return "shops"
		_:
			return "industry"


func _build_ui() -> void:
	if _panel != null:
		return
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.visible = false
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_right = -10
	_panel.offset_top = 96
	add_child(_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(280, 0)
	_panel.add_child(vbox)
	var header: HBoxContainer = HBoxContainer.new()
	vbox.add_child(header)
	_title_label = UiTheme.label("", 18)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(_title_label)
	header.add_child(UiTheme.button("Close", _hide))
	_body_label = UiTheme.label("", 14)
	vbox.add_child(_body_label)
	_problem_label = UiTheme.label("", 14)
	_problem_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_problem_label)
