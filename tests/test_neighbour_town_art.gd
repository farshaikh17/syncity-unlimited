extends RefCounted
## A neighbouring city's recorded skyline should read as a varied town, not enormous dark boxes.

static func run(assert_fn: Callable) -> void:
	var view: MapView = MapView.new()
	view.terrain = TerrainMap.new(64, 64)
	var sky: PackedFloat32Array = PackedFloat32Array()
	sky.resize(RegionMap.SKYLINE_BINS)
	for i: int in range(sky.size()):
		sky[i] = 0.10 if i < 12 else 0.8
	view.set_neighbour_skylines([{"offset": Vector2i(64, 0), "size": Vector2i(256, 128), "skyline": sky}])
	var batches: Array[MultiMeshInstance3D] = []
	for child: Node in view.get_children():
		if child is MultiMeshInstance3D:
			batches.append(child as MultiMeshInstance3D)
		else:
			for mesh_node: Node in child.get_children():
				if mesh_node is MultiMeshInstance3D:
					batches.append(mesh_node as MultiMeshInstance3D)
	var total: int = 0
	var detailed: int = 0
	var proper_material: bool = true
	var capped: bool = true
	for batch: MultiMeshInstance3D in batches:
		var mm: MultiMesh = batch.multimesh
		total += mm.instance_count
		proper_material = proper_material and batch.material_override is ShaderMaterial and mm.use_custom_data
		var arrays: Array = mm.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if mm.mesh is ArrayMesh:
			detailed += 1
			capped = capped and vertices.size() / 3 <= 28
		capped = capped and mm.mesh.get_surface_count() == 1
	assert_fn.call(batches.size() == 2 and detailed == 2, "Neighbour towns use distinct roofed low-rise and stepped tall silhouettes")
	assert_fn.call(total == RegionMap.SKYLINE_BINS * 5 and capped, "Neighbour town preserves five figures per nonempty bin and at most 28 triangles per figure")
	assert_fn.call(proper_material, "Neighbour towns share a procedural facade material with per-instance dimensions")
	var detail: MeshInstance3D = view.get_node_or_null("NeighbourSkyline/StreetsAndTrees") as MeshInstance3D
	var triangles: int = 0
	if detail != null:
		triangles = (detail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	assert_fn.call(triangles > 0 and triangles + total * 28 < 30000, "Neighbour town includes one bounded street and tree surface")
	view.set_neighbour_skylines([])
	assert_fn.call(view._neighbour_skyline == null, "Clearing the recorded skyline removes the town")
	view.free()
