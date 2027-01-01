extends RefCounted
## A moving version of a model (<id>_anim) is what the game draws for <id>, and its pieces move.


static func run(assert_true: Callable) -> void:
	var id: String = "farm_barn_01"
	var files: Dictionary = OwnerModels.building_files(id)
	assert_true.call(str(files.get("near", "")).ends_with(id + "_anim_near.glb"), "the moving version of a design is the one drawn")
	var detail: Dictionary = OwnerModels.building_detail(id)
	assert_true.call(detail.has("motion"), "its moving pieces are found")
	if not detail.has("motion"):
		return
	var motion: Dictionary = detail["motion"] as Dictionary
	var parts: Array = motion["parts"] as Array
	assert_true.call(not parts.is_empty(), "it has at least one moving piece")
	var moves: bool = false
	for part_v: Variant in parts:
		var frames: Array = (part_v as Dictionary)["frames"] as Array
		for f: Variant in frames:
			moves = moves or not (f as Transform3D).is_equal_approx(frames[0] as Transform3D)
	assert_true.call(moves, "the pieces are not in the same place in every frame")
	var still: int = OwnerModels.triangle_count(motion["still"] as Mesh)
	for part_v: Variant in parts:
		still += OwnerModels.triangle_count((part_v as Dictionary)["mesh"] as Mesh)
	assert_true.call(still == int(detail["near_tris"]) or absi(still - int(detail["near_tris"])) < 100, "the still body and the pieces make up the whole model")
	var node: MovingParts = MovingParts.new()
	node.setup(motion, "test_moving", true)
	var where: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D(Basis.IDENTITY, Vector3(40, 0, 0))]
	node.set_buildings(where, PackedColorArray([Color.WHITE, Color.WHITE]))
	assert_true.call(node.meshes().size() == parts.size() and node.meshes()[0].multimesh.visible_instance_count == 2, "one group per moving piece, one copy per building")
	node.free()
