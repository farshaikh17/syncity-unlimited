extends RefCounted
## The TV and film studio: it is on the books, and its three model files load and fit its 4 by 4 plot.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new()
	var def: Dictionary = w.services.get_def("tv_studio")
	assert_fn.call(str(def.get("category", "")) == "landmark", "the studio is a landmark that can be built")
	var plot: float = float((def.get("size", [0, 0]) as Array)[0]) * w.terrain.tile_size
	for level: String in ["near", "mid", "far"]:
		var mesh: ArrayMesh = OwnerModels.landmark_mesh("landmarks/tv_film_studio_%s.glb" % level)
		assert_fn.call(mesh != null, "the %s model loads" % level)
		if mesh != null:
			var box: AABB = mesh.get_aabb()
			assert_fn.call(box.size.x <= plot + 0.1 and box.size.z <= plot + 0.1, "the %s model fits the plot" % level)
			assert_fn.call(absf(box.position.y) < 0.1, "the %s model stands on the ground" % level)
