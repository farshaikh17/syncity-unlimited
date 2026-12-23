extends RefCounted
## The near silhouette uses tapered limbs and a faceted head without raising the mesh budget.

static func run(assert_fn: Callable) -> void:
	for simple: bool in [false, true]:
		var mesh: ArrayMesh = VehicleModels.get_pedestrian_mesh(simple)
		var arrays: Array = mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var parts: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var bounds: AABB = mesh.get_aabb()
		var head_normals: Dictionary = {}
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var lower_leg_width: float = 0.0
		var upper_leg_width: float = 0.0
		var arm_vertices: int = 0
		for i: int in range(verts.size()):
			var p: Vector3 = verts[i]
			if is_equal_approx(parts[i].x, 1.0):
				head_normals[normals[i]] = true
			if is_equal_approx(parts[i].x, 2.0):
				if p.y < 0.1:
					lower_leg_width = maxf(lower_leg_width, absf(p.x))
				if p.y > 0.8:
					upper_leg_width = maxf(upper_leg_width, absf(p.x))
			if is_equal_approx(parts[i].x, 4.0) and not is_zero_approx(parts[i].y):
				arm_vertices += 1
		var label: String = "Far" if simple else "Near"
		assert_fn.call(mesh.get_surface_count() == 1 and verts.size() / 3 <= (36 if simple else 84), "%s pedestrian stays inside existing triangle and material budget (%d)" % [label, verts.size() / 3])
		assert_fn.call(is_zero_approx(bounds.position.y) and bounds.size.y >= 1.65 and bounds.size.y <= 1.80 and bounds.size.x <= 0.65, "%s silhouette fits believable human scale" % label)
		assert_fn.call(lower_leg_width < upper_leg_width, "%s trousers taper rather than straight boxes" % label)
		if not simple:
			assert_fn.call(head_normals.size() >= 8, "Near head has at least six side facets, not a cube")
			assert_fn.call(arm_vertices > 0, "Near arms carry independent material and swing information")
