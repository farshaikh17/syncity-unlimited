class_name ToolController
extends Node3D
## Projects mouse ray to terrain tiles, renders hover/drag highlight, and dispatches commands.

signal tile_clicked(tile: Vector2i)

var sim_world: SimWorld
var camera_rig: CameraRig
var tool_state: ToolState = ToolState.new()
var _highlight_mm: MultiMeshInstance3D
var _highlight_mat: StandardMaterial3D


func setup(p_world: SimWorld, p_camera_rig: CameraRig) -> void:
	sim_world = p_world
	camera_rig = p_camera_rig
	_ensure_highlight_mesh()


func _ready() -> void:
	_ensure_highlight_mesh()


func _unhandled_input(event: InputEvent) -> void:
	if sim_world == null or camera_rig == null or camera_rig.camera == null:
		return

	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			_handle_shortcut(kev.keycode)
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


func _handle_shortcut(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		if tool_state.is_dragging:
			tool_state.cancel_drag()
		else:
			tool_state.set_mode(ToolState.Mode.NONE)
		_refresh_highlight()
	elif keycode == KEY_1:
		tool_state.set_mode(ToolState.Mode.NONE)
	elif keycode == KEY_2:
		tool_state.set_mode(ToolState.Mode.ROAD)
	elif keycode == KEY_3:
		tool_state.set_mode(ToolState.Mode.ZONE)
	elif keycode == KEY_4:
		tool_state.set_mode(ToolState.Mode.BULLDOZE)


func _update_hover_from_screen(screen_pos: Vector2) -> void:
	var cam: Camera3D = camera_rig.camera
	var origin: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var tile: Vector2i = TilePicking.ray_to_tile(origin, dir, sim_world.terrain)
	if tile != tool_state.hovered_tile:
		tool_state.update_hover(tile)
		_refresh_highlight()


func _commit_drag() -> void:
	var bounds: Rect2i = Rect2i(0, 0, sim_world.width, sim_world.height)
	var start: Vector2i = tool_state.drag_start
	var tiles: Array[Vector2i] = tool_state.end_drag(bounds)
	if tiles.is_empty():
		return
	if tool_state.mode == ToolState.Mode.ZONE:
		var rect: Rect2i = TilePicking.rect_between(tiles[0], tiles[tiles.size() - 1], bounds)
		sim_world.command_bus.zone_area(rect, tool_state.zone_type)
	elif tool_state.mode == ToolState.Mode.BULLDOZE:
		var rect: Rect2i = TilePicking.rect_between(tiles[0], tiles[tiles.size() - 1], bounds)
		sim_world.command_bus.bulldoze(rect)
	elif tool_state.mode == ToolState.Mode.ROAD:
		sim_world.command_bus.place_road(start, tiles[tiles.size() - 1], tool_state.road_type)
	elif tool_state.mode == ToolState.Mode.UTILITY and (tool_state.service_id == "power_line" or tool_state.service_id == "water_pipe"):
		for t: Vector2i in tiles:
			sim_world.command_bus.place_service(t, tool_state.service_id)
	elif tool_state.mode == ToolState.Mode.SERVICE or tool_state.mode == ToolState.Mode.UTILITY:
		sim_world.command_bus.place_service(tiles[0], tool_state.service_id)


func _ensure_highlight_mesh() -> void:
	if _highlight_mm != null:
		return
	_highlight_mat = StandardMaterial3D.new()
	_highlight_mat.albedo_color = Color(0.3, 0.9, 1.0, 0.45)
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
	add_child(_highlight_mm)


func _refresh_highlight() -> void:
	if sim_world == null or _highlight_mm == null:
		return
	var bounds: Rect2i = Rect2i(0, 0, sim_world.width, sim_world.height)
	var tiles: Array[Vector2i] = tool_state.get_preview_tiles(bounds)
	var mm: MultiMesh = _highlight_mm.multimesh
	mm.instance_count = tiles.size()
	_highlight_mat.albedo_color = _mode_color()
	for i: int in range(tiles.size()):
		var t: Vector2i = tiles[i]
		var pos: Vector3 = sim_world.terrain.tile_to_world(t.x, t.y)
		pos.y = maxf(pos.y, sim_world.terrain.sea_level) + 0.15
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))


func _mode_color() -> Color:
	match tool_state.mode:
		ToolState.Mode.ROAD:
			return Color(0.25, 0.85, 0.95, 0.5)
		ToolState.Mode.ZONE:
			return Color(0.3, 0.9, 0.4, 0.5)
		ToolState.Mode.BULLDOZE:
			return Color(0.95, 0.25, 0.25, 0.5)
		_:
			return Color(1.0, 1.0, 1.0, 0.35)
