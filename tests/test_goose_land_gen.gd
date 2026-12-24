class_name TestGooseLandGen extends RefCounted
## Tests for sim/land_gen.gd: type_for_seed, apply, buildable_share, height.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# 1. type_for_seed() returns a real land type.
	assert_fn.call(LandGen.TYPES.has(LandGen.type_for_seed(42)), "Land Gen: type_for_seed() returns a real type")

	# 2. A fresh city has no land_gen applied yet.
	assert_fn.call(world.wide.land_gen.is_empty(), "Land Gen: fresh world has no land_gen")

	# 3. apply() records the chosen type.
	LandGen.apply(world, "plains")
	assert_fn.call(world.wide.land_gen["type"] == "plains", "Land Gen: apply() records plains")

	# 4. apply() records the world's seed and size.
	assert_fn.call(world.wide.land_gen["seed"] == 42, "Land Gen: apply() records the seed")
	assert_fn.call(world.wide.land_gen["size"] == Vector2i(32, 32), "Land Gen: apply() records the size")

	# 5. apply() actually reshapes the terrain (heights are not all flat).
	var first: float = world.terrain.heights[0]
	var flat: bool = true
	for h: float in world.terrain.heights:
		if h != first:
			flat = false
			break
	assert_fn.call(not flat, "Land Gen: apply() reshapes the terrain")

	# 6. buildable_share() stays in [0, 1].
	var share: float = LandGen.buildable_share(world.terrain, 4)
	assert_fn.call(share >= 0.0 and share <= 1.0, "Land Gen: buildable_share() is in [0, 1]")

	# 7. A new instance keeps its type and size, and height() returns a sane value.
	var lg: LandGen = LandGen.new(42, "plains", Vector2i(32, 32))
	assert_fn.call(lg.type == "plains" and lg.size == Vector2i(32, 32), "Land Gen: new instance keeps type and size")
	assert_fn.call(lg.height(0, 0) > -1000.0 and lg.height(0, 0) < 1000.0, "Land Gen: height() returns a sane corner height")

	# 8. Height varies across the map (real landscape, not a flat plane).
	assert_fn.call(abs(lg.height(0, 0) - lg.height(31, 31)) > 0.001, "Land Gen: height() varies across the map")

