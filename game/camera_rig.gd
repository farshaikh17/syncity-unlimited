class_name CameraRig
extends Node3D
## City camera: glides to where it is told. WASD or middle-drag moves, wheel zooms toward the mouse, right-drag turns, Q/E turn by 45 degrees.
## It follows the ground, so it never ends up inside a hill.

const GLIDE: float = 11.0
const MIN_CLEARANCE_M: float = 5.0

@export var pan_speed: float = 180.0
@export var edge_pan_margin: int = 3
@export var edge_pan_enabled: bool = false
@export var zoom_min: float = 24.0
@export var zoom_max: float = 2400.0
@export var zoom_step_ratio: float = 1.18
@export var rotate_sensitivity: float = 0.005
@export var pitch_min_deg: float = 20.0
@export var pitch_max_deg: float = 80.0
@export var step_angle_deg: float = 45.0

var map_bounds_meters: Vector2 = Vector2(2048.0, 2048.0)
var terrain: TerrainMap
## Off while a menu is open, so typing a city name doesn't move the camera.
var input_enabled: bool = true
## Slow turn behind the start menu, in radians per second.
var idle_spin: float = 0.0

var _zoom_distance: float = 280.0
var _yaw_rad: float = 0.0
var _pitch_rad: float = deg_to_rad(45.0)
var _goal_pos: Vector3 = Vector3.ZERO
var _goal_zoom: float = 280.0
var _goal_yaw: float = 0.0
var _goal_pitch: float = deg_to_rad(45.0)
## Set when something places the camera exactly (pictures, tests); the ground is followed again after the next move.
var _placed: bool = false
var _rotating: bool = false
var _panning: bool = false

var _yaw_pivot: Node3D
var _pitch_pivot: Node3D
var camera: Camera3D


func _ready() -> void:
	_ensure_rig_nodes()
	_apply_transform()


func configure(p_map_width_m: float, p_map_height_m: float, cfg: Dictionary = {}, p_terrain: TerrainMap = null) -> void:
	_ensure_rig_nodes()
	terrain = p_terrain
	map_bounds_meters = Vector2(maxf(32.0, p_map_width_m), maxf(32.0, p_map_height_m))
	pan_speed = float(cfg.get("pan_speed", pan_speed))
	edge_pan_margin = int(cfg.get("edge_pan_margin", edge_pan_margin))
	edge_pan_enabled = bool(cfg.get("edge_pan_enabled", edge_pan_enabled))
	zoom_min = float(cfg.get("zoom_min", zoom_min))
	zoom_max = float(cfg.get("zoom_max", zoom_max))
	zoom_step_ratio = float(cfg.get("zoom_step_ratio", zoom_step_ratio))
	rotate_sensitivity = float(cfg.get("rotate_sensitivity", rotate_sensitivity))
	pitch_min_deg = float(cfg.get("pitch_min_deg", pitch_min_deg))
	pitch_max_deg = float(cfg.get("pitch_max_deg", pitch_max_deg))
	step_angle_deg = float(cfg.get("step_angle_deg", step_angle_deg))

	position = Vector3(map_bounds_meters.x * 0.5, 0.0, map_bounds_meters.y * 0.5)
	position.y = _ground_at(position)
	_zoom_distance = clampf(_zoom_distance, zoom_min, zoom_max)
	_apply_transform()
	_placed = false


## Jumps to a spot and carries on from there with normal control.
func start_at(point: Vector3, distance: float) -> void:
	position = Vector3(point.x, 0.0, point.z)
	position.y = _ground_at(position)
	_zoom_distance = clampf(distance, zoom_min, zoom_max)
	_yaw_rad = deg_to_rad(30.0)
	_pitch_rad = deg_to_rad(42.0)
	_apply_transform()
	_placed = false


## Glides to a spot on the map, for "show me" buttons.
func look_at_point(point: Vector3, distance: float = -1.0) -> void:
	_placed = false
	_goal_pos = _clamp_to_map(point)
	if distance > 0.0:
		_goal_zoom = clampf(distance, zoom_min, zoom_max)


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rotating = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(1.0 / _wheel_ratio(mb), mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(_wheel_ratio(mb), mb.position)
	elif event is InputEventMagnifyGesture:
		var mg: InputEventMagnifyGesture = event as InputEventMagnifyGesture
		zoom_by(1.0 / maxf(0.1, mg.factor), mg.position)
	elif event is InputEventPanGesture:
		# Two-finger scrolling on a laptop touchpad.
		var pg: InputEventPanGesture = event as InputEventPanGesture
		zoom_by(pow(zoom_step_ratio, pg.delta.y), pg.position)
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _rotating:
			_placed = false
			_goal_yaw -= mm.relative.x * rotate_sensitivity
			_goal_pitch = clampf(_goal_pitch + mm.relative.y * rotate_sensitivity, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))
		elif _panning:
			var metres_per_px: float = _zoom_distance * 2.0 * tan(deg_to_rad(camera.fov * 0.5)) / maxf(1.0, get_viewport().get_visible_rect().size.y)
			_move_goal(Vector2(-mm.relative.x, -mm.relative.y / maxf(0.35, sin(_pitch_rad))) * metres_per_px)
	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_Q:
				_goal_yaw += deg_to_rad(step_angle_deg)
			elif key_ev.keycode == KEY_E:
				_goal_yaw -= deg_to_rad(step_angle_deg)


func _wheel_ratio(mb: InputEventMouseButton) -> float:
	return pow(zoom_step_ratio, clampf(mb.factor, 0.05, 3.0) if mb.factor > 0.0 else 1.0)


## Zooming in keeps the spot under the mouse where it is; zooming out keeps the middle of the picture.
func zoom_by(ratio: float, screen_pos: Vector2) -> void:
	_placed = false
	var new_zoom: float = clampf(_goal_zoom * ratio, zoom_min, zoom_max)
	if new_zoom < _goal_zoom and camera.is_inside_tree():
		var dir: Vector3 = camera.project_ray_normal(screen_pos)
		var from: Vector3 = camera.project_ray_origin(screen_pos)
		if dir.y < -0.05:
			var hit: Vector3 = from + dir * ((from.y - position.y) / -dir.y)
			var pull: float = 1.0 - new_zoom / _goal_zoom
			var shift: Vector3 = (hit - _goal_pos) * pull
			shift.y = 0.0
			_goal_pos = _clamp_to_map(_goal_pos + shift.limit_length(_goal_zoom * 0.5))
	_goal_zoom = new_zoom


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.1)
	if input_enabled:
		_pan_from_keys_and_edges(dt)
	else:
		_rotating = false
		_panning = false
	_goal_yaw += idle_spin * dt
	if _placed:
		return
	var k: float = 1.0 - exp(-GLIDE * dt)
	position.x = lerpf(position.x, _goal_pos.x, k)
	position.z = lerpf(position.z, _goal_pos.z, k)
	position.y = lerpf(position.y, _ground_at(position), k * 0.6)
	_zoom_distance = lerpf(_zoom_distance, _goal_zoom, k)
	_yaw_rad = lerpf(_yaw_rad, _goal_yaw, k)
	_pitch_rad = lerpf(_pitch_rad, _goal_pitch, k)
	_place_camera()
	_keep_above_ground()


func _pan_from_keys_and_edges(dt: float) -> void:
	var pan_input: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		pan_input.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		pan_input.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		pan_input.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		pan_input.x += 1.0

	if edge_pan_enabled and get_window().has_focus():
		var vp: Viewport = get_viewport()
		var vp_size: Vector2 = vp.get_visible_rect().size
		var mouse: Vector2 = vp.get_mouse_position()
		var margin: float = float(edge_pan_margin)
		if Rect2(Vector2.ZERO, vp_size).has_point(mouse):
			pan_input.x += float(mouse.x > vp_size.x - margin) - float(mouse.x < margin)
			pan_input.y += float(mouse.y > vp_size.y - margin) - float(mouse.y < margin)

	if pan_input != Vector2.ZERO:
		_move_goal(pan_input.normalized() * pan_speed * clampf(_goal_zoom / 280.0, 0.25, 5.0) * dt)


## Moves by metres right (x) and toward the viewer (y), whichever way the camera is turned.
func _move_goal(metres: Vector2) -> void:
	_placed = false
	var toward: Vector3 = Vector3(sin(_yaw_rad), 0.0, cos(_yaw_rad))
	var right: Vector3 = Vector3(cos(_yaw_rad), 0.0, -sin(_yaw_rad))
	_goal_pos = _clamp_to_map(_goal_pos + right * metres.x + toward * metres.y)


func _clamp_to_map(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, 0.0, map_bounds_meters.x), 0.0, clampf(p.z, 0.0, map_bounds_meters.y))


func _ground_at(p: Vector3) -> float:
	if terrain == null:
		return 0.0
	var tx: int = int(p.x / terrain.tile_size)
	var ty: int = int(p.z / terrain.tile_size)
	if not terrain.in_tile_bounds(tx, ty):
		return terrain.sea_level
	return maxf(terrain.get_tile_height(tx, ty), terrain.sea_level)


func _keep_above_ground() -> void:
	if terrain == null or not camera.is_inside_tree():
		return
	var at: Vector3 = camera.global_position
	var lift: float = _ground_at(at) + MIN_CLEARANCE_M - at.y
	if lift > 0.0:
		position.y += lift


func _ensure_rig_nodes() -> void:
	if _yaw_pivot != null:
		return
	_yaw_pivot = get_node_or_null("YawPivot") as Node3D
	if _yaw_pivot == null:
		_yaw_pivot = Node3D.new()
		_yaw_pivot.name = "YawPivot"
		add_child(_yaw_pivot)

	_pitch_pivot = _yaw_pivot.get_node_or_null("PitchPivot") as Node3D
	if _pitch_pivot == null:
		_pitch_pivot = Node3D.new()
		_pitch_pivot.name = "PitchPivot"
		_yaw_pivot.add_child(_pitch_pivot)

	camera = _pitch_pivot.get_node_or_null("Camera3D") as Camera3D
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Camera3D"
		camera.far = 12000.0
		_pitch_pivot.add_child(camera)


## Jumps to the current values without gliding.
func _apply_transform() -> void:
	if _yaw_pivot == null:
		return
	_goal_pos = position
	_goal_zoom = _zoom_distance
	_goal_yaw = _yaw_rad
	_goal_pitch = _pitch_rad
	_placed = true
	_place_camera()


func _place_camera() -> void:
	_yaw_pivot.rotation.y = _yaw_rad
	_pitch_pivot.rotation.x = -_pitch_rad
	camera.position = Vector3(0.0, 0.0, _zoom_distance)
