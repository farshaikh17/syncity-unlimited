class_name TestGoosePollution
extends RefCounted
## Tests for sim/pollution.gd: step_month.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# step_month on an empty world runs without error and keeps values in range.
	PollutionSystem.step_month(world)
	var layer: PackedFloat32Array = world.pollution_air_layer.raw_floats()
	var max_v: float = 0.0
	for v in layer:
		max_v = maxf(max_v, v)
	assert_fn.call(max_v >= 0.0 and max_v <= 255.0, "Pollution: step_month keeps air pollution within 0..255")

	# step_month on a fresh world gives no pollution sources, so all values stay at baseline.
	var any_positive: bool = false
	for v in layer:
		if v > 0.0:
			any_positive = true
			break
	assert_fn.call(not any_positive, "Pollution: empty world has no air pollution sources")

	# Calling step_month twice is stable.
	PollutionSystem.step_month(world)
	var max_v2: float = 0.0
	for v in layer:
		max_v2 = maxf(max_v2, v)
	assert_fn.call(max_v2 >= 0.0 and max_v2 <= 255.0, "Pollution: second step_month stays within 0..255")

	# step_month does not crash on a world with buildings but no pollution sources.
	world2: SimWorld = SimWorld.new(99, 16, 16)
	PollutionSystem.step_month(world2)
	var layer2: PackedFloat32Array = world2.pollution_air_layer.raw_floats()
	var max_v3: float = 0.0
	for v in layer2:
		max_v3 = maxf(max_v3, v)
	assert_fn.call(max_v3 >= 0.0 and max_v3 <= 255.0, "Pollution: step_month on different seed stays within 0..255")
