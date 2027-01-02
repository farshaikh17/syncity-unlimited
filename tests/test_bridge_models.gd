extends RefCounted
## Every bridge type has approved model parts that exist, and every road class has a default look (data/bridge_models.json).


static func run(assert_fn: Callable) -> void:
	var missing: Array[String] = []
	for id: String in BridgeTypes.TYPES.keys():
		var info: Dictionary = BridgeModels.parts_for(id)
		if info.is_empty():
			missing.append("%s has no model" % id)
			continue
		for part: String in ["end", "span", "pier"]:
			var path: String = "%s%s/%s_%s_near.glb" % [BridgeModels.ROOT, info["folder"], info["prefix"], part]
			if not ResourceLoader.exists(path):
				missing.append(path.get_file())
	assert_fn.call(missing.is_empty(), "every bridge type has its end, span and pier models" + ("" if missing.is_empty() else ": " + ", ".join(missing)))
	for road: String in ["street", "road", "avenue", "boulevard", "grand_boulevard", "highway", "expressway"]:
		assert_fn.call(BridgeTypes.valid(BridgeModels.look_of("beam", road, false)), "%s has a default bridge look" % road)
	assert_fn.call(BridgeModels.look_of("cable", "road", false) == "cable", "a chosen type is kept")
	assert_fn.call(BridgeTypes.valid(BridgeModels.look_of("beam", "road", true)), "a railway bridge has its own default look")
	var parts: Dictionary = BridgeModels.bridge_parts("beam", "near")
	assert_fn.call(parts.has("span") and (parts["span"] as ArrayMesh).get_surface_count() > 0, "the default bridge's span model loads")


	# A flattened imported helper must not poison an otherwise valid bridge mesh.
	var scene_root: Node3D = Node3D.new()
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.mesh = BoxMesh.new()
	piece.scale = Vector3(0.0, 1.0, 1.0)
	scene_root.add_child(piece)
	piece.owner = scene_root
	var packed: PackedScene = PackedScene.new()
	var path: String = "user://bridge_singular_test.tscn"
	var saved: bool = packed.pack(scene_root) == OK and ResourceSaver.save(packed, path) == OK
	scene_root.free()
	assert_fn.call(saved, "Bridge normal regression: flattened mesh scene saved")
	if saved:
		var flattened: ArrayMesh = BridgeModels._load_raw_mesh(path)
		var finite: bool = flattened != null and flattened.get_surface_count() > 0
		if finite:
			for norm: Vector3 in flattened.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]:
				finite = finite and norm.is_finite()
		assert_fn.call(finite, "Bridge normal regression: singular transform keeps finite normals")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
