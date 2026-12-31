class_name TestCameraLimits
extends RefCounted
## Camera limits: high/middle-distance framing, free turning, and smooth lift of old low views.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.terrain.heights.fill(2.0)
	var holder: Node3D = Node3D.new()
	var rig: CameraRig = CameraRig.new()
	holder.add_child(rig)
	rig._ready()
	rig.configure(512.0, 512.0, world.tuning.get("camera", {}) as Dictionary, world.terrain)

	assert_fn.call(rig.pitch_min_deg >= 32.0, "Lowest camera tilt is at least 32 degrees (got %.1f)" % rig.pitch_min_deg)
	assert_fn.call(rig.zoom_min >= 50.0, "Closest camera zoom stays at middle distance (got %.1f)" % rig.zoom_min)

	# Even if an older config passes lower limits, the floor holds.
	rig.configure(512.0, 512.0, {"pitch_min_deg": 20.0, "zoom_min": 24.0}, world.terrain)
	assert_fn.call(rig.pitch_min_deg >= 32.0 and rig.zoom_min >= 50.0, "Old low camera config values are lifted to the new floor")

	# Right-drag downward cannot push tilt below pitch_min_deg, while turning stays free.
	rig.start_at(Vector3(256.0, 0.0, 256.0), 120.0)
	var start_yaw: float = rig._goal_yaw
	rig._rotating = true
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(200.0, -5000.0)
	drag.button_mask = MOUSE_BUTTON_MASK_RIGHT
	rig._unhandled_input(drag)
	rig._rotating = false
	assert_fn.call(rad_to_deg(rig._goal_pitch) >= 31.99, "Tilting down stops at %.1f degrees" % rig.pitch_min_deg)
	assert_fn.call(absf(rig._goal_yaw - start_yaw) > 0.5, "Turning stays free while tilting")

	# Zooming in repeatedly stops at zoom_min and keeps the eye well above street level.
	for i: int in range(30):
		rig.zoom_by(0.8, Vector2.ZERO)
	assert_fn.call(is_equal_approx(rig._goal_zoom, rig.zoom_min), "Zooming in stops at zoom_min")
	for i: int in range(120):
		rig._process(0.05)
	var eye_height: float = rig._zoom_distance * sin(rig._pitch_rad)
	assert_fn.call(eye_height >= 25.0, "Closest lowest view stays well above street level (%.1f m)" % eye_height)

	# An old saved view that was too low (20 deg, 24 m) glides smoothly up to the allowed floor.
	rig._pitch_rad = deg_to_rad(20.0)
	rig._zoom_distance = 24.0
	rig.set_view({"x": 200.0, "z": 220.0, "zoom": 24.0, "yaw": 1.25, "pitch": deg_to_rad(20.0), "city": false})
	assert_fn.call(rad_to_deg(rig._goal_pitch) >= 31.99 and rig._goal_zoom >= 50.0, "Old saved view goals are clamped to allowed limits")
	assert_fn.call(rad_to_deg(rig._pitch_rad) < 25.0 and rig._zoom_distance < 35.0, "Old saved view does not snap abruptly before gliding")
	rig._process(0.05)
	assert_fn.call(rad_to_deg(rig._pitch_rad) > 20.5 and rad_to_deg(rig._pitch_rad) < 31.5, "Old saved view moves up smoothly step by step")
	for i: int in range(120):
		rig._process(0.05)
	assert_fn.call(rad_to_deg(rig._pitch_rad) >= 31.9 and rig._zoom_distance >= 49.9, "Old saved view settles at the new floor")
	assert_fn.call(is_equal_approx(rig._yaw_rad, 1.25), "Old saved view keeps its free yaw angle")

	(Engine.get_main_loop() as SceneTree).root.add_child(holder)
	_test_captured_release(rig, assert_fn)
	holder.free()

## The HUD consumes a right/middle release before unhandled input sees it.
## Subsequent left-button road drawing must not yaw, pitch or pan the camera.
static func _test_captured_release(rig: CameraRig, check: Callable) -> void:
	rig.start_at(Vector3(256.0, 0.0, 256.0), 120.0)
	var right: InputEventMouseButton = InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	rig._unhandled_input(right)
	var drag: InputEventMouseMotion = InputEventMouseMotion.new()
	drag.relative = Vector2(30, 15)
	drag.button_mask = MOUSE_BUTTON_MASK_RIGHT
	var before: Dictionary = rig.get_view()
	rig._unhandled_input(drag)
	check.call(rig.get_view()["yaw"] != before["yaw"], "A real held right drag still turns the camera")
	right.pressed = false
	rig._input(right) # GUI receives/consumes release afterwards
	before = rig.get_view()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	rig._unhandled_input(drag)
	check.call(rig.get_view() == before and not rig._rotating, "GUI-consumed release cannot carry rotation into a road drag")
	right.pressed = true
	rig._unhandled_input(right)
	before = rig.get_view()
	rig._unhandled_input(drag) # OS dropped the release entirely
	check.call(rig.get_view() == before and not rig._rotating, "The left-only motion mask clears a lost right release")
	var middle: InputEventMouseButton = InputEventMouseButton.new()
	middle.button_index = MOUSE_BUTTON_MIDDLE
	middle.pressed = true
	rig._unhandled_input(middle)
	drag.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	before = rig.get_view()
	rig._unhandled_input(drag)
	check.call(rig.get_view() != before, "A genuine middle drag still pans")
	middle.pressed = false
	rig._input(middle)
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	before = rig.get_view()
	rig._unhandled_input(drag)
	check.call(rig.get_view() == before and not rig._panning, "GUI-consumed middle release cannot pan during road drawing")
	rig._unhandled_input(right)
	rig.input_enabled = false
	rig.input_enabled = true
	check.call(not rig._rotating and not rig._panning, "Entering and leaving a menu cancels a live gesture immediately")
	rig._unhandled_input(right)
	rig._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check.call(not rig._rotating, "Window focus loss cancels a live rotation")
