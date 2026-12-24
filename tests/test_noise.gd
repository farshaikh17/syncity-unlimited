class_name TestNoise
extends RefCounted
## Tests for sim/noise_pollution.gd: step_month, begin_step, add_sources, add_traffic_rows, diffuse_and_quiet.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# step_month runs without crashing on a fresh world.
	NoiseSystem.step_month(world)
	assert_fn.call(true, "Noise: step_month runs without crashing")

	# noise_layer is a GridLayer matching the world.
	assert_fn.call(world.noise_layer is GridLayer, "Noise: noise_layer is a GridLayer")
	assert_fn.call(world.noise_layer.width == world.width and world.noise_layer.height == world.height, "Noise: noise_layer matches world size")

	# A fresh world with no industry or traffic stays quiet.
	var floats: PackedFloat32Array = world.noise_layer.raw_floats()
	var all_quiet: bool = true
	for i: int in range(floats.size()):
		if floats[i] > 0.0:
			all_quiet = false
			break
	assert_fn.call(all_quiet, "Noise: a fresh world is quiet")

	# Values stay in range.
	var in_range: bool = true
	for i: int in range(floats.size()):
		if floats[i] < 0.0 or floats[i] > 255.0:
			in_range = false
			break
	assert_fn.call(in_range, "Noise: values stay in 0..255")

	# An industrial building adds noise near it.
	var ind_world: SimWorld = SimWorld.new(42, 32, 32)
	ind_world.buildings[1] = {
		"id": 1,
		"zone_cat": Zones.Category.INDUSTRIAL,
		"abandoned": false,
		"origin": Vector2i(8, 8),
	}
	NoiseSystem.step_month(ind_world)
	var ind_floats: PackedFloat32Array = ind_world.noise_layer.raw_floats()
	var noisy: bool = false
	for i: int in range(ind_floats.size()):
		if ind_floats[i] > 0.0:
			noisy = true
			break
	assert_fn.call(noisy, "Noise: industry adds noise near it")

	# The tile at the industry origin is louder than in a fresh world.
	var at_origin: float = ind_world.noise_layer.get_value(8, 8)
	assert_fn.call(at_origin > 0.0, "Noise: the industry tile is louder than quiet")

	# begin_step returns a coarse GridLayer.
	var coarse: GridLayer = NoiseSystem.begin_step(ind_world)
	assert_fn.call(coarse is GridLayer, "Noise: begin_step returns a GridLayer")
	assert_fn.call(coarse.width == 8 and coarse.height == 8, "Noise: the coarse layer is the world four times smaller")

	# Traffic adds noise beside a busy road (written to the coarse layer, then copied to the full layer).
	var traf_world: SimWorld = SimWorld.new(42, 32, 32)
	traf_world.command_bus.place_road(Vector2i(8, 10), Vector2i(12, 10), "street")
	var traf: PackedFloat32Array = traf_world.traffic_layer.raw_floats()
	traf[10 * 32 + 10] = 200.0
	var traf_coarse: GridLayer = traf_world.noise_layer.downsample_mean(4)
	NoiseSystem.add_traffic_rows(traf_world, traf_coarse, 0, 32)
	traf_world.noise_layer.copy_from_coarse(traf_coarse, 4)
	var traf_floats: PackedFloat32Array = traf_world.noise_layer.raw_floats()
	var traffic_noisy: bool = false
	for i: int in range(traf_floats.size()):
		if traf_floats[i] > 0.0:
			traffic_noisy = true
			break
	assert_fn.call(traffic_noisy, "Noise: busy road traffic adds noise")
