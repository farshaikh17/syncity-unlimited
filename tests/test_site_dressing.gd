class_name TestSiteDressing
extends RefCounted
## Fences and hedges stay inside their own lot, and every public or industrial building still has a model.


static func run(assert_fn: Callable) -> void:
	print("--- TestSiteDressing ---")
	var outside: Array[String] = []
	for id: String in SiteDressing.WORKS + SiteDressing.CIVIC:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		SiteDressing.dress(st, id, 24.0, 24.0)
		var box: AABB = st.commit().get_aabb()
		if box.size.x < 20.0 or box.position.x < -12.0 or box.end.x > 12.0 or box.position.z < -12.0 or box.end.z > 12.0:
			outside.append(id)
	assert_fn.call(outside.is_empty(), "Each lot edge goes round its own lot and no further (%s)" % str(outside))
	var far_plain: bool = true
	BuildingMeshOps.rough = true
	var rough: SurfaceTool = SurfaceTool.new()
	rough.begin(Mesh.PRIMITIVE_TRIANGLES)
	SiteDressing.dress(rough, "coal_plant", 16.0, 16.0)
	far_plain = rough.commit().get_surface_count() == 0
	BuildingMeshOps.rough = false
	assert_fn.call(far_plain, "The far models leave fences out")
