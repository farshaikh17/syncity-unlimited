class_name WorldTools
extends Node3D
## Mouse tools of the World panel: terrain brushes (P5-5) and district painting (P5-3). Works beside the normal ToolController:
## while one of these is active the normal tool is put away and takes no clicks.

signal hint_changed(text: String, ok: bool)
signal tool_changed(active: bool)
signal acted()

enum Kind { NONE, TERRAIN, DISTRICT, SANCTUARY, DISASTER }

const REPEAT_SECONDS: float = 0.14

var kind: int = Kind.NONE
var terrain_tool: int = TerrainTools.Tool.RAISE
var radius: int = 3
var district_id: int = 0 # 0 erases
var protect_sanctuary: bool = true
var disaster_kind: String = "meteor"
var disaster_radius: int = 5
var disaster_magnitude: float = 6.0

var _world: SimWorld
var _camera_rig: CameraRig
var _hover: Vector2i = Vector2i(-1, -1)
var _drag_start: Vector2i = Vector2i(-1, -1)
var _pressing: bool = false
var _repeat: float = 0.0
var _mm: MultiMeshInstance3D
var _mat: StandardMaterial3D
var _right_press: Vector2 = Vector2.INF


func setup(p_world: SimWorld, p_camera_rig: CameraRig) -> void:
	_world = p_world
	_camera_rig = p_camera_rig
	_ensure_mesh()
	set_none()


func is_active() -> bool:
	return kind != Kind.NONE


func set_none() -> void:
	var was: bool = kind != Kind.NONE
	kind = Kind.NONE
	_pressing = false
	_drag_start = Vector2i(-1, -1)
	_refresh()
	if was:
		tool_changed.emit(false)
	set_process_unhandled_input(false)


func use_terrain(tool_id: int, p_radius: int) -> void:
	kind = Kind.TERRAIN
	terrain_tool = tool_id
	radius = p_radius
	_activate()


func use_district(id: int) -> void:
	kind = Kind.DISTRICT
	district_id = id
	_activate()


func use_sanctuary(protect: bool) -> void:
	kind = Kind.SANCTUARY
	protect_sanctuary = protect
	_activate()


func use_disaster(p_kind: String, p_radius: int, p_magnitude: float) -> void:
	if not DisasterSystem.KINDS.has(p_kind):
		return
	kind = Kind.DISASTER
	disaster_kind = p_kind
	disaster_radius = clampi(p_radius, 1, DisasterSystem.MAX_RADIUS)
	disaster_magnitude = p_magnitude
	_activate()


func _activate() -> void:
	_pressing = false
	_drag_start = Vector2i(-1, -1)
	set_process_unhandled_input(true)
	tool_changed.emit(true)
	_refresh()


func _ensure_mesh() -> void:
	if _mm != null:
		return
	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(7.6, 7.6)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = 0
	_mm = MultiMeshInstance3D.new()
	_mm.multimesh = mm
	_mm.material_override = _mat
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mm)


func _unhandled_input(event: InputEvent) -> void:
	if _world == null or _camera_rig == null or _camera_rig.camera == null or kind == Kind.NONE:
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			set_none()
	elif event is InputEventMouseMotion:
		_update_hover((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_update_hover(mb.position)
			get_viewport().set_input_as_handled()
			if mb.pressed:
				_pressing = true
				_drag_start = _hover
				_repeat = 0.0
				if _is_brush():
					_stroke(_hover)
			else:
				if _pressing and not _is_brush():
					_finish_drag()
				_pressing = false
				_drag_start = Vector2i(-1, -1)
				_refresh()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_right_press = mb.position
			elif _right_press.distance_to(mb.position) < 6.0:
				set_none()


func _is_brush() -> bool:
	return kind == Kind.TERRAIN and terrain_tool != TerrainTools.Tool.RIVER and terrain_tool != TerrainTools.Tool.SLOPE


func _process(delta: float) -> void:
	if _pressing and kind == Kind.TERRAIN and _is_brush():
		_repeat -= delta
		if _repeat <= 0.0:
			_repeat = REPEAT_SECONDS
			_stroke(_hover)


func _update_hover(screen_pos: Vector2) -> void:
	var cam: Camera3D = _camera_rig.camera
	var t: Vector2i = TilePicking.ray_to_tile(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos), _world.terrain)
	if t != _hover:
		_hover = t
		_refresh()


func _stroke(tile: Vector2i) -> void:
	if tile.x < 0:
		return
	var res: Dictionary = TerrainTools.apply(_world, terrain_tool, tile, radius)
	_after_apply(res)


func _finish_drag() -> void:
	if _drag_start.x < 0 or _hover.x < 0:
		return
	if kind == Kind.TERRAIN:
		_after_apply(TerrainTools.apply(_world, terrain_tool, _hover, radius, _drag_start))
	elif kind == Kind.DISTRICT:
		var rect: Rect2i = TilePicking.rect_between(_drag_start, _hover, Rect2i(0, 0, _world.width, _world.height))
		_world.finish_day()
		_world.wide.districts.paint(rect, district_id)
		acted.emit()
	elif kind == Kind.DISASTER:
		if _world.command_bus.schedule_disaster(disaster_kind, _hover, disaster_radius, disaster_magnitude):
			set_none()
			acted.emit()
		else:
			hint_changed.emit(_world.last_action_error, false)
	elif kind == Kind.SANCTUARY:
		var rect: Rect2i = TilePicking.rect_between(_drag_start, _hover, Rect2i(0, 0, _world.width, _world.height))
		if _world.command_bus.paint_sanctuary(rect, protect_sanctuary):
			acted.emit()
		else:
			hint_changed.emit(_world.last_action_error, false)


func _after_apply(res: Dictionary) -> void:
	if bool(res["ok"]):
		_world.wide.terrain_edits += 1
		acted.emit()
		_refresh()
	elif not str(res["reason"]).is_empty():
		hint_changed.emit(str(res["reason"]), false)


func _preview_tiles() -> Array[Vector2i]:
	var bounds: Rect2i = Rect2i(0, 0, _world.width, _world.height)
	if not bounds.has_point(_hover):
		return []
	if kind == Kind.TERRAIN:
		if _pressing and _drag_start.x >= 0 and (terrain_tool == TerrainTools.Tool.RIVER or terrain_tool == TerrainTools.Tool.SLOPE):
			return TerrainTools._line_tiles(_world, _drag_start, _hover, 1 if terrain_tool == TerrainTools.Tool.RIVER else 2)
		return TerrainTools.brush_tiles(_world, _hover, radius)
	if kind == Kind.DISASTER:
		var tiles: Array[Vector2i] = []
		var r: int = disaster_radius if disaster_kind in ["meteor", "earthquake", "fire"] else 0
		for y: int in range(maxi(0, _hover.y - r), mini(_world.height, _hover.y + r + 1)):
			for x: int in range(maxi(0, _hover.x - r), mini(_world.width, _hover.x + r + 1)):
				if Vector2i(x, y).distance_squared_to(_hover) <= r * r:
					tiles.append(Vector2i(x, y))
		return tiles
	if kind in [Kind.DISTRICT, Kind.SANCTUARY]:
		if _pressing and bounds.has_point(_drag_start):
			return TilePicking.rect_to_tiles(_drag_start, _hover, bounds)
		return [_hover]
	return []


func _refresh() -> void:
	if _mm == null:
		return
	var mm: MultiMesh = _mm.multimesh
	if kind == Kind.NONE or _world == null:
		mm.instance_count = 0
		return
	var tiles: Array[Vector2i] = _preview_tiles()
	mm.instance_count = tiles.size()
	var col: Color = Color(0.95, 0.85, 0.35, 0.5)
	var text: String = ""
	var ok: bool = true
	if kind == Kind.TERRAIN:
		col = Color(0.55, 0.85, 0.95, 0.5) if terrain_tool != TerrainTools.Tool.FOREST else Color(0.35, 0.85, 0.4, 0.5)
		var cost: int = TerrainTools.estimate_cost(_world, terrain_tool, tiles)
		text = TerrainTools.TOOL_NAMES[terrain_tool] + ("  ·  free until you found the city" if cost == 0 and not TerrainTools.is_founded(_world) else "  ·  " + UiTheme.money(cost))
		if terrain_tool == TerrainTools.Tool.RIVER or terrain_tool == TerrainTools.Tool.SLOPE:
			text += "\nDrag from one point to another"
		ok = cost <= _world.funds
	elif kind == Kind.DISTRICT:
		var d: Dictionary = _world.wide.districts.districts.get(district_id, {}) as Dictionary
		col = Color.from_string(str(d.get("color", "#ffffff")), Color.WHITE) if district_id != 0 else Color(0.9, 0.3, 0.3)
		col.a = 0.5
		text = ("Paint " + str(d.get("name", "district"))) if district_id != 0 else "Remove district paint"
		text += "\nDrag over an area"
	elif kind == Kind.SANCTUARY:
		col = Color(0.35, 0.75, 0.40, 0.5) if protect_sanctuary else Color(0.9, 0.4, 0.25, 0.5)
		var count: int = 0
		for tile: Vector2i in tiles:
			if (_world.sanctuary_layer.get_value(tile.x, tile.y) != 0.0) != protect_sanctuary:
				count += 1
		var fee: int = count * _world.sanctuary.cost_per_tile
		text = "%s  ·  %s" % ["Protect sanctuary" if protect_sanctuary else "Remove sanctuary protection", UiTheme.money(fee)]
		ok = fee <= _world.funds
	elif kind == Kind.DISASTER:
		col = Color(1.0, 0.58, 0.20, 0.48)
		text = "Click to start %s here · Esc or right-click cancels" % str(DisasterSystem.KIND_NAMES[disaster_kind])
		ok = _world.wide.disasters.events.is_empty()
	_mat.albedo_color = col if ok else Color(1.0, 0.28, 0.22, 0.55)
	for i: int in range(tiles.size()):
		var t: Vector2i = tiles[i]
		var pos: Vector3 = _world.terrain.tile_to_world(t.x, t.y)
		pos.y = maxf(pos.y, _world.terrain.sea_level) + 0.4
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
	hint_changed.emit(text, ok)
