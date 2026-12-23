class_name BuildingInfoPanel
extends CanvasLayer
## Details of the building that was clicked: who uses it, how good the place is, what is wrong and what to do about it.

signal route_changed(tiles: Array)

var _sim_world: SimWorld
var _panel: PanelContainer
var _title_label: Label
var _body_label: Label
var _picture: BuildingPicture
var _rows: GridContainer
var _likes_box: VBoxContainer
var _dislikes_box: VBoxContainer
var _problem_label: Label
var _extensions: ExtensionList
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
	if _inspect_public_building(tile):
		return
	var q: Dictionary = Query.at(_sim_world, tile)
	if int(q["kind"]) == Query.Kind.NONE:
		_hide()
		return
	_show(tile, str(q["title"]))
	_picture.visible = int(q["kind"]) == Query.Kind.BUILDING
	if _picture.visible:
		_picture.category = int(q["category"])
		_picture.density = int(q["density"])
		_picture.tier = int(q["tier"])
		_picture.abandoned = bool(q["abandoned"])
		_picture.queue_redraw()
	_fill_rows(q["rows"] as Array)
	_fill_factors(_likes_box, "What people like here", q["likes"] as Array, UiTheme.GOOD)
	_fill_factors(_dislikes_box, "What people dislike here", q["dislikes"] as Array, UiTheme.BAD)
	_problem_label.text = str(q["verdict"])
	_problem_label.add_theme_color_override("font_color", UiTheme.GOOD if bool(q["verdict_ok"]) else UiTheme.WARN)
	route_changed.emit(q["route"] as Array)


func _fill_rows(rows: Array) -> void:
	for c: Node in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for r_v: Variant in rows:
		var r: Dictionary = r_v as Dictionary
		_rows.add_child(UiTheme.label(str(r["label"]), 13, UiTheme.MUTED))
		var v: Label = UiTheme.label(str(r["value"]), 13, r["color"] as Color)
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.custom_minimum_size = Vector2(130, 0)
		_rows.add_child(v)


func _fill_factors(box: VBoxContainer, heading: String, factors: Array, color: Color) -> void:
	for c: Node in box.get_children():
		box.remove_child(c)
		c.queue_free()
	box.visible = not factors.is_empty()
	if factors.is_empty():
		return
	box.add_child(UiTheme.label(heading, 13, color))
	for f_v: Variant in factors:
		var f: Dictionary = f_v as Dictionary
		var l: Label = UiTheme.label("%s %s  %s" % ["+" if float(f["points"]) > 0.0 else "-", str(f["text"]), "%+d" % roundi(float(f["points"]))], 13)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(264, 0)
		box.add_child(l)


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
	_body_label.visible = true
	_picture.visible = false
	_fill_rows([])
	_fill_factors(_likes_box, "", [], UiTheme.GOOD)
	_fill_factors(_dislikes_box, "", [], UiTheme.BAD)
	route_changed.emit([])
	var building: Dictionary = Extensions.building_at(_sim_world, tile)
	_body_label.text = _public_text(def, building)
	_problem_label.text = "Damaged by a disaster. A crew is repairing it." if building.has("broken") else ""
	_extensions.show_for(_sim_world, tile)
	return true


## Running cost and what the building offers, with its extensions counted in.
func _public_text(def: Dictionary, building: Dictionary) -> String:
	var lines: PackedStringArray = ["Costs %s per month" % UiTheme.money(int(building.get("upkeep", def.get("upkeep", 0))))]
	var kind: String = str(def.get("kind", ""))
	if kind == "power_plant" or kind == "water_source":
		var all: Dictionary = _sim_world.utilities.get_balance(_sim_world, kind)
		lines.append("Makes %d" % int(building.get("capacity", def["capacity"])))
		if def.has("weather") and building.has("capacity"):
			lines.append("In this weather: %d" % _sim_world.utilities.plant_output(building, _sim_world))
		lines.append("Whole city: %d used of %d" % [int(all["use"]), int(all["supply"])])
		return "\n".join(lines)
	if kind == "extractor":
		var what: String = str(def["resource"])
		lines.append("Up to %d %s a month" % [int(building.get("capacity", def["capacity"])), String(ResourceSystem.PRODUCT[what])])
		var under: int = _sim_world.deposits.catchment_total(what, building["origin"] as Vector2i, building["size"] as Vector2i, roundi(Extensions.extra(building, "reach")))
		lines.append("%s left within reach" % UiTheme.number(under) if ResourceSystem.runs_out(_sim_world, what) else "The ground here never runs out")
		return "\n".join(lines)
	if kind == "processor":
		lines.append("Up to %d batches a month" % int(building.get("capacity", def["capacity"])))
		return "\n".join(lines)
	if int(building.get("capacity", 0)) > 0:
		lines.append("Can look after %s people" % UiTheme.number(int(building["capacity"])))
	if int(building.get("radius_tiles", 0)) > 0:
		lines.append("Reaches %d tiles along the roads" % int(building["radius_tiles"]))
	return "\n".join(lines)


func _show(tile: Vector2i, title: String) -> void:
	_selected_tile = tile
	_panel.visible = true
	_shrink_later()
	_body_label.visible = false
	_extensions.visible = false
	_title_label.text = title


## Old rows leave at the end of the frame, so the panel can only shrink to its new contents after that.
func _shrink_later() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	_panel.size = Vector2.ZERO


func _hide() -> void:
	_panel.visible = false
	route_changed.emit([])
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
	_panel.offset_top = UiTheme.WINDOW_TOP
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
	_picture = BuildingPicture.new()
	_picture.custom_minimum_size = Vector2(0, 74)
	vbox.add_child(_picture)
	_body_label = UiTheme.label("", 14)
	vbox.add_child(_body_label)
	_rows = GridContainer.new()
	_rows.columns = 2
	_rows.add_theme_constant_override("h_separation", 12)
	_rows.add_theme_constant_override("v_separation", 2)
	vbox.add_child(_rows)
	_likes_box = VBoxContainer.new()
	vbox.add_child(_likes_box)
	_dislikes_box = VBoxContainer.new()
	vbox.add_child(_dislikes_box)
	_problem_label = UiTheme.label("", 14)
	_problem_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_problem_label)
	_extensions = ExtensionList.new()
	_extensions.visible = false
	_extensions.added.connect(inspect_tile)
	vbox.add_child(_extensions)

## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel


func close() -> void:
	if _panel != null:
		_hide()


## A small picture of the building: its size, colour and state, so a click shows what it is at a glance.
class BuildingPicture extends Control:
	var category: int = 1
	var density: int = 1
	var tier: int = 1
	var abandoned: bool = false

	func _draw() -> void:
		var base: Color = [Color.WHITE, UiTheme.RESIDENTIAL, UiTheme.COMMERCIAL, UiTheme.INDUSTRIAL][clampi(category, 0, 3)]
		if abandoned:
			base = Color(0.45, 0.45, 0.47)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.11, 0.9))
		draw_rect(Rect2(0, size.y - 12, size.x, 12), Color(0.18, 0.30, 0.20) if not abandoned else Color(0.25, 0.25, 0.22))
		var cx: float = size.x * 0.5
		var floors: float = [0.0, 1.0, 3.0, 6.0][clampi(density, 1, 3)] if category != Zones.Category.INDUSTRIAL else 2.0
		var w: float = [0.0, 44.0, 56.0, 64.0][clampi(density, 1, 3)]
		var h: float = minf(52.0, 14.0 + floors * 8.0)
		var top: float = size.y - 12.0 - h
		var body: Rect2 = Rect2(cx - w * 0.5, top, w, h)
		draw_rect(body, base.darkened(0.15))
		if category == Zones.Category.RESIDENTIAL and density == 1:
			draw_colored_polygon(PackedVector2Array([Vector2(body.position.x - 4, top), Vector2(cx, top - 14), Vector2(body.end.x + 4, top)]), base.darkened(0.45))
		elif category == Zones.Category.INDUSTRIAL:
			draw_rect(Rect2(body.end.x - 14, top - 18, 8, 18), Color(0.35, 0.33, 0.32))
			if not abandoned:
				draw_circle(Vector2(body.end.x - 10, top - 22), 5.0, Color(0.7, 0.7, 0.72, 0.5))
		var win: Color = Color(0.95, 0.88, 0.55) if not abandoned else Color(0.12, 0.12, 0.14)
		var cols: int = maxi(2, int(w / 14.0))
		var rws: int = maxi(1, int(h / 14.0))
		for ry: int in range(rws):
			for cx_i: int in range(cols):
				draw_rect(Rect2(body.position.x + 5.0 + float(cx_i) * (w - 10.0) / float(cols), body.position.y + 5.0 + float(ry) * 13.0, 6.0, 7.0), win)
		for i: int in range(tier):
			draw_circle(Vector2(8.0 + float(i) * 11.0, 10.0), 4.0, Color(1.0, 0.85, 0.3) if not abandoned else Color(0.4, 0.4, 0.4))
		if abandoned:
			draw_line(body.position, body.end, Color(0.8, 0.3, 0.25), 3.0)
			draw_line(Vector2(body.end.x, body.position.y), Vector2(body.position.x, body.end.y), Color(0.8, 0.3, 0.25), 3.0)
