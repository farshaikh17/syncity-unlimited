class_name CameraRig
extends Node3D
## City camera: glides to where it is told. WASD or middle-drag moves, wheel zooms toward the mouse, Q/E turn.
## City view: four fixed directions, six zoom steps, each with its own tilt, through a narrow lens so buildings keep their shape.
## Free view (normal): right-drag turns and tilts, any zoom. C switches between them.
## It follows the ground, so it never ends up inside a hill.

const GLIDE: float = 11.0
const MIN_CLEARANCE_M: float = 5.0
const BUILDING_CLEARANCE_M: float = 0.4
const WIDE_FOV: float = 75.0
const CITY_FOV: float = 20.0
## Streets run diagonally across the screen in every direction.
const CITY_YAW_DEG: float = 22.5
## Zoom steps from street to whole city, as distances of the free camera that shows the same area, and the tilt of each.
const CITY_ZOOMS: Array[float] = [50.0, 95.0, 180.0, 340.0, 640.0, 1200.0]
const CITY_TILTS: Array[float] = [32.0, 35.0, 40.0, 45.0, 48.0, 52.0]

signal view_changed(city_view: bool)

@export var pan_speed: float = 180.0
var pan_speed_multiplier: float = 1.0
@export var edge_pan_margin: int = 3
@export var edge_pan_enabled: bool = true
@export var zoom_min: float = 50.0
@export var zoom_max: float = 2400.0
@export var zoom_step_ratio: float = 1.18
@export var rotate_sensitivity: float = 0.005
@export var pitch_min_deg: float = 32.0
@export var pitch_max_deg: float = 80.0
@export var step_angle_deg: float = 45.0

var map_bounds_meters: Vector2 = Vector2(2048.0, 2048.0)
var terrain: TerrainMap
var building_bounds_at: Callable
## Off while a menu is open, so typing a city name doesn't move the camera.
var input_enabled: bool = true:
	set(value):
		input_enabled = value
		if not value:
			_cancel_mouse_gesture()
## Slow turn behind the start menu, in radians per second.
var idle_spin: float = 0.0
var city_view: bool = false
var _wheel_steps: float = 0.0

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
var _pan_button: MouseButton = MOUSE_BUTTON_NONE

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
	zoom_min = maxf(50.0, float(cfg.get("zoom_min", zoom_min)))
	zoom_max = maxf(zoom_min, float(cfg.get("zoom_max", zoom_max)))
	zoom_step_ratio = float(cfg.get("zoom_step_ratio", zoom_step_ratio))
	rotate_sensitivity = float(cfg.get("rotate_sensitivity", rotate_sensitivity))
	pitch_min_deg = maxf(32.0, float(cfg.get("pitch_min_deg", pitch_min_deg)))
	pitch_max_deg = maxf(pitch_min_deg, float(cfg.get("pitch_max_deg", pitch_max_deg)))
	step_angle_deg = float(cfg.get("step_angle_deg", step_angle_deg))

	position = Vector3(map_bounds_meters.x * 0.5, 0.0, map_bounds_meters.y * 0.5)
	position.y = _ground_at(position)
	_zoom_distance = clampf(_zoom_distance, zoom_min, zoom_max)
	_pitch_rad = clampf(_pitch_rad, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))
	_apply_transform()
	_placed = false


## Jumps to a spot and carries on from there with normal control.
func start_at(point: Vector3, distance: float) -> void:
	position = Vector3(point.x, 0.0, point.z)
	position.y = _ground_at(position)
	_zoom_distance = clampf(distance, zoom_min, zoom_max)
	_yaw_rad = deg_to_rad(30.0)
	_pitch_rad = deg_to_rad(42.0)
	if city_view:
		_goal_yaw = _yaw_rad
		_goal_zoom = _zoom_distance
		_snap_goals()
		_zoom_distance = _goal_zoom
		_yaw_rad = _goal_yaw
		_pitch_rad = _goal_pitch
	_apply_transform()
	_placed = false


## Glides to a spot on the map, for "show me" buttons.
func look_at_point(point: Vector3, distance: float = -1.0) -> void:
	_placed = false
	_goal_pos = _clamp_to_map(point)
	if distance > 0.0:
		_goal_zoom = clampf(distance, zoom_min, zoom_max)
	if city_view:
		_snap_goals()


## A drag may start over the map and end over a Control that consumes the
## release. Observe releases before GUI handling, but never take GUI presses.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if not mb.pressed:
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				_rotating = false
			if mb.button_index == _pan_button:
				_panning = false
				_pan_button = MOUSE_BUTTON_NONE


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_cancel_mouse_gesture()


func _cancel_mouse_gesture() -> void:
	_rotating = false
	_panning = false
	_pan_button = MOUSE_BUTTON_NONE


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			# The city view has fixed directions, so the right button drags the map there.
			if mb.pressed:
				_rotating = not city_view
				_panning = city_view
				_pan_button = MOUSE_BUTTON_RIGHT if city_view else MOUSE_BUTTON_NONE
			else:
				_input(mb)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				_rotating = false
				_panning = true
				_pan_button = MOUSE_BUTTON_MIDDLE
			else:
				_input(mb)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_wheel(-1.0, mb)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_wheel(1.0, mb)
	elif event is InputEventMagnifyGesture:
		var mg: InputEventMagnifyGesture = event as InputEventMagnifyGesture
		_smooth_zoom(1.0 / maxf(0.1, mg.factor), mg.position)
	elif event is InputEventPanGesture:
		# Two-finger scrolling on a laptop touchpad.
		var pg: InputEventPanGesture = event as InputEventPanGesture
		_smooth_zoom(pow(zoom_step_ratio, pg.delta.y), pg.position)
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		# Some platforms drop the release while focus changes. The latest
		# motion's button mask is authoritative; plain road-drawing motion
		# must never continue a previous camera gesture.
		if _rotating and not (mm.button_mask & MOUSE_BUTTON_MASK_RIGHT):
			_rotating = false
		var pan_mask: int = MOUSE_BUTTON_MASK_RIGHT if _pan_button == MOUSE_BUTTON_RIGHT else MOUSE_BUTTON_MASK_MIDDLE
		if _panning and not (mm.button_mask & pan_mask):
			_panning = false
			_pan_button = MOUSE_BUTTON_NONE
		if _rotating:
			_placed = false
			_goal_yaw -= mm.relative.x * rotate_sensitivity
			_goal_pitch = clampf(_goal_pitch + mm.relative.y * rotate_sensitivity, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))
		elif _panning:
			var metres_per_px: float = _zoom_distance * 2.0 * tan(deg_to_rad(WIDE_FOV * 0.5)) / maxf(1.0, get_viewport().get_visible_rect().size.y)
			_move_goal(Vector2(-mm.relative.x, -mm.relative.y / maxf(0.35, sin(_pitch_rad))) * metres_per_px)
	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			_on_key(GameSettings.logical_shortcut(key_ev))


func _on_key(code: Key) -> void:
	var turn: float = deg_to_rad(90.0 if city_view else step_angle_deg)
	var middle: Vector2 = get_viewport().get_visible_rect().size * 0.5 if is_inside_tree() else Vector2.ZERO
	match code:
		KEY_Q:
			_goal_yaw += turn
		KEY_E:
			_goal_yaw -= turn
		KEY_PAGEUP, KEY_EQUAL, KEY_KP_ADD:
			step_zoom(-1, middle)
		KEY_PAGEDOWN, KEY_MINUS, KEY_KP_SUBTRACT:
			step_zoom(1, middle)
		KEY_C:
			set_city_view(not city_view)
			view_changed.emit(city_view)
		_:
			return
	_placed = false


## Where the camera is, as plain numbers, so a bookmark can bring it back.
func get_view() -> Dictionary:
	return {"x": _goal_pos.x, "z": _goal_pos.z, "zoom": _goal_zoom, "yaw": _goal_yaw, "pitch": _goal_pitch, "city": city_view}


## Glides back to a view that get_view gave, lifting old too-low views smoothly.
func set_view(v: Dictionary) -> void:
	if bool(v.get("city", city_view)) != city_view:
		set_city_view(bool(v.get("city", city_view)))
		view_changed.emit(city_view)
	_placed = false
	_goal_pos = _clamp_to_map(Vector3(float(v.get("x", 0.0)), 0.0, float(v.get("z", 0.0))))
	_goal_zoom = clampf(float(v.get("zoom", _goal_zoom)), zoom_min, zoom_max)
	_goal_yaw = float(v.get("yaw", _goal_yaw))
	_goal_pitch = clampf(float(v.get("pitch", _goal_pitch)), deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))
	if city_view:
		_snap_goals()


## Switches between the fixed city view and the free 3D camera, keeping the place in the middle of the screen.
func set_city_view(on: bool) -> void:
	_ensure_rig_nodes()
	if on == city_view:
		return
	city_view = on
	_cancel_mouse_gesture()
	_wheel_steps = 0.0
	camera.fov = CITY_FOV if on else WIDE_FOV
	ViewScale.set_factor(get_parent(), camera_distance() / _zoom_distance)
	if on:
		_snap_goals()
		# The lens changes at once, so the rest does too.
		_zoom_distance = _goal_zoom
		_yaw_rad = _goal_yaw
		_pitch_rad = _goal_pitch
	_place_camera()


## How far away the camera really stands. A narrow lens needs more distance to show the same piece of city.
func camera_distance() -> float:
	return _zoom_distance * tan(deg_to_rad(WIDE_FOV * 0.5)) / tan(deg_to_rad(camera.fov * 0.5))


func view_yaw() -> float:
	return _yaw_rad


## How far the camera would stand with its normal wide lens; the same for the city view and the free camera.
func ground_zoom() -> float:
	return _zoom_distance


func city_zoom_step() -> int:
	var best: int = 0
	for i: int in range(CITY_ZOOMS.size()):
		if absf(log(CITY_ZOOMS[i] / _goal_zoom)) < absf(log(CITY_ZOOMS[best] / _goal_zoom)):
			best = i
	return best


## One zoom step nearer (-1) or farther (1).
func step_zoom(dir: int, screen_pos: Vector2) -> void:
	if not city_view:
		zoom_by(pow(zoom_step_ratio, float(dir) * 3.0), screen_pos)
		return
	var next: int = clampi(city_zoom_step() + dir, 0, CITY_ZOOMS.size() - 1)
	zoom_by(CITY_ZOOMS[next] / _goal_zoom, screen_pos)
	_goal_pitch = deg_to_rad(CITY_TILTS[next])


## Moves the goals to the nearest fixed direction, zoom step and tilt.
func _snap_goals() -> void:
	var step: int = city_zoom_step()
	_goal_zoom = CITY_ZOOMS[step]
	_goal_pitch = deg_to_rad(CITY_TILTS[step])
	var base: float = deg_to_rad(CITY_YAW_DEG)
	_goal_yaw = base + roundf((_goal_yaw - base) / (PI * 0.5)) * PI * 0.5


func _wheel(dir: float, mb: InputEventMouseButton) -> void:
	if not city_view:
		zoom_by(pow(_wheel_ratio(mb), dir), mb.position)
		return
	# Touchpads send many small turns; together they make one step.
	_wheel_steps += dir * (clampf(mb.factor, 0.05, 1.0) if mb.factor > 0.0 else 1.0)
	if absf(_wheel_steps) >= 0.99:
		step_zoom(int(signf(_wheel_steps)), mb.position)
		_wheel_steps = 0.0


func _wheel_ratio(mb: InputEventMouseButton) -> float:
	return pow(zoom_step_ratio, clampf(mb.factor, 0.05, 3.0) if mb.factor > 0.0 else 1.0)


## Touchpad gestures: the city view turns a long enough gesture into one step.
func _smooth_zoom(ratio: float, screen_pos: Vector2) -> void:
	if not city_view:
		zoom_by(ratio, screen_pos)
		return
	_wheel_steps += log(ratio) / log(1.5)
	if absf(_wheel_steps) >= 1.0:
		step_zoom(int(signf(_wheel_steps)), screen_pos)
		_wheel_steps = 0.0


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
		_cancel_mouse_gesture()
	_goal_yaw += idle_spin * dt
	if city_view and idle_spin == 0.0:
		_snap_goals()
	if _placed:
		return
	_goal_zoom = clampf(_goal_zoom, zoom_min, zoom_max)
	_goal_pitch = clampf(_goal_pitch, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))
	var k: float = 1.0 - exp(-GLIDE * dt)
	position.x = lerpf(position.x, _goal_pos.x, k)
	position.z = lerpf(position.z, _goal_pos.z, k)
	position.y = lerpf(position.y, _ground_at(position), k * 0.6)
	_zoom_distance = lerpf(_zoom_distance, _goal_zoom, k)
	_yaw_rad = lerpf(_yaw_rad, _goal_yaw, k)
	_pitch_rad = lerpf(_pitch_rad, _goal_pitch, k)
	_place_camera()
	_keep_above_ground()


## Preserve the map's base tuning; the player's preference is a multiplier.
func effective_pan_speed() -> float:
	return pan_speed * pan_speed_multiplier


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

	if edge_pan_enabled and is_inside_tree() and get_window().has_focus():
		var vp: Viewport = get_viewport()
		pan_input += edge_pan_direction(vp.get_mouse_position(), vp.get_visible_rect(), float(edge_pan_margin))

	if pan_input != Vector2.ZERO:
		_move_goal(pan_input.normalized() * effective_pan_speed() * clampf(_goal_zoom / 280.0, 0.25, 5.0) * dt)


static func edge_pan_direction(mouse: Vector2, area: Rect2, margin: float) -> Vector2:
	if not area.has_point(mouse):
		return Vector2.ZERO
	return Vector2(float(mouse.x >= area.end.x - margin) - float(mouse.x < area.position.x + margin),
		float(mouse.y >= area.end.y - margin) - float(mouse.y < area.position.y + margin))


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
	var away: float = camera_distance()
	camera.position = Vector3(0.0, 0.0, away)
	camera.rotation = Vector3.ZERO
	_keep_outside_buildings()
	away = camera.position.length()
	# The empty air in front of a far camera is skipped, which keeps shadows and depth sharp.
	camera.near = maxf(0.5, away - _zoom_distance * 1.7 - 260.0) if city_view else 0.05
	camera.far = away + _zoom_distance * 3.0 + 2500.0 if city_view else 12000.0


func _keep_outside_buildings() -> void:
	if not building_bounds_at.is_valid() or not camera.is_inside_tree():
		return
	var eye: Vector3 = camera.global_position
	var target: Vector3 = _pitch_pivot.global_position
	var corrected: Vector3 = _clear_eye(eye, target)
	if corrected.is_equal_approx(eye):
		return
	camera.global_position = corrected
	var direction: Vector3 = (target - corrected).normalized()
	camera.look_at(target, Vector3.FORWARD if absf(direction.y) > 0.999 else Vector3.UP)


func _clear_eye(eye: Vector3, target: Vector3) -> Vector3:
	var corrected: Vector3 = eye
	for i: int in range(4):
		var bounds: AABB = building_bounds_at.call(corrected)
		if not bounds.has_volume():
			break
		bounds = bounds.grow(BUILDING_CLEARANCE_M)
		if not bounds.has_point(corrected):
			break
		# Approach the same target from the first part of the orbit ray
		# outside the building. If the target is inside too, clear the roof.
		var exit: Variant = bounds.intersects_segment(target, corrected)
		if not bounds.has_point(target) and exit is Vector3 and target.distance_to(exit) > 1.0:
			corrected = (exit as Vector3).move_toward(target, BUILDING_CLEARANCE_M)
		else:
			corrected.y = bounds.end.y + BUILDING_CLEARANCE_M
			break
	return corrected
