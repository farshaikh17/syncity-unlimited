class_name TestCityCamera
extends RefCounted
## The fixed city view: four directions, six zoom steps, and distances that follow the narrow lens.


static func run(assert_fn: Callable) -> void:
	var path: String = "user://test_camera_settings.json"
	var fresh: GameSettings = GameSettings.new()
	assert_fn.call(not fresh.city_view, "A new player starts with the free camera")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"city_view": true}))
	file.close()
	fresh.load_from_file(path)
	assert_fn.call(not fresh.city_view, "Settings from before the free camera became normal move over to it")
	fresh.city_view = true
	fresh.save_to_file(path)
	var again: GameSettings = GameSettings.new()
	again.load_from_file(path)
	assert_fn.call(again.city_view, "Choosing the fixed views is remembered")
	DirAccess.remove_absolute(path)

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
	holder.free()
