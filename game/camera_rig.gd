class_name CameraRig
extends Node3D
## RTS-style map camera rig: WASD/edge pan, wheel zoom, right-drag orbit, Q/E 45-degree step.

@export var pan_speed: float = 180.0
@export var edge_pan_margin: int = 12
@export var edge_pan_enabled: bool = true
@export var zoom_min: float = 24.0
@export var zoom_max: float = 2400.0
@export var zoom_step_ratio: float = 1.15
@export var rotate_sensitivity: float = 0.005
@export var pitch_min_deg: float = 20.0
@export var pitch_max_deg: float = 80.0
@export var step_angle_deg: float = 45.0

var map_bounds_meters: Vector2 = Vector2(2048.0, 2048.0)
var _zoom_distance: float = 280.0
var _yaw_rad: float = 0.0
var _pitch_rad: float = deg_to_rad(45.0)
var _rotating: bool = false

var _yaw_pivot: Node3D
var _pitch_pivot: Node3D
var camera: Camera3D


func _ready() -> void:
	_ensure_rig_nodes()
	_apply_transform()


func configure(p_map_width_m: float, p_map_height_m: float, cfg: Dictionary = {}) -> void:
	_ensure_rig_nodes()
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
	_zoom_distance = clampf(_zoom_distance, zoom_min, zoom_max)
	_apply_transform()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rotating = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_distance = clampf(_zoom_distance / zoom_step_ratio, zoom_min, zoom_max)
			_apply_transform()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_distance = clampf(_zoom_distance * zoom_step_ratio, zoom_min, zoom_max)
			_apply_transform()
	elif event is InputEventMouseMotion and _rotating:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_yaw_rad -= mm.relative.x * rotate_sensitivity
		_pitch_rad = clampf(_pitch_rad + mm.relative.y * rotate_sensitivity, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))
		_apply_transform()
	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_Q:
				_yaw_rad += deg_to_rad(step_angle_deg)
				_apply_transform()
			elif key_ev.keycode == KEY_E:
				_yaw_rad -= deg_to_rad(step_angle_deg)
				_apply_transform()


func _process(delta: float) -> void:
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
		if vp_size.x > 0.0 and vp_size.y > 0.0:
			if mouse.x >= 0.0 and mouse.x < float(edge_pan_margin):
				pan_input.x -= 1.0
			elif mouse.x <= vp_size.x and mouse.x > vp_size.x - float(edge_pan_margin):
				pan_input.x += 1.0
			if mouse.y >= 0.0 and mouse.y < float(edge_pan_margin):
				pan_input.y -= 1.0
			elif mouse.y <= vp_size.y and mouse.y > vp_size.y - float(edge_pan_margin):
				pan_input.y += 1.0

	if pan_input != Vector2.ZERO:
		var dir: Vector2 = pan_input.normalized()
		var zoom_scale: float = clampf(_zoom_distance / 280.0, 0.25, 4.0)
		var forward: Vector3 = Vector3(-sin(_yaw_rad), 0.0, -cos(_yaw_rad))
		var right: Vector3 = Vector3(cos(_yaw_rad), 0.0, -sin(_yaw_rad))
		var move: Vector3 = (right * dir.x - forward * dir.y) * pan_speed * zoom_scale * delta
		position.x = clampf(position.x + move.x, 0.0, map_bounds_meters.x)
		position.z = clampf(position.z + move.z, 0.0, map_bounds_meters.y)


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


func _apply_transform() -> void:
	if _yaw_pivot == null:
		return
	_yaw_pivot.rotation.y = _yaw_rad
	_pitch_pivot.rotation.x = -_pitch_rad
	camera.position = Vector3(0.0, 0.0, _zoom_distance)
