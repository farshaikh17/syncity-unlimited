class_name TestCityCamera
extends RefCounted
## The fixed city view: four directions, six zoom steps, and distances that follow the narrow lens.


static func run(assert_fn: Callable) -> void:
	var path: String = "user://test_camera_settings.json"
	var fresh: GameSettings = GameSettings.new()
	assert_fn.call(not fresh.city_view, "A new player starts with the free camera")
	assert_fn.call(fresh.edge_pan, "Edge scrolling starts enabled")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"city_view": true}))
	file.close()
	fresh.load_from_file(path)
	assert_fn.call(not fresh.city_view, "Settings from before the free camera became normal move over to it")
	assert_fn.call(fresh.edge_pan, "An older settings file without an edge scrolling preference uses the default")
	fresh.city_view = true
	fresh.edge_pan = false
	fresh.save_to_file(path)
	var again: GameSettings = GameSettings.new()
	again.load_from_file(path)
	assert_fn.call(again.city_view, "Choosing the fixed views is remembered")
	assert_fn.call(not again.edge_pan, "An explicit edge scrolling opt-out is remembered")
	DirAccess.remove_absolute(path)
	for size: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080)]:
		var area := Rect2(Vector2.ZERO, size)
		assert_fn.call(CameraRig.edge_pan_direction(Vector2(size.x - 3, size.y * 0.5), area, 3.0) == Vector2.RIGHT and CameraRig.edge_pan_direction(Vector2(0, 0), area, 3.0) == Vector2(-1, -1), "The inside edge pans at %s" % size)
		assert_fn.call(CameraRig.edge_pan_direction(size, area, 3.0) == Vector2.ZERO and CameraRig.edge_pan_direction(size * 0.5, area, 3.0) == Vector2.ZERO, "The centre and points outside the window do not pan at %s" % size)

	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.terrain.heights.fill(2.0)
	var holder: Node3D = Node3D.new()
	var rig: CameraRig = CameraRig.new()
	holder.add_child(rig)
	rig._ready()
	rig.configure(512.0, 512.0, {}, world.terrain)
	var tree_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	holder.add_child(tree_node)
	ViewScale.set_range(tree_node, 100.0, 400.0)

	rig.set_city_view(true)
	rig.start_at(Vector3(256.0, 0.0, 256.0), 300.0)
	assert_fn.call(CameraRig.CITY_ZOOMS.has(rig._zoom_distance), "The city view starts on one of its zoom steps")
	assert_fn.call(rig.camera_distance() > rig._zoom_distance * 3.0, "The narrow lens stands further away")
	assert_fn.call(is_equal_approx(tree_node.visibility_range_end, 400.0 * ViewScale.factor) and ViewScale.factor > 3.0, "Things hide by what fits on screen, not by the longer distance")

	var yaws: Dictionary = {}
	for turn: int in range(4):
		for i: int in range(120):
			rig._process(0.05)
		yaws[roundi(rad_to_deg(wrapf(rig._yaw_rad, 0.0, TAU)) * 10.0)] = true
		rig._on_key(KEY_Q)
	assert_fn.call(yaws.keys().all(func(y: int) -> bool: return (y - 225) % 900 == 0) and yaws.size() == 4, "Q visits four fixed directions (%s)" % str(yaws.keys()))

	for i: int in range(10):
		rig.step_zoom(1, Vector2.ZERO)
	assert_fn.call(is_equal_approx(rig._goal_zoom, CameraRig.CITY_ZOOMS[5]), "Zooming out stops at the last step")
	var seen: int = 1
	for i: int in range(10):
		var before: float = rig._goal_zoom
		rig.step_zoom(-1, Vector2.ZERO)
		seen += 1 if rig._goal_zoom < before else 0
	assert_fn.call(seen == 6, "There are six zoom steps (%d)" % seen)

	var picked: bool = true
	for step: int in range(6):
		rig.start_at(Vector3(256.0, 0.0, 256.0), CameraRig.CITY_ZOOMS[step])
		var view: Transform3D = rig.transform * rig._yaw_pivot.transform * rig._pitch_pivot.transform * rig.camera.transform
		var tile: Vector2i = TilePicking.ray_to_tile(view.origin, -view.basis.z, world.terrain)
		if not is_equal_approx(rig._zoom_distance, CameraRig.CITY_ZOOMS[step]) or (tile - Vector2i(32, 32)).abs() > Vector2i(1, 1):
			picked = false
	assert_fn.call(picked, "The middle of the screen picks the right tile in every zoom step")

	rig.set_city_view(false)
	assert_fn.call(is_equal_approx(ViewScale.factor, 1.0) and is_equal_approx(tree_node.visibility_range_end, 400.0), "The free camera puts all distances back")
	_test_building_clearance(rig, assert_fn)
	holder.free()


static func _test_building_clearance(rig: CameraRig, assert_fn: Callable) -> void:
	var bounds := AABB(Vector3(10.0, 0.0, 12.0), Vector3(8.0, 30.0, 8.0))
	rig.building_bounds_at = func(_point: Vector3) -> AABB: return bounds
	var eye := Vector3(14.0, 24.0, 16.0)
	var street := Vector3(2.0, 6.0, 16.0)
	var cleared: Vector3 = rig._clear_eye(eye, street)
	assert_fn.call(cleared.x < bounds.position.x and not bounds.has_point(cleared),
		"An eye inside a walk-up moves onto the street side of the wall")
	assert_fn.call((cleared - street).normalized().is_equal_approx((eye - street).normalized()),
		"The camera preserves its line of sight when it can clear the wall along the orbit ray")
	var roof: Vector3 = rig._clear_eye(eye, Vector3(14.0, 6.0, 16.0))
	assert_fn.call(roof.y > bounds.end.y, "When the eye and target are inside, the camera clears the roof")
	assert_fn.call(rig._clear_eye(street, eye).is_equal_approx(street), "An unobstructed camera keeps its original placement")
