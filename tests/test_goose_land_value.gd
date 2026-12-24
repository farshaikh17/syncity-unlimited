class_name TestGooseLandValue extends RefCounted
## Tests for sim/land_value.gd: build_water_bonus_layer, step_month, step_base_rows, build_diffused_coarse, diffuse, apply_coarse_rows.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var terrain: TerrainMap = world.terrain

	# build_water_bonus_layer returns a GridLayer with the terrain dimensions.
	var layer: GridLayer = LandValueSystem.build_water_bonus_layer(terrain)
	assert_fn.call(layer is GridLayer, "LandValueSystem: build_water_bonus_layer returns a GridLayer")
	assert_fn.call(layer.width == terrain.width and layer.height == terrain.height, "LandValueSystem: layer matches terrain size")

	# A fresh 32x32 world generated from seed 42: check whether any water tiles exist and the layer is not all-zero unless no water.
	var any_water: bool = false
	var zero_count: int = 0
	var floats: PackedFloat32Array = layer.raw_floats()
	for i: int in range(floats.size()):
		if floats[i] != 0.0:
			zero_count += 1
	for y: int in range(terrain.height):
		for x: int in range(terrain.width):
			if terrain.is_water_tile(x, y):
				any_water = true
	assert_fn.call(any_water or zero_count == 0, "LandValueSystem: no water tiles means all-zero bonus layer")
	assert_fn.call(not any_water or zero_count > 0, "LandValueSystem: water tiles produce non-zero bonus values")

	# Water tiles themselves receive the bonus.
	if any_water:
		var water_tile_bonus: bool = false
		for y: int in range(terrain.height):
			for x: int in range(terrain.width):
				if terrain.is_water_tile(x, y) and floats[y * terrain.width + x] > 0.0:
					water_tile_bonus = true
		assert_fn.call(water_tile_bonus, "LandValueSystem: water tiles get the bonus value")

	# Custom bonus value is applied.
	var layer2: GridLayer = LandValueSystem.build_water_bonus_layer(terrain, 100.0, 4)
	var floats2: PackedFloat32Array = layer2.raw_floats()
	var custom_bonus: bool = false
	if any_water:
		for y: int in range(terrain.height):
			for x: int in range(terrain.width):
				if terrain.is_water_tile(x, y) and floats2[y * terrain.width + x] >= 100.0:
					custom_bonus = true
	assert_fn.call(not any_water or custom_bonus, "LandValueSystem: custom bonus value is applied to water tiles")

	# Radius limits spread: tiles far from water stay at zero (when water exists).
	if any_water:
		var far_zero: bool = false
		for y: int in range(terrain.height):
			for x: int in range(terrain.width):
				if not terrain.is_water_tile(x, y) and floats[y * terrain.width + x] == 0.0:
					far_zero = true
		assert_fn.call(far_zero, "LandValueSystem: tiles outside radius stay at zero")

	# step_month runs without crashing on a fresh world.
	LandValueSystem.step_month(world)
	assert_fn.call(true, "LandValueSystem: step_month runs without crashing")

	# step_base_rows runs without crashing for a row range.
	LandValueSystem.step_base_rows(world, 0, 16)
	assert_fn.call(true, "LandValueSystem: step_base_rows runs without crashing")

	# build_diffused_coarse returns a GridLayer.
	var coarse: GridLayer = LandValueSystem.build_diffused_coarse(world)
	assert_fn.call(coarse is GridLayer, "LandValueSystem: build_diffused_coarse returns a GridLayer")

	# diffuse runs without crashing on the coarse layer.
	LandValueSystem.diffuse(coarse)
	assert_fn.call(true, "LandValueSystem: diffuse runs without crashing")

	# apply_coarse_rows runs without crashing.
	LandValueSystem.apply_coarse_rows(world, coarse, 0, 16)
	assert_fn.call(true, "LandValueSystem: apply_coarse_rows runs without crashing")

