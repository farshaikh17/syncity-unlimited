class_name ToolController
extends Node3D
## Turns mouse input into city commands: shows what would be built, whether it fits and what it costs, then builds it.

signal tile_clicked(tile: Vector2i)
signal preview_changed(text: String, ok: bool)
signal built(ok: bool)
signal menu_requested()

const CLICK_SLOP_PX: float = 6.0
const BLOCKED_COLOR: Color = Color(1.0, 0.28, 0.22, 0.55)

var sim_world: SimWorld
var camera_rig: CameraRig
var tool_state: ToolState = ToolState.new()
var _highlight_mm: MultiMeshInstance3D
var _highlight_mat: StandardMaterial3D
var _right_press: Vector2 = Vector2.INF
var _preview_ok: bool = true


func setup(p_world: SimWorld, p_camera_rig: CameraRig) -> void:
	sim_world = p_world
	camera_rig = p_camera_rig
	_ensure_highlight_mesh()
	if not tool_state.mode_changed.is_connected(_on_mode_changed):
		tool_state.mode_changed.connect(_on_mode_changed)
	tool_state.hovered_tile = Vector2i(-1, -1)
	_refresh_highlight()


func _ready() -> void:
	_ensure_highlight_mesh()


func _unhandled_input(event: InputEvent) -> void:
	if sim_world == null or camera_rig == null or camera_rig.camera == null:
		return

	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if not put_tool_away():
				menu_requested.emit()
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_update_hover_from_screen(mm.position)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_update_hover_from_screen(mb.position)
			if mb.pressed:
				if tool_state.mode == ToolState.Mode.NONE:
					if tool_state.hovered_tile.x >= 0:
						tile_clicked.emit(tool_state.hovered_tile)
				else:
					tool_state.begin_drag(tool_state.hovered_tile)
			elif tool_state.is_dragging:
				_commit_drag()
			_refresh_highlight()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			# A right drag turns the camera; a right click puts the tool away.
			if mb.pressed:
				_right_press = mb.position
			elif _right_press.distance_to(mb.position) < CLICK_SLOP_PX:
				put_tool_away()


## Cancels the current drag, or the tool itself. Returns false when there was nothing to put away.
func put_tool_away() -> bool:
	if tool_state.is_dragging:
		tool_state.cancel_drag()
	elif tool_state.mode != ToolState.Mode.NONE:
		tool_state.set_mode(ToolState.Mode.NONE)
	else:
		return false
	_refresh_highlight()
	return true


func _on_mode_changed(_mode: ToolState.Mode) -> void:
	_refresh_highlight()


func _update_hover_from_screen(screen_pos: Vector2) -> void:
	var cam: Camera3D = camera_rig.camera
	var origin: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var tile: Vector2i = TilePicking.ray_to_tile(origin, dir, sim_world.terrain)
	if tile != tool_state.hovered_tile:
		tool_state.update_hover(tile)
		_refresh_highlight()


func _is_line_tool() -> bool:
	return tool_state.mode == ToolState.Mode.UTILITY and (tool_state.service_id == "power_line" or tool_state.service_id == "water_pipe")


func _commit_drag() -> void:
	var bounds: Rect2i = Rect2i(0, 0, sim_world.width, sim_world.height)
	var start: Vector2i = tool_state.drag_start
	var tiles: Array[Vector2i] = tool_state.end_drag(bounds)
	if tiles.is_empty():
		return
	var ok: bool = false
	if tool_state.mode == ToolState.Mode.ZONE:
		ok = sim_world.command_bus.zone_area(TilePicking.rect_between(tiles[0], tiles[tiles.size() - 1], bounds), tool_state.zone_type)
	elif tool_state.mode == ToolState.Mode.BULLDOZE:
		ok = sim_world.command_bus.bulldoze(TilePicking.rect_between(tiles[0], tiles[tiles.size() - 1], bounds))
	elif tool_state.mode == ToolState.Mode.ROAD:
		ok = sim_world.command_bus.place_road(start, tiles[tiles.size() - 1], tool_state.road_type)
	elif _is_line_tool():
		for t: Vector2i in tiles:
			ok = sim_world.command_bus.place_service(t, tool_state.service_id) or ok
	elif tool_state.mode == ToolState.Mode.SERVICE or tool_state.mode == ToolState.Mode.UTILITY:
		# Buildings land where the mouse is let go, so a slipped click can be corrected.
		ok = sim_world.command_bus.place_service(tool_state.hovered_tile, tool_state.service_id)
	built.emit(ok)


func _ensure_highlight_mesh() -> void:
	if _highlight_mm != null:
		return
	_highlight_mat = StandardMaterial3D.new()
	_highlight_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(7.6, 7.6)

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = 0

	_highlight_mm = MultiMeshInstance3D.new()
	_highlight_mm.name = "TileHighlight"
	_highlight_mm.multimesh = mm
	_highlight_mm.material_override = _highlight_mat
	_highlight_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_highlight_mm)


func _refresh_highlight() -> void:
	if sim_world == null or _highlight_mm == null:
		return
	var bounds: Rect2i = Rect2i(0, 0, sim_world.width, sim_world.height)
	var tiles: Array[Vector2i] = _preview_tiles(bounds)
	var text: String = _describe_preview(tiles)
	var mm: MultiMesh = _highlight_mm.multimesh
	mm.instance_count = tiles.size()
	_highlight_mat.albedo_color = _mode_color() if _preview_ok else BLOCKED_COLOR
	for i: int in range(tiles.size()):
		var t: Vector2i = tiles[i]
		var pos: Vector3 = sim_world.terrain.tile_to_world(t.x, t.y)
		pos.y = maxf(pos.y, sim_world.terrain.sea_level) + 0.35
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
	preview_changed.emit(text, _preview_ok)


func _preview_tiles(bounds: Rect2i) -> Array[Vector2i]:
	var is_building: bool = (tool_state.mode == ToolState.Mode.SERVICE or tool_state.mode == ToolState.Mode.UTILITY) and not _is_line_tool()
	if not is_building or not bounds.has_point(tool_state.hovered_tile):
		return tool_state.get_preview_tiles(bounds)
	var sz: Array = _building_def().get("size", [1, 1]) as Array
	var end: Vector2i = tool_state.hovered_tile + Vector2i(int(sz[0]) - 1, int(sz[1]) - 1)
	return TilePicking.rect_to_tiles(tool_state.hovered_tile, end, bounds)


func _building_def() -> Dictionary:
	var id: String = tool_state.service_id
	return sim_world.utilities.get_def(id) if sim_world.utilities.has_def(id) else sim_world.services.get_def(id)


## Text for the hint beside the mouse. Also sets _preview_ok.
func _describe_preview(tiles: Array[Vector2i]) -> String:
	_preview_ok = true
	if tiles.is_empty() or tool_state.mode == ToolState.Mode.NONE:
		return ""
	match tool_state.mode:
		ToolState.Mode.ROAD:
			return _describe_road(tiles)
		ToolState.Mode.ZONE:
			return _describe_zone(tiles)
		ToolState.Mode.BULLDOZE:
			return "Drag over what you want to remove" if not tool_state.is_dragging else "Remove everything here"
	if _is_line_tool():
		return UiTheme.money(int(_building_def().get("cost", 0)) * tiles.size())
	var problem: String = sim_world.get_placement_problem(tool_state.service_id, tool_state.hovered_tile)
	if not problem.is_empty():
		_preview_ok = false
		return problem
	var text: String = UiTheme.money(int(_building_def().get("cost", 0)))
	if not _touches_network(tiles):
		text += "\nNot beside a road yet, so it won't reach anyone"
	return text


func _describe_road(tiles: Array[Vector2i]) -> String:
	match sim_world.road_graph.validate_road_line(tiles, tool_state.road_type, sim_world.terrain):
		"":
			pass
		"water":
			_preview_ok = false
			return "Can't build this road on water"
		"slope":
			_preview_ok = false
			return "Too steep for a road"
		_:
			_preview_ok = false
			return "Can't build a road here"
	var cost: int = sim_world.road_graph.estimate_cost(tiles, tool_state.road_type, sim_world.terrain)
	_preview_ok = cost <= sim_world.funds
	if not tool_state.is_dragging:
		return "Hold the left button and drag to draw a road"
	return "%s  ·  %d tiles%s" % [UiTheme.money(cost), tiles.size(), "" if _preview_ok else "\nNot enough money"]


## Only land within a lot's depth of a road can be built on, so the hint says how much of the area that is.
func _describe_zone(tiles: Array[Vector2i]) -> String:
	if not tool_state.is_dragging:
		return "Drag over land beside a road"
	if tiles.size() > 4000:
		return "%d tiles" % tiles.size()
	var depth: int = maxi(2, int(Zones.density_of(tool_state.zone_type)) + 1)
	var near: int = 0
	for t: Vector2i in tiles:
		if not sim_world.road_graph.has_road(t) and not sim_world.terrain.is_water_tile(t.x, t.y) and _road_within(t, depth):
			near += 1
	if near == 0:
		_preview_ok = false
		return "No road beside this land. Build a road first"
	return "%d of %d tiles can be built on%s" % [near, tiles.size(), "\nAdd roads through the middle to use the rest" if near * 3 < tiles.size() * 2 else ""]


func _road_within(t: Vector2i, depth: int) -> bool:
	for d: Vector2i in RoadGraph.DIRS:
		for step: int in range(1, depth + 1):
			if sim_world.road_graph.has_road(t + d * step):
				return true
	return false


func _touches_network(tiles: Array[Vector2i]) -> bool:
	for t: Vector2i in tiles:
		for d: Vector2i in RoadGraph.DIRS:
			var n: Vector2i = t + d
			if sim_world.road_graph.has_road(n):
				return true
			if n.x >= 0 and n.y >= 0 and n.x < sim_world.width and n.y < sim_world.height:
				if int(sim_world.utilities.power_lines.get_value(n.x, n.y)) == 1 or int(sim_world.utilities.water_pipes.get_value(n.x, n.y)) == 1:
					return true
	return false


func _mode_color() -> Color:
	match tool_state.mode:
		ToolState.Mode.ROAD:
			return Color(0.25, 0.85, 0.95, 0.5)
		ToolState.Mode.ZONE:
			match Zones.category_of(tool_state.zone_type):
				Zones.Category.COMMERCIAL:
					return Color(UiTheme.COMMERCIAL, 0.5)
				Zones.Category.INDUSTRIAL:
					return Color(UiTheme.INDUSTRIAL, 0.5)
			return Color(UiTheme.RESIDENTIAL, 0.5)
		ToolState.Mode.BULLDOZE:
			return Color(0.95, 0.35, 0.20, 0.5)
		ToolState.Mode.NONE:
			return Color(1.0, 1.0, 1.0, 0.22)
		_:
			return Color(0.45, 0.95, 0.55, 0.5)
