class_name TestTreeModels
extends RefCounted
## Trees must look healthy, tell the shader which parts are leaves, and stay cheap enough for a laptop.


static func run(assert_fn: Callable) -> void:
	print("--- TestTreeModels ---")
	for sp: int in range(NatureView.SPECIES_COUNT):
		var leaf: Color = TreeModels.SPECIES_COLOR[sp]
		assert_fn.call(leaf.g > leaf.r * 1.1 and leaf.g > leaf.b * 1.3, "Tree kind %d has green leaves" % sp)
		assert_fn.call((leaf.a < 0.75) == NatureView.CONE_SPECIES.has(sp), "Only needle trees keep their colour in autumn (kind %d)" % sp)
		var arrays: Array = TreeModels.species(sp).surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] as PackedColorArray
		var bark: int = 0
		for c: Color in colors:
			if c.a < 0.1:
				bark += 1
		assert_fn.call(bark > 0 and bark < colors.size() / 2, "Tree kind %d has a trunk and mostly leaves" % sp)
		assert_fn.call(colors.size() / 3 <= 2500, "Tree kind %d close mesh is at most 2500 triangles (%d)" % [sp, colors.size() / 3])
	var street_tris: int = (TreeModels.street_tree().surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray).size() / 3
	assert_fn.call(street_tris <= 2500, "Street tree close mesh is at most 2500 triangles (%d)" % street_tris)
	for mid_mesh: ArrayMesh in [TreeModels.simple_crown(5.6, 2.7), TreeModels.simple_cone(6.8, 2.1), TreeModels.simple_street_tree()]:
		var mid_tris: int = (mid_mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray).size() / 3
		assert_fn.call(mid_tris <= 140, "Mid-distance tree mesh is at most 140 triangles (%d)" % mid_tris)
	assert_fn.call(_all_kind(TreeModels.rock(), 0.0) and _all_kind(TreeModels.tuft(), 0.0), "Stones and grass never lose their leaves")
	_test_natural_palette_and_variation(assert_fn)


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
