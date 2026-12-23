class_name TestTransitModels
extends RefCounted
## Stops, stations and track are drawn, face upwards, and a station stays close to its own spot.


static func run(assert_fn: Callable) -> void:
	print("--- TestTransitModels ---")
	var empty: Array[String] = []
	var wide: Array[String] = []
	for mode: String in ["bus", "tram", "metro", "train", "ferry"]:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		TransitModels.stop(st, mode, Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, Color.RED)
		var mesh: ArrayMesh = st.commit()
		if mesh.get_surface_count() == 0:
			empty.append(mode)
			continue
		var box: AABB = mesh.get_aabb()
		if absf(box.position.x) > 9.0 or absf(box.end.x) > 9.0 or absf(box.position.z) > 9.0 or absf(box.end.z) > 9.0:
			wide.append(mode)
	assert_fn.call(empty.is_empty(), "Every kind of stop has a model (%s)" % str(empty))
	assert_fn.call(wide.is_empty(), "A stop stays on or next to its own tile (%s)" % str(wide))
	var track: SurfaceTool = SurfaceTool.new()
	track.begin(Mesh.PRIMITIVE_TRIANGLES)
	TransitModels.railway(track, PackedVector3Array([Vector3.ZERO, Vector3(8.0, 0.0, 0.0), Vector3(8.0, 0.0, 8.0)]))
	var points: PackedVector3Array = track.commit().surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var seen_from_above: int = 0
	for i: int in range(0, points.size(), 3):
		if (points[i + 1] - points[i]).cross(points[i + 2] - points[i]).y < 0.0:
			seen_from_above += 1
	assert_fn.call(seen_from_above == points.size() / 3, "The whole track can be seen from above")
