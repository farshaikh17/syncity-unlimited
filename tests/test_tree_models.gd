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
		assert_fn.call(colors.size() / 3 <= 140, "Tree kind %d is at most 140 triangles (%d)" % [sp, colors.size() / 3])
	assert_fn.call(_all_kind(TreeModels.rock(), 0.0) and _all_kind(TreeModels.tuft(), 0.0), "Stones and grass never lose their leaves")


static func _all_kind(mesh: ArrayMesh, alpha: float) -> bool:
	for c: Color in (mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray):
		if absf(c.a - alpha) > 0.02:
			return false
	return true
