class_name ToolController
extends Node3D
## Turns mouse input into city commands: shows what would be built, whether it fits and what it costs, then builds it.

signal tile_clicked(tile: Vector2i)
signal junction_clicked(tile: Vector2i)
signal vehicle_clicked(index: int)
signal person_clicked(info: Dictionary)
var car_sampler: CarSampler
var pedestrian_view: PedestrianView
signal preview_changed(text: String, ok: bool)
signal built(ok: bool)
## Something was placed where it cannot work: no road, line or pipe reaches it.
signal left_unconnected(title: String, text: String)
signal menu_requested()
## The player pressed the mouse on the map with a building tool in hand.
signal drawing_started()
## A big or risky placement needs confirmation on the consequence card before it is built.
signal confirm_service(service_id: String, tile: Vector2i, result: Dictionary)

const CLICK_SLOP_PX: float = 6.0
const STREET_SHADE: Color = Color(0.12, 0.12, 0.13, 1.6)
const BLOCKED_COLOR: Color = Color(1.0, 0.28, 0.22, 0.55)

var sim_world: SimWorld
var camera_rig: CameraRig
var tool_state: ToolState = ToolState.new()
var preview_building: Dictionary = {}
var _highlight_mm: MultiMeshInstance3D
var reach_ring: ReachRing = ReachRing.new()
var _highlight_mat: StandardMaterial3D
## A see-through copy of the building under the mouse, coloured by whether it fits.
var _ghost: MeshInstance3D
var _ghost_mat: StandardMaterial3D
## Scaffolding shown on ghost during construction phase
var _ghost_scaffolding: MultiMeshInstance3D
var _ghost_scaffolding_mat: StandardMaterial3D
var _right_press: Vector2 = Vector2.INF
var _preview_ok: bool = true
var _streets_off: bool = false
var _streets_turned: bool = false
var _zone_street_tiles: Dictionary = {}
## A big service the player must confirm on the consequence card before it is built.
var _pending_service: String = ""
var _pending_tile: Vector2i = Vector2i(-1, -1)


func setup(p_world: SimWorld, p_camera_rig: CameraRig) -> void:
	cancel_confirmed()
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
		elif kev.pressed and not kev.echo and tool_state.mode == ToolState.Mode.TRANSIT:
			if kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER:
				get_viewport().set_input_as_handled()
				_finish_transit_line()
			elif kev.keycode == KEY_BACKSPACE and not tool_state.transit_stops.is_empty():
				get_viewport().set_input_as_handled()
				tool_state.transit_stops.pop_back()
				_refresh_highlight()
		elif kev.pressed and not kev.echo and tool_state.mode == ToolState.Mode.INTERCHANGE and kev.keycode == KEY_R:
			tool_state.interchange_rotation = (tool_state.interchange_rotation + 1) % 2
			_refresh_highlight()
		elif kev.pressed and not kev.echo and tool_state.mode == ToolState.Mode.PLANT_TREES and kev.keycode == KEY_R:
			var idx: int = TerrainTools.TREE_MODES.find(tool_state.tree_mode)
			tool_state.tree_mode = TerrainTools.TREE_MODES[(idx + 1) % TerrainTools.TREE_MODES.size()]
			_refresh_highlight()
		elif kev.pressed and not kev.echo and tool_state.mode == ToolState.Mode.ROAD and kev.keycode == KEY_O:
			tool_state.one_way = not tool_state.one_way
			_refresh_highlight()
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_set_street_keys(mm.shift_pressed, mm.alt_pressed)
		_update_hover_from_screen(mm.position)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_set_street_keys(mb.shift_pressed, mb.alt_pressed)
			_update_hover_from_screen(mb.position)
			if mb.pressed:
				if tool_state.mode != ToolState.Mode.NONE:
					drawing_started.emit()
				if tool_state.mode == ToolState.Mode.NONE:
					var car: int = car_sampler.pick_car(camera_rig.camera, mb.position) if car_sampler != null else -1
					var person: Dictionary = {}
					if car < 0 and pedestrian_view != null:
						person = pedestrian_view.pick_person(camera_rig.camera, mb.position, tool_state.hovered_tile)
					if car >= 0:
						vehicle_clicked.emit(car)
					elif not person.is_empty():
						person_clicked.emit(person)
					elif tool_state.hovered_tile.x >= 0:
						tile_clicked.emit(tool_state.hovered_tile)
				elif tool_state.mode == ToolState.Mode.TRANSIT:
					_add_transit_stop(tool_state.hovered_tile)
				elif tool_state.mode == ToolState.Mode.TRUCKS:
					if tool_state.hovered_tile.x >= 0:
						built.emit(sim_world.command_bus.toggle_truck_ban(tool_state.hovered_tile))
				elif tool_state.mode == ToolState.Mode.FOOTBRIDGE:
					if tool_state.hovered_tile.x >= 0:
						built.emit(sim_world.command_bus.toggle_footbridge(tool_state.hovered_tile))
				elif tool_state.mode == ToolState.Mode.TOLL:
					if tool_state.hovered_tile.x >= 0:
						built.emit(sim_world.command_bus.toll_click(tool_state.hovered_tile))
				elif tool_state.mode == ToolState.Mode.LANES:
					if LaneControl.can_control(sim_world.road_graph, tool_state.hovered_tile):
						junction_clicked.emit(tool_state.hovered_tile)
				elif tool_state.mode == ToolState.Mode.INTERCHANGE:
					if tool_state.hovered_tile.x >= 0:
						built.emit(sim_world.command_bus.place_interchange(tool_state.hovered_tile, tool_state.interchange_rotation, tool_state.interchange_kind))
				elif tool_state.mode == ToolState.Mode.JUNCTION or tool_state.mode == ToolState.Mode.FLIP:
					if tool_state.hovered_tile.x >= 0:
						var done: bool
						if tool_state.mode == ToolState.Mode.FLIP:
							done = sim_world.command_bus.flip_one_way(tool_state.hovered_tile)
						else:
							done = sim_world.command_bus.set_junction(tool_state.hovered_tile, _junction_choice())
						built.emit(done)
				elif tool_state.mode == ToolState.Mode.ROUNDABOUT or tool_state.mode == ToolState.Mode.RAMP:
					if tool_state.hovered_tile.x >= 0:
						var placed: bool
						if tool_state.mode == ToolState.Mode.RAMP:
							placed = sim_world.command_bus.place_ramp(tool_state.hovered_tile)
						else:
							placed = sim_world.command_bus.place_roundabout(tool_state.hovered_tile, tool_state.roundabout_radius, tool_state.road_type)
						built.emit(placed)
				elif tool_state.mode == ToolState.Mode.ROAD and tool_state.road_shape == RoadShapes.Shape.BEND:
					_bend_click()
				else:
					tool_state.begin_drag(tool_state.hovered_tile)
					if tool_state.mode == ToolState.Mode.PLANT_TREES and tool_state.tree_mode == "forest":
						_append_tree_paint(tool_state.hovered_tile)
			elif tool_state.is_dragging and not (tool_state.mode == ToolState.Mode.ROAD and tool_state.road_shape == RoadShapes.Shape.BEND):
				_commit_drag()
			_refresh_highlight()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			# A right drag turns the camera; a right click puts the tool away.
			if mb.pressed:
				_right_press = mb.position
			elif _right_press.distance_to(mb.position) < CLICK_SLOP_PX:
				put_tool_away()


func _set_street_keys(off: bool, turned: bool) -> void:
	if off != _streets_off or turned != _streets_turned:
		_streets_off = off
		_streets_turned = turned
		if tool_state.mode == ToolState.Mode.ZONE:
			_refresh_highlight()


func _wants_streets() -> bool:
	return sim_world.options.small_streets and not _streets_off


## The streets that come with the zone being drawn. Shift leaves them out, Alt turns them.
func _planned_streets(tiles: Array[Vector2i]) -> Array[Array]:
	if tool_state.zone_type == Zones.Type.NONE or not _wants_streets() or not tool_state.is_dragging or tiles.size() < 9:
		return []
	var rect: Rect2i = TilePicking.rect_between(tiles[0], tiles[tiles.size() - 1], Rect2i(0, 0, sim_world.width, sim_world.height))
	return [] if sim_world._has_zoning(rect) else ZoneStreets.plan(sim_world, rect, tool_state.zone_type, _streets_turned)


## Cancels the current drag, or the tool itself. Returns false when there was nothing to put away.
func put_tool_away() -> bool:
	if tool_state.mode == ToolState.Mode.TRANSIT and not tool_state.transit_stops.is_empty():
		tool_state.transit_stops.clear()
	elif tool_state.is_dragging:
		tool_state.cancel_drag()
	elif tool_state.mode != ToolState.Mode.NONE:
		tool_state.set_mode(ToolState.Mode.NONE)
	else:
		return false
	_refresh_highlight()
	return true


func _on_mode_changed(_mode: ToolState.Mode) -> void:
	_refresh_highlight()


const SNAP_RADIUS: int = 1
## True while the hovered tile was pulled onto an existing road end or junction (hold Alt to turn snapping off).
var snapped_to_road: bool = false
## True while a bend's turning point is held on the line of the road end it starts from.
var inline_with_road: bool = false


func _update_hover_from_screen(screen_pos: Vector2) -> void:
	var cam: Camera3D = camera_rig.camera
	var origin: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var tile: Vector2i = TilePicking.ray_to_tile(origin, dir, sim_world.terrain)
	snapped_to_road = false
	var free_hand: bool = Input.is_key_pressed(KEY_ALT)
	# A tile that is already road is left alone, and a drag never snaps back to where it began, so short side streets stay possible.
	if tool_state.mode == ToolState.Mode.ROAD and tile.x >= 0 and not free_hand and not sim_world.road_graph.has_road(tile):
		var n: Vector2i = sim_world.road_graph.nearest_node(tile, SNAP_RADIUS)
		if n.x >= 0 and not (tool_state.is_dragging and n == tool_state.drag_start):
			tile = n
			snapped_to_road = true
	# Leaving a road end: a bend's turning point is kept on the line of that end, so the new road continues it.
	if tool_state.mode == ToolState.Mode.ROAD and tool_state.road_shape == RoadShapes.Shape.BEND and tool_state.is_dragging and tool_state.bend_stage == 1 and tile.x >= 0 and not free_hand:
		var d: Vector2i = sim_world.road_graph.end_direction(tool_state.drag_start)
		if d != Vector2i.ZERO:
			var rel: Vector2i = tile - tool_state.drag_start
			var k: int = maxi(2, rel.x * d.x + rel.y * d.y)
			tile = tool_state.drag_start + d * k
			inline_with_road = true
	else:
		inline_with_road = false
	if tile != tool_state.hovered_tile:
		tool_state.update_hover(tile)
		if tool_state.is_dragging and tool_state.mode == ToolState.Mode.PLANT_TREES and tool_state.tree_mode == "forest":
			_append_tree_paint(tile)
		_refresh_highlight()


func _is_line_tool() -> bool:
	return tool_state.mode == ToolState.Mode.UTILITY and (tool_state.service_id == "power_line" or tool_state.service_id == "water_pipe")


## The three clicks of a bent road: start, bend, end.
func _bend_click() -> void:
	var t: Vector2i = tool_state.hovered_tile
	if t.x < 0:
		return
	if not tool_state.is_dragging:
		tool_state.begin_drag(t)
		tool_state.bend_stage = 1
	elif tool_state.bend_stage == 1:
		if t != tool_state.drag_start:
			tool_state.bend_via = t
			tool_state.bend_stage = 2
	else:
		_commit_drag()


func _commit_drag() -> void:
	var bounds: Rect2i = Rect2i(0, 0, sim_world.width, sim_world.height)
	var start: Vector2i = tool_state.drag_start
	var via: Vector2i = tool_state.bend_via if tool_state.bend_stage >= 2 else Vector2i(-1, -1)
	if tool_state.mode == ToolState.Mode.BUS_LANE:
		tool_state.cancel_drag()
		built.emit(sim_world.command_bus.toggle_bus_lane(start, tool_state.hovered_tile))
		return
	if tool_state.mode == ToolState.Mode.FLYOVER:
		tool_state.cancel_drag()
		built.emit(sim_world.command_bus.build_flyover(start, tool_state.hovered_tile))
		return
	if tool_state.mode == ToolState.Mode.PATH:
		tool_state.cancel_drag()
		built.emit(sim_world.command_bus.build_path(start, tool_state.hovered_tile, tool_state.path_kind))
		return
	if tool_state.mode == ToolState.Mode.RESHAPE:
		tool_state.cancel_drag()
		built.emit(sim_world.command_bus.reshape_road(start, tool_state.hovered_tile, tool_state.middle_use))
		return
	if tool_state.mode == ToolState.Mode.PLANT_TREES:
		var tree_tiles: Array[Vector2i] = _tree_preview_tiles(bounds)
		var kind: int = WideWorld.TREE_FOREST if tool_state.tree_mode == "forest" else WideWorld.TREE_SINGLE
		tool_state.cancel_drag()
		built.emit(sim_world.command_bus.plant_trees(tree_tiles, kind))
		return
	var tiles: Array[Vector2i] = tool_state.end_drag(bounds)
	if tiles.is_empty():
		return
	var ok: bool = false
	if tool_state.mode == ToolState.Mode.ZONE:
		ok = sim_world.command_bus.zone_area(TilePicking.rect_between(tiles[0], tiles[tiles.size() - 1], bounds), tool_state.zone_type, _wants_streets(), _streets_turned)
	elif tool_state.mode == ToolState.Mode.BULLDOZE:
		ok = sim_world.command_bus.bulldoze(TilePicking.rect_between(tiles[0], tiles[tiles.size() - 1], bounds))
	elif tool_state.mode == ToolState.Mode.ROAD:
		ok = sim_world.command_bus.place_shaped_road(start, tiles[tiles.size() - 1], tool_state.road_type, RoadShapes.SHAPE_NAMES[tool_state.road_shape], tool_state.one_way, tool_state.road_level, via, Input.is_key_pressed(KEY_SHIFT))
	elif _is_line_tool():
		for t: Vector2i in tiles:
			ok = sim_world.command_bus.place_service(t, tool_state.service_id) or ok
	elif tool_state.mode == ToolState.Mode.SERVICE or tool_state.mode == ToolState.Mode.UTILITY:
		# Buildings land where the mouse is let go, so a slipped click can be corrected.
		var tile: Vector2i = tool_state.hovered_tile
		var service_id: String = tool_state.service_id
		if not bounds.has_point(tile):
			built.emit(false)
			return
		var result: Dictionary = Consequences.of(sim_world, service_id, tile)
		var risks: Array[Dictionary] = result["risks"]
		if bool(result["big"]) or risks.any(func(risk: Dictionary) -> bool: return str(risk["chance"]) in ["medium", "high"]):
			_pending_service = service_id
			_pending_tile = tile
			_refresh_highlight()
			result["name"] = str(_building_def().get("name", service_id))
			confirm_service.emit(service_id, tile, result)
			return
		ok = _place_building(service_id, tile)
	elif tool_state.mode == ToolState.Mode.WATERFRONT:
		var tile: Vector2i = tool_state.hovered_tile
		var kind: int = tool_state.waterfront_kind
		if not bounds.has_point(tile):
			built.emit(false)
			return
		ok = sim_world.command_bus.place_waterfront(tile, kind)
	built.emit(ok)


func place_confirmed(service_id: String, tile: Vector2i) -> bool:
	if _pending_service.is_empty() or service_id != _pending_service or tile != _pending_tile:
		return false
	cancel_confirmed()
	var ok: bool = _place_building(service_id, tile)
	built.emit(ok)
	return ok


func cancel_confirmed() -> void:
	_pending_service = ""
	_pending_tile = Vector2i(-1, -1)


func _place_building(service_id: String, tile: Vector2i) -> bool:
	var def: Dictionary = _building_def(service_id)
	var bounds: Rect2i = Rect2i(0, 0, sim_world.width, sim_world.height)
	var spot: Array[Vector2i] = _building_tiles(tile, def, bounds)
	var kind: String = str(def.get("kind", ""))
	var ok: bool = sim_world.command_bus.place_service(tile, service_id)
	if ok and not spot.is_empty() and not _touches_network(spot, kind):
		left_unconnected.emit(str(def.get("name", "This building")) + " is not connected", _unconnected_text(kind))
	return ok


func _add_transit_stop(tile: Vector2i) -> void:
	if tile.x < 0:
		return
	tile = sim_world.transit.shared_station(sim_world, tool_state.transit_mode, tile)
	var stops: Array[Vector2i] = tool_state.transit_stops
	if not stops.is_empty() and stops[stops.size() - 1] == tile:
		_finish_transit_line()
		return
	if stops.has(tile):
		return
	var def: Dictionary = sim_world.transit.get_def(tool_state.transit_mode)
	var problem: String = sim_world.transit._stop_problem(sim_world, tool_state.transit_mode, tile)
	if not problem.is_empty():
		sim_world.action_failed.emit(problem)
		built.emit(false)
		return
	stops.append(tile)
	tool_state.transit_stops = stops
	built.emit(true)
	_refresh_highlight()
	if def.is_empty():
		return


func _finish_transit_line() -> void:
	var stops: Array[Vector2i] = tool_state.transit_stops
	if stops.size() < 2:
		return
	var ok: bool = sim_world.command_bus.build_transit_line(tool_state.transit_mode, stops.duplicate(), -1, "", tool_state.rail_place)
	if ok:
		tool_state.transit_stops.clear()
	built.emit(ok)
	_refresh_highlight()


func _ensure_highlight_mesh() -> void:
	if _highlight_mm != null:
		return
	_highlight_mat = StandardMaterial3D.new()
	_highlight_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight_mat.vertex_color_use_as_albedo = true

	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(7.6, 7.6)

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = 0

	_highlight_mm = MultiMeshInstance3D.new()
	_highlight_mm.name = "TileHighlight"
	_highlight_mm.multimesh = mm
	_highlight_mm.material_override = _highlight_mat
	_highlight_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_highlight_mm)
	add_child(reach_ring)

	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.albedo_color = Color(0.5, 0.6, 1.0, 0.35)

	_ghost = MeshInstance3D.new()
	_ghost.name = "BuildingGhost"
	_ghost.material_override = _ghost_mat
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	add_child(_ghost)

	# Initialize scaffolding for ghost preview
	_ghost_scaffolding_mat = StandardMaterial3D.new()
	_ghost_scaffolding_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_scaffolding_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_scaffolding_mat.albedo_color = Color(0.7, 0.7, 0.7, 0.6)

	_ghost_scaffolding = MultiMeshInstance3D.new()
	_ghost_scaffolding.name = "GhostScaffolding"
	var scaf_mm: MultiMesh = MultiMesh.new()
	scaf_mm.transform_format = MultiMesh.TRANSFORM_3D
	scaf_mm.mesh = _create_scaffolding_mesh()
	_ghost_scaffolding.multimesh = scaf_mm
	_ghost_scaffolding.material_override = _ghost_scaffolding_mat
	_ghost_scaffolding.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost_scaffolding.visible = false
	add_child(_ghost_scaffolding)


## Create a simple scaffolding mesh (cylindrical posts with horizontal beams)
func _create_scaffolding_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	
	# Simple box for scaffolding - could be enhanced later
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.2, 4.0, 0.2)
	
	st.create_from_mesh(box)
	return st.commit() as ArrayMesh


func _refresh_highlight() -> void:
	if sim_world == null or _highlight_mm == null:
		return
	var bounds: Rect2i = Rect2i(0, 0, sim_world.width, sim_world.height)
	var tiles: Array[Vector2i] = _preview_tiles(bounds)
	# Valid site highlighting: when Geothermal or Dam tool is active and nothing is
	# being previewed, show all valid placement spots so the player sees where to build.
	if tiles.is_empty() and tool_state.mode != ToolState.Mode.NONE:
		if tool_state.mode == ToolState.Mode.UTILITY and tool_state.service_id == "geothermal_plant":
			sim_world.compute_hot_ground()
		tiles = _valid_site_tiles(bounds)
	_zone_street_tiles.clear()
	var text: String = _describe_preview(tiles)
	var mm: MultiMesh = _highlight_mm.multimesh
	mm.instance_count = tiles.size()
	_highlight_mat.albedo_color = _mode_color() if _preview_ok else BLOCKED_COLOR
	for i: int in range(tiles.size()):
		var t: Vector2i = tiles[i]
		var pos: Vector3 = sim_world.terrain.tile_to_world(t.x, t.y)
		pos.y = maxf(pos.y, sim_world.terrain.sea_level) + 0.35
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
		mm.set_instance_color(i, STREET_SHADE if _zone_street_tiles.has(t) else Color.WHITE)
	_refresh_reach()
	preview_building = {}
	if not tiles.is_empty() and tool_state.mode in [ToolState.Mode.SERVICE, ToolState.Mode.UTILITY] and not _is_line_tool():
		preview_building = _building_def()
	# Update ghost preview color based on validity
	if _ghost_mat != null:
		_ghost_mat.albedo_color.a = 0.35 if _preview_ok else 0.55  # More red when invalid
		if not _preview_ok:
			_ghost_mat.albedo_color = Color(1.0, 0.28, 0.22, 0.55)  # Red for invalid
		else:
			_ghost_mat.albedo_color = Color(0.5, 0.6, 1.0, 0.35)  # Blue for valid
	# Show ghost preview for building tools
	if tool_state.mode == ToolState.Mode.SERVICE or tool_state.mode == ToolState.Mode.UTILITY or tool_state.mode == ToolState.Mode.ZONE:
		if not tiles.is_empty() and tool_state.hovered_tile.x >= 0:
			_place_ghost(tool_state.hovered_tile)
		else:
			if _ghost != null:
				_ghost.visible = false
			if _ghost_scaffolding != null:
				_ghost_scaffolding.visible = false
	preview_changed.emit(text, _preview_ok)


## All tiles where the currently selected Geothermal or Dam tool can build.
## Highlighted when the tool is active and the player is not hovering a specific tile.
func _valid_site_tiles(bounds: Rect2i) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	# Geothermal plant: only on hot ground.
	if tool_state.mode == ToolState.Mode.UTILITY and tool_state.service_id == "geothermal_plant":
		for y: int in range(bounds.position.y, bounds.end.y):
			for x: int in range(bounds.position.x, bounds.end.x):
				if sim_world.terrain.is_hot_ground(x, y):
					tiles.append(Vector2i(x, y))
	# Dam: where upstream is higher than downstream so water can pool behind it.
	elif tool_state.mode == ToolState.Mode.UTILITY and tool_state.service_id == "hydro_dam":
		for y: int in range(bounds.position.y, bounds.end.y):
			for x: int in range(bounds.position.x, bounds.end.x):
				if DamSystem.valid_dam_site(sim_world, Vector2i(x, y)):
					tiles.append(Vector2i(x, y))
	return tiles


## A station, school or hospital shows its circle while it is being placed.
func _refresh_reach() -> void:
	if tool_state.mode != ToolState.Mode.SERVICE or not sim_world.services.has_def(tool_state.service_id) or not Rect2i(0, 0, sim_world.width, sim_world.height).has_point(tool_state.hovered_tile):
		reach_ring.clear()
		return
	var def: Dictionary = sim_world.services.get_def(tool_state.service_id)
	var sz: Array = def.get("size", [1, 1]) as Array
	reach_ring.show_definition(sim_world, tool_state.hovered_tile, Vector2i(int(sz[0]), int(sz[1])), def)


func _place_ghost(tile: Vector2i) -> void:
	if _ghost == null or sim_world == null:
		return
	if tile.x < 0:
		_ghost.visible = false
		if _ghost_scaffolding != null:
			_ghost_scaffolding.visible = false
		return
	
	var def: Dictionary = _building_def()
	if def.is_empty():
		_ghost.visible = false
		if _ghost_scaffolding != null:
			_ghost_scaffolding.visible = false
		return
	
	var preview_tiles: Array[Vector2i] = _preview_tiles(Rect2i(0, 0, sim_world.width, sim_world.height))
	if not preview_tiles.is_empty() and not _preview_ok:
		_ghost.visible = false
		if _ghost_scaffolding != null:
			_ghost_scaffolding.visible = false
		return
	
	var ts: float = sim_world.terrain.tile_size
	var size: Array = def.get("size", [1, 1]) as Array
	var sz: Vector2i = Vector2i(int(size[0]), int(size[1]))
	
	# Calculate position at tile centre
	var pos: Vector3 = sim_world.terrain.tile_to_world(tile.x, tile.y)
	pos.y = maxf(pos.y, sim_world.terrain.sea_level)
	
	# Check if this is a service/utility building (uses LandmarkBuilder) or zone building
	var is_service: bool = tool_state.mode == ToolState.Mode.SERVICE
	var is_utility: bool = tool_state.mode == ToolState.Mode.UTILITY
	var is_zone: bool = tool_state.mode == ToolState.Mode.ZONE
	
	if is_service or is_utility:
		# Service buildings use LandmarkBuilder for procedural mesh
		var def_id: String = tool_state.service_id
		var mesh: Mesh = LandmarkBuilder.get_mesh(def_id, sz, ts)
		_ghost.mesh = mesh
		_ghost.visible = true
		_ghost.transform.origin = pos + Vector3(0.0, 0.5 * ts, 0.0)
		_ghost.rotation.y = _compute_building_yaw(tile)
	elif is_zone:
		# Zone buildings - use the terrain tile height for proper positioning
		var gy: float = maxf(sim_world.terrain.get_tile_height(tile.x, tile.y), sim_world.terrain.sea_level)
		_ghost.visible = true
		_ghost.transform.origin = Vector3(pos.x, gy + 0.5 * ts, pos.z)
		_ghost.rotation.y = 0.0
		# For zone buildings, we could generate a preview mesh, but for now use a colored box
		# that changes based on zone type
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(sz.x * ts * 0.9, (sz.y * ts) * 0.5, sz.y * ts * 0.9)
		_ghost.mesh = box
		# Color by zone type
		var zone_color: Color = Color(0.3, 0.7, 0.3, 0.35)
		match tool_state.zone_type:
			Zones.Type.RESIDENTIAL:
				zone_color = Color(0.3, 0.5, 0.8, 0.35)
			Zones.Type.COMMERCIAL:
				zone_color = Color(0.8, 0.5, 0.3, 0.35)
			Zones.Type.INDUSTRIAL_LOW, Zones.Type.INDUSTRIAL_MED, Zones.Type.INDUSTRIAL_HIGH:
				zone_color = Color(0.6, 0.6, 0.6, 0.35)
		_ghost_mat.albedo_color = zone_color
	
	# Show scaffolding for buildings under construction (visible when previewing)
	_update_ghost_scaffolding(tile, sz, pos)


## Compute the yaw for a building based on adjacent roads
func _compute_building_yaw(tile: Vector2i) -> float:
	var ts: float = sim_world.terrain.tile_size
	var sides: Array[Array] = [[Vector2i(0, 1), 0.0], [Vector2i(1, 0), PI * 0.5], [Vector2i(0, -1), PI], [Vector2i(-1, 0), -PI * 0.5]]
	var best_score: int = 0
	var best_yaw: float = 0.0
	for side: Array in sides:
		var dir: Vector2i = side[0] as Vector2i
		var score: int = 0
		for i: int in range(5):
			var t: Vector2i = tile + dir * i
			if sim_world.road_graph.has_road(t):
				score += 1
		if score > best_score:
			best_score = score
			best_yaw = float(side[1])
	return best_yaw


## Update scaffolding visibility for the ghost preview
func _update_ghost_scaffolding(tile: Vector2i, sz: Vector2i, pos: Vector3) -> void:
	if _ghost_scaffolding == null:
		return
	
	# Scaffolding is always visible on ghost preview to indicate construction phase
	# It appears for 12 months (CONSTRUCTION_DAYS)
	_ghost_scaffolding.visible = true
	
	var ts: float = sim_world.terrain.tile_size
	var gy: float = maxf(sim_world.terrain.get_tile_height(tile.x, tile.y), sim_world.terrain.sea_level)
	
	# Create scaffolding transforms around the building perimeter
	var scaf_h: float = 3.0  # Scaffolding height in world units
	var scaf_transforms: Array[Transform3D] = []
	
	# Add corner posts and perimeter beams
	for ox: float in [-1.0, 1.0]:
		for oz: float in [-1.0, 1.0]:
			var p: Vector3 = Vector3(pos.x + ox * sz.x * ts * 0.4, gy + scaf_h * 0.5, pos.z + oz * sz.y * ts * 0.4)
			var t: Transform3D = Transform3D(Basis.IDENTITY, p)
			scaf_transforms.append(t)
	
	# Add center posts if building is large
	if sz.x > 2 or sz.y > 2:
		var center_pos: Vector3 = Vector3(pos.x, gy + scaf_h * 0.5, pos.z)
		scaf_transforms.append(Transform3D(Basis.IDENTITY, center_pos))
	
	var mm: MultiMesh = _ghost_scaffolding.multimesh
	mm.instance_count = scaf_transforms.size()
	for i: int in range(scaf_transforms.size()):
		mm.set_instance_transform(i, scaf_transforms[i])


## The circle of the service building the player has clicked on.
func show_reach_of(tile: Vector2i) -> void:
	var i: int = tile.y * sim_world.width + tile.x
	var sid: int = sim_world.services.tile_to_service[i] if i >= 0 and i < sim_world.services.tile_to_service.size() else -1
	if sid < 0:
		reach_ring.clear()
		return
	var s: Dictionary = sim_world.services.service_buildings[sid]
	reach_ring.show_for(sim_world, s["origin"] as Vector2i, s["size"] as Vector2i, str(s["category"]), int(s["radius_tiles"]))


func _preview_tiles(bounds: Rect2i) -> Array[Vector2i]:
	if tool_state.mode == ToolState.Mode.TRANSIT:
		return _transit_preview_tiles()
	if tool_state.mode == ToolState.Mode.BUS_LANE and bounds.has_point(tool_state.hovered_tile):
		return _bus_lane_tiles()
	if tool_state.mode == ToolState.Mode.FLYOVER and bounds.has_point(tool_state.hovered_tile):
		var over: Array[Vector2i] = (Flyovers.plan(sim_world.road_graph, _bus_lane_start(), tool_state.hovered_tile)["tiles"] as Array[Vector2i]).duplicate()
		if over.is_empty():
			over.append(tool_state.hovered_tile)
		return over
	if tool_state.mode == ToolState.Mode.PATH and bounds.has_point(tool_state.hovered_tile):
		var laid: Array[Vector2i] = (WalkPaths.plan(sim_world, _bus_lane_start(), tool_state.hovered_tile, tool_state.path_kind)["tiles"] as Array[Vector2i]).duplicate()
		if laid.is_empty():
			laid.append(tool_state.hovered_tile)
		return laid
	if tool_state.mode == ToolState.Mode.RESHAPE and bounds.has_point(tool_state.hovered_tile):
		var reshaped: Array[Vector2i] = (RoadReshape.plan(sim_world.road_graph, _bus_lane_start(), tool_state.hovered_tile, tool_state.middle_use)["tiles"] as Array[Vector2i]).duplicate()
		if reshaped.is_empty():
			reshaped.append(tool_state.hovered_tile)
		return reshaped
	if tool_state.mode == ToolState.Mode.INTERCHANGE and bounds.has_point(tool_state.hovered_tile):
		var plan: Dictionary = RoadBuilder.plan_for(tool_state.interchange_kind, tool_state.hovered_tile, tool_state.interchange_rotation)
		var shown: Array[Vector2i] = []
		shown.append_array(plan["deck"] as Array[Vector2i])
		for slip_v: Variant in (plan["slips"] as Array):
			for st: Vector2i in (slip_v as Array):
				shown.append(st)
		return shown
	if tool_state.mode == ToolState.Mode.PLANT_TREES:
		return _tree_preview_tiles(bounds)
	var is_building: bool = (tool_state.mode == ToolState.Mode.SERVICE or tool_state.mode == ToolState.Mode.UTILITY) and not _is_line_tool()
	if not is_building or not bounds.has_point(tool_state.hovered_tile):
		return tool_state.get_preview_tiles(bounds)
	return _building_tiles(tool_state.hovered_tile, _building_def(), bounds)


func _building_tiles(tile: Vector2i, def: Dictionary, bounds: Rect2i) -> Array[Vector2i]:
	var size: Array = def.get("size", [1, 1]) as Array
	return TilePicking.rect_to_tiles(tile, tile + Vector2i(int(size[0]) - 1, int(size[1]) - 1), bounds)


func _bus_lane_start() -> Vector2i:
	return tool_state.drag_start if tool_state.is_dragging else tool_state.hovered_tile


func _bus_lane_tiles() -> Array[Vector2i]:
	var shown: Array[Vector2i] = []
	for eid: int in BusLanes.plan(sim_world.road_graph, _bus_lane_start(), tool_state.hovered_tile)["edges"] as Array[int]:
		var tiles: Array[Vector2i] = sim_world.road_graph.edges[eid]["tiles"] as Array[Vector2i]
		shown.append_array(tiles.slice(1, tiles.size() - 1))
	if shown.is_empty():
		shown.append(tool_state.hovered_tile)
	return shown


func _describe_toll() -> String:
	var rg: RoadGraph = sim_world.road_graph
	var th: Vector2i = tool_state.hovered_tile
	var why: String = Tolls.problem(rg, th)
	_preview_ok = why.is_empty() and sim_world.funds >= Tolls.click_cost(rg, th)
	if not why.is_empty():
		return why
	var at: Vector2i = Tolls.on_stretch(rg, th)
	if at.x < 0:
		return "Toll booth %s  ·  cars stop to pay" % UiTheme.money(Tolls.BOOTH_COST)
	if str(rg.extras.toll[at]) == Tolls.BOOTH:
		return "Toll booth here  ·  click to make it automatic, %s" % UiTheme.money(Tolls.AUTO_COST)
	return "Automatic toll here  ·  click to remove it"


func _describe_bus_lane() -> String:
	var plan: Dictionary = BusLanes.plan(sim_world.road_graph, _bus_lane_start(), tool_state.hovered_tile)
	_preview_ok = str(plan["problem"]).is_empty()
	if not _preview_ok:
		return str(plan["problem"])
	if not bool(plan["add"]):
		return "Gives the bus lane back to cars"
	var fullest: float = 0.0
	for eid: int in plan["edges"] as Array[int]:
		var def: Dictionary = sim_world.road_graph.get_road_def(str(sim_world.road_graph.edges[eid]["road_type"]))
		fullest = maxf(fullest, float(sim_world.traffic.edge_volumes.get(eid, 0.0)) / (float(def["capacity"]) * float(def["bus_lane_keeps"])))
	return "Bus lane here  ·  the cars' lanes will be %d%% full" % roundi(fullest * 100.0)


func _describe_flyover() -> String:
	if not tool_state.is_dragging and Flyovers.level_at(sim_world.road_graph, tool_state.hovered_tile, 0) == 0 and Flyovers.level_at(sim_world.road_graph, tool_state.hovered_tile, 1) == 0:
		_preview_ok = true
		return "Drag along a road, over its junctions. Bends are fine"
	var plan: Dictionary = Flyovers.plan(sim_world.road_graph, _bus_lane_start(), tool_state.hovered_tile)
	_preview_ok = str(plan["problem"]).is_empty()
	if not _preview_ok:
		return str(plan["problem"])
	if bool(plan["ramp"]):
		return "Slip ramp  ·  %s  ·  cars join and leave here. Drag to take the flyover down" % UiTheme.money(int(plan["cost"])) if bool(plan["add"]) else "Takes this ramp down"
	if not bool(plan["add"]):
		return "Takes this flyover down"
	return "%s  ·  %s  ·  straight traffic goes over the junctions" % ["High flyover" if int(plan["level"]) == 2 else "Flyover", UiTheme.money(int(plan["cost"]))]


func _describe_path() -> String:
	var plan: Dictionary = WalkPaths.plan(sim_world, _bus_lane_start(), tool_state.hovered_tile, tool_state.path_kind)
	_preview_ok = str(plan["problem"]).is_empty()
	if not _preview_ok:
		return str(plan["problem"])
	return "%s  ·  %s  ·  short trips along it are %s" % [sim_world.services.get_def(tool_state.path_kind)["name"], UiTheme.money(int(plan["cost"])), "cycled" if tool_state.path_kind == "cycle_path" else "walked"]


func _describe_reshape() -> String:
	var rg: RoadGraph = sim_world.road_graph
	var use: String = tool_state.middle_use
	var plan: Dictionary = RoadReshape.plan(rg, _bus_lane_start(), tool_state.hovered_tile, use)
	_preview_ok = str(plan["problem"]).is_empty()
	if not _preview_ok:
		return str(plan["problem"])
	if use == "open":
		return "Gives the middle back to the cars"
	if (plan["tiles"] as Array[Vector2i]).all(func(t: Vector2i) -> bool: return RoadReshape.covered(rg, t)):
		return "%s  ·  %s  ·  under the flyover, the cars keep their lanes" % [(RoadReshape.USES[use] as Dictionary)["label"], UiTheme.money(int(plan["cost"]))]
	var fullest: float = 0.0
	for eid: int in plan["edges"] as Array[int]:
		var edge: Dictionary = rg.edges[eid]
		var kept: float = RoadReshape.room_kept(str(edge["road_type"]), int(edge["flow"]) != 0, use)
		fullest = maxf(fullest, float(sim_world.traffic.edge_volumes.get(eid, 0.0)) / maxf(1.0, float(edge["capacity"]) * kept * rg.capacity_mult))
	return "%s  ·  %s  ·  the cars' lanes will be %d%% full" % [(RoadReshape.USES[use] as Dictionary)["label"], UiTheme.money(int(plan["cost"])), roundi(fullest * 100.0)]


func _building_def(id: String = "") -> Dictionary:
	if id.is_empty():
		id = tool_state.service_id
	return sim_world.utilities.get_def(id) if sim_world.utilities.has_def(id) else sim_world.services.get_def(id)


## What to do about a building that was just placed out of reach of the city.
func _unconnected_text(kind: String) -> String:
	match kind:
		"power_plant":
			return "It powers nothing yet. Build a road within %d tiles of it, or run a power line to it." % UtilitiesSystem.HOOKUP_TILES
		"water_source":
			return "It waters nobody yet. Build a road within %d tiles of it, or lay a water pipe to it." % UtilitiesSystem.HOOKUP_TILES
		_:
			return "It reaches nobody yet. Build a road right beside it."


## Text for the hint beside the mouse. Also sets _preview_ok.
func _describe_preview(tiles: Array[Vector2i]) -> String:
	_preview_ok = true
	if tiles.is_empty() or tool_state.mode == ToolState.Mode.NONE:
		return ""
	match tool_state.mode:
		ToolState.Mode.ROAD:
			if tool_state.road_shape == RoadShapes.Shape.BEND and tool_state.is_dragging and tool_state.bend_stage == 1:
				return "Click where the road should bend"
			return ("Joins the road  ·  " if snapped_to_road else "") + _describe_road(tiles) + ("  ·  click the end" if tool_state.road_shape == RoadShapes.Shape.BEND and tool_state.bend_stage == 2 else "")
		ToolState.Mode.ROUNDABOUT:
			return _describe_roundabout(tiles)
		ToolState.Mode.RAMP:
			return _describe_ramp()
		ToolState.Mode.LANES:
			_preview_ok = LaneControl.can_control(sim_world.road_graph, tool_state.hovered_tile)
			return "Click to choose the lanes of this junction" if _preview_ok else "Click a junction, where three or more roads meet"
		ToolState.Mode.BUS_LANE:
			return _describe_bus_lane()
		ToolState.Mode.RESHAPE:
			return _describe_reshape()
		ToolState.Mode.FLYOVER:
			return _describe_flyover()
		ToolState.Mode.PATH:
			return _describe_path()
		ToolState.Mode.FOOTBRIDGE:
			var span: Dictionary = Footbridges.plan(sim_world.road_graph, tool_state.hovered_tile)
			_preview_ok = str(span["problem"]).is_empty()
			if not _preview_ok:
				return str(span["problem"])
			return "Footbridge  ·  %s  ·  more cars get through" % UiTheme.money(int(span["cost"])) if bool(span["add"]) else "Takes this footbridge down"
		ToolState.Mode.TRUCKS:
			var th: Vector2i = tool_state.hovered_tile
			_preview_ok = sim_world.road_graph.get_edge_for_tile(th) >= 0
			if not _preview_ok:
				return "Click a road between two junctions"
			return "Trucks are banned here  ·  click to allow them" if sim_world.road_graph.extras.no_trucks.has(th) else "Click to ban trucks from this road"
		ToolState.Mode.TOLL:
			return _describe_toll()
		ToolState.Mode.INTERCHANGE:
			var info: Dictionary = RoadBuilder.check_interchange(sim_world, tool_state.hovered_tile, tool_state.interchange_rotation, tool_state.interchange_kind)
			_preview_ok = bool(info["ok"]) and sim_world.funds >= int(info["cost"])
			return ("%s  ·  R turns it" % UiTheme.money(int(info["cost"]))) if bool(info["ok"]) else str(info["reason"])
		ToolState.Mode.JUNCTION:
			return _describe_junction()
		ToolState.Mode.FLIP:
			return _describe_flip()
		ToolState.Mode.TRANSIT:
			return _describe_transit()
		ToolState.Mode.WATERFRONT:
			return "Build on the shore"
		ToolState.Mode.PLANT_TREES:
			return _describe_trees(tiles)
		ToolState.Mode.ZONE:
			return _describe_zone(tiles)
		ToolState.Mode.BULLDOZE:
			var bounds: Rect2i = Rect2i(0, 0, sim_world.width, sim_world.height)
			var selected: Rect2i = TilePicking.rect_between(tiles[0], tiles[tiles.size() - 1], bounds)
			var fee: int = sim_world.services.landfill_clearance_cost(selected)
			if fee > 0:
				_preview_ok = sim_world.funds >= fee
				return "Clear the full landfill  ·  %s" % UiTheme.money(fee)
			return "Drag over what you want to remove" if not tool_state.is_dragging else "Remove everything here"
	if _is_line_tool():
		return UiTheme.money(int(_building_def().get("cost", 0)) * tiles.size())
	var problem: String = sim_world.get_placement_problem(tool_state.service_id, tool_state.hovered_tile)
	if not problem.is_empty():
		_preview_ok = false
		return problem
	if not _touches_network(tiles, str(_building_def().get("kind", ""))):
		return "Not beside a road yet, so it won't reach anyone"
	return ""


func _level_id() -> int:
	return RoadGraph.LEVEL_BRIDGE if tool_state.road_level == "bridge" else (RoadGraph.LEVEL_TUNNEL if tool_state.road_level == "tunnel" else RoadGraph.LEVEL_GROUND)


func _describe_roundabout(tiles: Array[Vector2i]) -> String:
	if tiles.size() < 8:
		_preview_ok = false
		return "Doesn't fit here"
	var blocked: bool = false
	var cost_probe: Dictionary = RoadBuilder.check(sim_world, tiles, tool_state.road_type, RoadGraph.LEVEL_GROUND)
	blocked = not str(cost_probe["problem"]).is_empty()
	var cost: int = int(cost_probe["cost"])
	_preview_ok = not blocked and cost <= sim_world.funds
	if blocked:
		return "Can't build a roundabout here"
	return "%s  ·  click to build%s" % [UiTheme.money(cost), "" if _preview_ok else "\nNot enough money"]


func _describe_ramp() -> String:
	var t: Vector2i = tool_state.hovered_tile
	_preview_ok = sim_world.road_graph.has_road(t) and sim_world.road_graph.get_level(t) != RoadGraph.LEVEL_RAMP and sim_world.funds >= RoadGraph.RAMP_COST
	if not sim_world.road_graph.has_road(t):
		return "Click a highway or bridge tile to add a ramp"
	return "%s  ·  a ramp lets traffic on and off" % UiTheme.money(RoadGraph.RAMP_COST)


func _append_tree_paint(center: Vector2i) -> void:
	if sim_world == null or not sim_world.terrain.in_tile_bounds(center.x, center.y):
		return
	var seen: Dictionary = {}
	for existing: Vector2i in tool_state.paint_tiles:
		seen[existing] = true
	for t: Vector2i in TerrainTools.brush_tiles(sim_world, center, tool_state.tree_brush_radius):
		if not seen.has(t):
			seen[t] = true
			tool_state.paint_tiles.append(t)


func _tree_preview_tiles(bounds: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if tool_state.tree_mode == "forest":
		if tool_state.is_dragging and not tool_state.paint_tiles.is_empty():
			out.assign(tool_state.paint_tiles)
			return out
		if bounds.has_point(tool_state.hovered_tile):
			return TerrainTools.brush_tiles(sim_world, tool_state.hovered_tile, tool_state.tree_brush_radius)
		return out
	if tool_state.tree_mode == "row":
		if tool_state.is_dragging and bounds.has_point(tool_state.drag_start):
			var end_pt: Vector2i = tool_state.hovered_tile if bounds.has_point(tool_state.hovered_tile) else tool_state.drag_start
			return TerrainTools.tree_line_tiles(sim_world, tool_state.drag_start, end_pt)
		if bounds.has_point(tool_state.hovered_tile):
			out.append(tool_state.hovered_tile)
		return out
	if bounds.has_point(tool_state.hovered_tile):
		out.append(tool_state.hovered_tile)
	return out


func _describe_trees(tiles: Array[Vector2i]) -> String:
	var kind: int = WideWorld.TREE_FOREST if tool_state.tree_mode == "forest" else WideWorld.TREE_SINGLE
	var plan: Dictionary = TerrainTools.plan_trees(sim_world, tiles, kind)
	var count: int = (plan["tiles"] as Array).size()
	var cost: int = int(plan["cost"])
	_preview_ok = bool(plan["ok"])
	if count == 0:
		return str(plan["reason"])
	var label: String = "Small forest" if tool_state.tree_mode == "forest" else ("Tree row" if tool_state.tree_mode == "row" else "Plant tree")
	var price: String = "free until you found the city" if cost == 0 and not TerrainTools.is_founded(sim_world) else UiTheme.money(cost)
	var tail: String = "\nNot enough money" if cost > sim_world.funds else "  ·  R changes brush"
	return "%s (%d)  ·  %s%s" % [label, count, price, tail]


## The control a click gives the junction. A second click with the same tool gives it back to automatic.
func _junction_choice() -> String:
	var has_it: bool = str(sim_world.road_graph.extras.junction.get(tool_state.hovered_tile, "auto")) == tool_state.junction_control
	return "auto" if has_it else tool_state.junction_control


func _describe_junction() -> String:
	var t: Vector2i = tool_state.hovered_tile
	var rg: RoadGraph = sim_world.road_graph
	if not rg.is_junction(t):
		_preview_ok = false
		return "Click a junction, where three or more roads meet"
	var info: Dictionary = rg.junction_info(t, sim_world.traffic.node_volumes)
	var cost: int = int(RoadBuilder.JUNCTION_COST.get(_junction_choice(), 0))
	var now: String = str((RoadGraph.CONTROLS[rg.junction_control(t)] as Dictionary)["name"])
	_preview_ok = sim_world.funds >= cost and not rg.extras.roundabout.has(t)
	var load_text: String = "  ·  %d%% full" % roundi(float(info.get("ratio", 0.0)) * 100.0) if not info.is_empty() else ""
	if _junction_choice() == "auto":
		return "%s%s  ·  click to make it automatic again" % [now, load_text]
	return "%s  ·  now: %s%s" % [UiTheme.money(cost), now, load_text]


func _describe_flip() -> String:
	var t: Vector2i = tool_state.hovered_tile
	_preview_ok = sim_world.road_graph.extras.one_way.has(t) and sim_world.funds >= RoadBuilder.FLIP_COST
	if not sim_world.road_graph.extras.one_way.has(t):
		return "Click a one-way street to turn it around"
	return "%s  ·  turns this street around" % UiTheme.money(RoadBuilder.FLIP_COST)


func _transit_preview_tiles() -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var stops: Array[Vector2i] = tool_state.transit_stops
	var shown: Array = stops.duplicate()
	var hover: Vector2i = tool_state.hovered_tile
	if hover.x >= 0:
		hover = sim_world.transit.shared_station(sim_world, tool_state.transit_mode, hover)
	if hover.x >= 0 and not stops.has(hover):
		shown.append(hover)
	if shown.size() >= 2:
		var info: Dictionary = sim_world.transit.plan(sim_world, tool_state.transit_mode, shown, -1, tool_state.rail_place)
		if bool(info["ok"]):
			for t_v: Variant in (info["path"] as Array):
				tiles.append(t_v as Vector2i)
	for s: Vector2i in stops:
		if not tiles.has(s):
			tiles.append(s)
	if hover.x >= 0 and not tiles.has(hover):
		tiles.append(hover)
	return tiles


func _describe_transit() -> String:
	var def: Dictionary = sim_world.transit.get_def(tool_state.transit_mode)
	var stops: Array[Vector2i] = tool_state.transit_stops
	var name_text: String = str(def.get("name", "Line"))
	if stops.is_empty():
		return "Click a place for the first %s stop" % name_text.to_lower()
	var shown: Array = stops.duplicate()
	var hover: Vector2i = tool_state.hovered_tile
	if hover.x >= 0:
		hover = sim_world.transit.shared_station(sim_world, tool_state.transit_mode, hover)
	var hover_problem: String = ""
	if hover.x >= 0 and not stops.has(hover):
		hover_problem = sim_world.transit._stop_problem(sim_world, tool_state.transit_mode, hover)
		if hover_problem.is_empty():
			shown.append(hover)
	var info: Dictionary = sim_world.transit.plan(sim_world, tool_state.transit_mode, stops, -1, tool_state.rail_place)
	if not hover_problem.is_empty():
		_preview_ok = false
		return hover_problem
	if shown.size() > stops.size():
		var with_next: Dictionary = sim_world.transit.plan(sim_world, tool_state.transit_mode, shown, -1, tool_state.rail_place)
		if not bool(with_next["ok"]):
			_preview_ok = false
			return str(with_next["problem"])
		_preview_ok = true
		return "Click to add this stop  ·  %d stops so far\n%s if you stop here" % [stops.size(), UiTheme.money(int(with_next["cost"]))]
	if not bool(info["ok"]):
		_preview_ok = stops.size() < 2
		return "%d stop  ·  click the next stop" % stops.size() if stops.size() < 2 else str(info["problem"])
	_preview_ok = int(info["cost"]) <= sim_world.funds
	return "%d stops  ·  %s  ·  Enter builds the line, Backspace removes the last stop" % [stops.size(), UiTheme.money(int(info["cost"]))]


func _describe_road(tiles: Array[Vector2i]) -> String:
	var level: int = _level_id()
	match str(RoadBuilder.check(sim_world, tiles, tool_state.road_type, level)["problem"]):
		"":
			pass
		"water":
			_preview_ok = false
			return "Can't build this road on water"
		"slope":
			_preview_ok = false
			return "Too steep for a road. Try a bridge or a tunnel"
		"short":
			_preview_ok = false
			return "A bridge or tunnel needs at least three tiles"
		"occupied":
			_preview_ok = false
			return RoadBuilder.PROBLEM_OCCUPIED
		"building":
			_preview_ok = false
			return RoadBuilder.PROBLEM_BUILDING
		"raised":
			_preview_ok = false
			return RoadBuilder.PROBLEM_RAISED
		"ring":
			_preview_ok = false
			return RoadBuilder.PROBLEM_RING
		SanctuarySystem.PROTECTED:
			_preview_ok = false
			return SanctuarySystem.PROTECTED
		_:
			_preview_ok = false
			return "Can't build a road here"
	var cost: int = sim_world.road_graph.estimate_cost(tiles, tool_state.road_type, sim_world.terrain, level)
	_preview_ok = cost <= sim_world.funds
	if not tool_state.is_dragging:
		return "Click where the road starts" if tool_state.road_shape == RoadShapes.Shape.BEND else "Hold the left button and drag to draw a road"
	var extra: String = ""
	var effects: Dictionary = sim_world.road_graph.line_effects(tiles, tool_state.road_type, level)
	if int(effects["joins"]) > 0:
		extra += "  ·  joins the %s with a ramp" % ("roads here" if RoadGraph.is_highway(tool_state.road_type) else "highway")
	if int(effects["under"]) > 0:
		extra += "  ·  passes the bridge or tunnel"
	if tool_state.one_way:
		extra += "  ·  one way"
	if level == RoadGraph.LEVEL_BRIDGE:
		extra += "  ·  bridge"
	elif level == RoadGraph.LEVEL_TUNNEL:
		extra += "  ·  tunnel"
	return "%s  ·  %d tiles%s%s" % [UiTheme.money(cost), tiles.size(), extra, "" if _preview_ok else "\nNot enough money"]


## Only land within a lot's depth of a road can be built on, so the hint says how much of the area that is.
func _describe_zone(tiles: Array[Vector2i]) -> String:
	if tool_state.zone_type == Zones.Type.NONE:
		return "Clear zoning only. Buildings stay until bulldozed or lost."
	if not tool_state.is_dragging:
		return "Drag over land beside a road"
	var area: Rect2i = TilePicking.rect_between(tiles[0], tiles[tiles.size() - 1], Rect2i(0, 0, sim_world.width, sim_world.height))
	if sim_world._has_zoning(area):
		return "Buildings stay. Higher density can grow over time. Clear buildings that don't fit the new zone to redevelop."
	var lines: Array[Array] = _planned_streets(tiles)
	_zone_street_tiles = ZoneStreets.tiles_of(lines)
	var streets: String = ""
	if not lines.is_empty():
		var cost: int = ZoneStreets.cost_of(sim_world, lines)
		_preview_ok = cost <= sim_world.funds
		streets = "\nStreets inside: %s%s  ·  Shift leaves them out, Alt turns them" % [UiTheme.money(cost), "" if _preview_ok else ", not enough money"]
	if tiles.size() > 4000:
		return "%d tiles%s" % [tiles.size(), streets]
	var depth: int = maxi(2, int(Zones.density_of(tool_state.zone_type)) + 1)
	if tool_state.zone_type == Zones.Type.INDUSTRIAL_LOW:
		depth = 4
	var near: int = 0
	for t: Vector2i in tiles:
		if not _is_street(t) and not sim_world.terrain.is_water_tile(t.x, t.y) and _road_within(t, depth):
			near += 1
	if near == 0:
		return "No road here yet: this land waits, and fills up once a road reaches it"
	if not lines.is_empty():
		return "%d of %d tiles can be built on%s" % [near, tiles.size(), streets]
	return "%d of %d tiles can be built on%s" % [near, tiles.size(), "\nAdd roads through the middle to use the rest" if near * 3 < tiles.size() * 2 else ""]


func _is_street(t: Vector2i) -> bool:
	return _zone_street_tiles.has(t) or sim_world.road_graph.has_road(t)


func _road_within(t: Vector2i, depth: int) -> bool:
	for d: Vector2i in RoadGraph.DIRS:
		for step: int in range(1, depth + 1):
			if _is_street(t + d * step):
				return true
	return false


func _touches_network(tiles: Array[Vector2i], kind: String) -> bool:
	if kind in ["power_plant", "water_source"] and _road_near(tiles):
		return true
	for t: Vector2i in tiles:
		for d: Vector2i in RoadGraph.DIRS:
			var n: Vector2i = t + d
			if sim_world.road_graph.has_road(n):
				return true
			if n.x >= 0 and n.y >= 0 and n.x < sim_world.width and n.y < sim_world.height:
				if int(sim_world.utilities.power_lines.get_value(n.x, n.y)) == 1 or int(sim_world.utilities.water_pipes.get_value(n.x, n.y)) == 1:
					return true
	return false


## Plants and water towers connect to a road a few tiles away by themselves.
func _road_near(tiles: Array[Vector2i]) -> bool:
	var reach: Rect2i = TilePicking.rect_between(tiles[0], tiles[tiles.size() - 1], Rect2i(0, 0, sim_world.width, sim_world.height)).grow(UtilitiesSystem.HOOKUP_TILES)
	for y: int in range(reach.position.y, reach.end.y):
		for x: int in range(reach.position.x, reach.end.x):
			if sim_world.road_graph.has_road(Vector2i(x, y)):
				return true
	return false


func _mode_color() -> Color:
	match tool_state.mode:
		ToolState.Mode.ROAD, ToolState.Mode.ROUNDABOUT, ToolState.Mode.RAMP, ToolState.Mode.JUNCTION, ToolState.Mode.FLIP, ToolState.Mode.INTERCHANGE, ToolState.Mode.TRUCKS, ToolState.Mode.BUS_LANE, ToolState.Mode.LANES, ToolState.Mode.RESHAPE, ToolState.Mode.FLYOVER, ToolState.Mode.PATH, ToolState.Mode.FOOTBRIDGE, ToolState.Mode.TOLL:
			return Color(0.25, 0.85, 0.95, 0.5)
		ToolState.Mode.TRANSIT:
			return Color(0.95, 0.75, 0.30, 0.55)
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
