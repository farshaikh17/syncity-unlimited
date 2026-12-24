class_name TestGooseDesirability
extends RefCounted
## Tests for sim/desirability.gd: step_month.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# step_month on an empty world runs without error and keeps all three layers in range.
	DesirabilitySystem.step_month(world)
	var dr: PackedFloat32Array = world.desirability_r_layer.raw_floats()
	var dc: PackedFloat32Array = world.desirability_c_layer.raw_floats()
	var di: PackedFloat32Array = world.desirability_i_layer.raw_floats()
	var max_r: float = 0.0
	var max_c: float = 0.0
	var max_i: float = 0.0
	var min_r: float = 255.0
	var min_c: float = 255.0
	var min_i: float = 255.0
	for i in range(dr.size()):
		max_r = maxf(max_r, dr[i])
		max_c = maxf(max_c, dc[i])
		max_i = maxf(max_i, di[i])
		min_r = minf(min_r, dr[i])
		min_c = minf(min_c, dc[i])
		min_i = minf(min_i, di[i])
	assert_fn.call(min_r >= 0.0 and max_r <= 255.0, "Desirability: step_month keeps residential desirability in 0..255")
	assert_fn.call(min_c >= 0.0 and max_c <= 255.0, "Desirability: step_month keeps commercial desirability in 0..255")
	assert_fn.call(min_i >= 0.0 and max_i <= 255.0, "Desirability: step_month keeps industrial desirability in 0..255")

	# step_month on a different seed world also keeps values in range.
	var world2: SimWorld = SimWorld.new(77, 16, 16)
	DesirabilitySystem.step_month(world2)
	var dr2: PackedFloat32Array = world2.desirability_r_layer.raw_floats()
	var max_r2: float = 0.0
	var min_r2: float = 255.0
	for i in range(dr2.size()):
		max_r2 = maxf(max_r2, dr2[i])
		min_r2 = minf(min_r2, dr2[i])
	assert_fn.call(min_r2 >= 0.0 and max_r2 <= 255.0, "Desirability: step_month on different seed stays in 0..255")
