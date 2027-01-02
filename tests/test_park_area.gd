extends RefCounted
## Park area geometry, editable contents and save snapshot.

static func run(assert_fn: Callable) -> void:
	var bounds: Rect2i = Rect2i(0, 0, 1200, 1200)
	var park: ParkArea = ParkArea.from_drag(Vector2i(30, 40), Vector2i(20, 20), bounds, 7, 15)
	var reverse: ParkArea = ParkArea.from_drag(Vector2i(20, 20), Vector2i(30, 40), bounds, 7, 15)
	assert_fn.call(park != null and reverse != null, "Drag works in either direction")
	assert_fn.call(park.tiles == Rect2i(20, 20, 11, 21), "Both ends included")
	assert_fn.call(park.to_dict() == reverse.to_dict(), "Generated edit state deterministic")
	assert_fn.call(park.area_sqm() == 11 * 21 * 64 and not park.paths.is_empty(), "Full grass area and paths")
	var remote: ParkArea = ParkArea.from_drag(Vector2i(1000, 1000), Vector2i(1010, 1020), bounds, 7, 15)
	assert_fn.call(remote.area_sqm() == park.area_sqm() and remote.paths == park.paths, "Map location does not truncate geometry")
	assert_fn.call(ParkArea.from_drag(Vector2i(-1, 0), Vector2i.ZERO, bounds, 1, 2) == null, "Refuses off-map drag")
	var small: ParkArea = ParkArea.from_drag(Vector2i.ZERO, Vector2i.ZERO, bounds, 1, 2)
	assert_fn.call(small != null and small.area_sqm() == 64.0, "One tile is allowed")
	var large: ParkArea = ParkArea.from_drag(Vector2i.ZERO, Vector2i(1000, 1000), bounds, 1, 2)
	assert_fn.call(large.area_sqm() == 1001.0 * 1001.0 * 64.0 and large.paths.size() == 2, "Oversized park retains full extent and paths")
	# Clear generated contents for controlled placement checks.
	park.features.clear()
	park.paths = [[Vector2(-44, 0), Vector2(44, 0)]]
	var kinds: Array[String] = ["bench", "tree", "lamp", "fountain", "gazebo", "playground", "garden", "pond"]
	var ids: Array[int] = []
	for i: int in range(kinds.size()):
		ids.append(park.add_feature(kinds[i], Vector2(-35 + i * 10, 20)))
		assert_fn.call(ids[-1] > 0, "Can add " + kinds[i])
	assert_fn.call(park.add_feature("unknown", Vector2(0, 30)) == -1, "Unknown feature refused")
	assert_fn.call(park.add_feature("bench", Vector2(0, 0)) == -1, "Cannot obstruct path")
	assert_fn.call(park.add_feature("bench", Vector2(44, 20)) == -1, "Cannot extend over boundary")
	assert_fn.call(park.add_feature("pond", Vector2(-35, 20)) == -1, "Cannot overlap bench")
	var id: int = ids[0]
	assert_fn.call(not park.move_feature(id, Vector2(100, 100)), "Invalid move leaves position unchanged")
	assert_fn.call(park.features[id]["position"] == Vector2(-35, 20), "Rejected move is atomic")
	assert_fn.call(park.move_feature(id, Vector2(-35, 30)), "Move to free space")
	assert_fn.call(park.upgrade_feature(id) and park.upgrade_feature(id) and not park.upgrade_feature(id), "Upgrade capped, all grades available")
	var restored: ParkArea = ParkArea.from_dict(bytes_to_var(var_to_bytes(park.to_dict())))
	assert_fn.call(restored.to_dict() == park.to_dict(), "Snapshot round trip preserves IDs, geometry and grades")
	assert_fn.call(restored.remove_feature(id) and not restored.remove_feature(id), "Remove once")
	assert_fn.call(park.features.has(id), "Restored snapshot does not alias original")
	assert_fn.call(restored.add_feature("bench", Vector2(-35, 30)) > ids[-1], "New IDs never reuse removed IDs")
	assert_fn.call(ParkArea.from_dict({}) == null, "Absent area in old saves is safe")
