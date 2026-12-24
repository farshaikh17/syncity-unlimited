class_name TestTreeModels
extends RefCounted
## Trees must look healthy, tell the shader which parts are leaves, and stay cheap enough for a laptop.


static func run(assert_fn: Callable) -> void:
	print("--- TestTreeModels ---")
	for sp: int in range(NatureView.SPECIES_COUNT):
		var leaf: Color = TreeModels.SPECIES_COLOR[sp]
		assert_fn.call(leaf.g > leaf.r * 1.1 and leaf.g > leaf.b * 1.3, "Tree kind %d has green leaves" % sp)
		assert_fn.call((leaf.a < 0.75) == NatureView.CONE_SPECIES.has(sp), "Only needle trees keep their colour in autumn (kind %d)" % sp)
		var close: ArrayMesh = TreeModels.species(sp)
		var mid: ArrayMesh = TreeModels.species(sp, true)
		if close == null or mid == null:
			assert_fn.call(false, "Tree kind %d loads both meshes" % sp)
			continue
		var close_bounds: AABB = close.get_aabb()
		var mid_bounds: AABB = mid.get_aabb()
		assert_fn.call(absf(close_bounds.position.y) < 0.01 and absf(mid_bounds.position.y) < 0.01,
			"Tree kind %d is rooted at ground at both distances" % sp)
		assert_fn.call(absf(close_bounds.size.y - mid_bounds.size.y) < 0.65,
			"Tree kind %d retains its height when switching detail" % sp)
		_test_tree_surface(close, leaf.a, 1050, "%d close" % sp, assert_fn)
		_test_tree_surface(mid, leaf.a, 140, "%d mid" % sp, assert_fn)
	assert_fn.call(_all_kind(TreeModels.rock(), 0.0) and _all_kind(TreeModels.tuft(), 0.0), "Stones and grass never lose their leaves")
	_test_natural_palette_and_variation(assert_fn)


static func _test_tree_surface(mesh: ArrayMesh, leaf_kind: float, budget: int, label: String, assert_fn: Callable) -> void:
	var arrays: Array = mesh.surface_get_arrays(0)
	var tints: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var coordinates: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var has_bark: bool = false
	var has_leaves: bool = false
	var atlas_ok: bool = true
	for i: int in range(tints.size()):
		if tints[i].a < 0.02:
			has_bark = true
		else:
			has_leaves = true
			atlas_ok = atlas_ok and absf(tints[i].a - leaf_kind) < 0.02 and coordinates[i].x > 0.0
	assert_fn.call(has_bark and has_leaves and atlas_ok, "Tree %s has bark and mapped, season-aware leaves" % label)
	assert_fn.call(not indices.is_empty() and indices.size() / 3 <= budget,
		"Tree %s uses %d indexed triangles within %d" % [label, indices.size() / 3, budget])


static func _all_kind(mesh: ArrayMesh, alpha: float) -> bool:
	for c: Color in (mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray):
		if absf(c.a - alpha) > 0.02:
			return false
	return true

static func _test_natural_palette_and_variation(assert_fn: Callable) -> void:
	var muted: bool = true
	for leaf: Color in TreeModels.SPECIES_COLOR:
		muted = muted and leaf.r >= 0.18 and leaf.r <= 0.36 and leaf.g >= 0.25 and leaf.g <= 0.44 and leaf.b >= 0.14 and leaf.b <= 0.22
	assert_fn.call(muted, "Forest: species have subdued dark-green palettes")
	var bark_is_brown: bool = true
	var bark_vertices: int = 0
	for c: Color in (TreeModels.simple_crown(5.6, 2.7).surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray):
		if c.a < 0.1:
			bark_vertices += 1
			bark_is_brown = bark_is_brown and c.r > c.g and c.g > c.b
	assert_fn.call(bark_vertices > 0 and bark_is_brown, "Forest: mid-distance crown has brown bark rather than a magenta trunk")
	var world: SimWorld = SimWorld.new(7, 32, 32)
	var nature: NatureView = NatureView.new()
	nature.sim_world = world
	var a: Transform3D = nature._make_tree_entry(10, 10, 0, 1, 1.0, 0.0)["xform"]
	var b: Transform3D = nature._make_tree_entry(10, 10, 0, 1, 1.0, PI)["xform"]
	var a_scale: Vector3 = a.basis.get_scale()
	var b_scale: Vector3 = b.basis.get_scale()
	assert_fn.call(absf(a_scale.x / a_scale.y - b_scale.x / b_scale.y) > 0.05 and a.origin == b.origin, "Forest: shape varies independently of tree location and size tier")
	nature.free()
	var map: MapView = MapView.new()
	map.build(world.terrain)
	var grass: Variant = map.get_terrain_material().get_shader_parameter("col_grass_lush")
	var shallow: Variant = map.get_water_material().get_shader_parameter("shallow_col")
	var deep: Variant = map.get_water_material().get_shader_parameter("deep_col")
	assert_fn.call(grass is Color and shallow is Color and deep is Color and grass.g < 0.45 and shallow.g < 0.40 and deep.g < shallow.g and deep.b < shallow.b, "Landscape: actual terrain and water materials use muted grass and darker deep water")
	map.free()
