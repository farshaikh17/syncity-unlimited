class_name TestGooseDesirability
extends RefCounted
## Tests for sim/desirability.gd: step_month.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# step_month runs without crashing on a fresh world.
	DesirabilitySystem.step_month(world)
	assert_fn.call(true, "Desirability: step_month runs without crashing")

	# All desirability values are in the valid [0, 255] range.
	var dr: PackedFloat32Array = world.desirability_r_layer.raw_floats()
	var dc: PackedFloat32Array = world.desirability_c_layer.raw_floats()
	var di: PackedFloat32Array = world.desirability_i_layer.raw_floats()
	var all_in_range: bool = true
	for i: int in range(dr.size()):
		if dr[i] < 0.0 or dr[i] > 255.0 or dc[i] < 0.0 or dc[i] > 255.0 or di[i] < 0.0 or di[i] > 255.0:
			all_in_range = false
	assert_fn.call(all_in_range, "Desirability: all R/C/I values are in [0, 255]")

	# R, C, and I desirability differ from each other (different formulas).
	var differ: bool = false
	for i: int in range(dr.size()):
		if dr[i] != dc[i] or dr[i] != di[i] or dc[i] != di[i]:
			differ = true
			break
	assert_fn.call(differ, "Desirability: R, C and I layers use different formulas")

	# step_rows works for a partial row range.
	DesirabilitySystem.step_rows(world, 0, 16)
	assert_fn.call(true, "Desirability: step_rows runs without crashing for rows 0-16")

	# High pollution lowers residential desirability.
	var poll: PackedFloat32Array = world.pollution_air_layer.raw_floats()
	for i: int in range(poll.size()):
		poll[i] = 100.0
	var dr_before: float = dr[0]
	DesirabilitySystem.step_month(world)
	dr = world.desirability_r_layer.raw_floats()
	assert_fn.call(dr[0] < dr_before, "Desirability: high pollution lowers residential desirability (%f -> %f)" % [dr_before, dr[0]])

	# High park value raises residential desirability.
	var park: PackedFloat32Array = world.park_layer.raw_floats()
	for i: int in range(park.size()):
		park[i] = 100.0
	var dr_before2: float = dr[0]
	DesirabilitySystem.step_month(world)
	dr = world.desirability_r_layer.raw_floats()
	assert_fn.call(dr[0] > dr_before2, "Desirability: high park value raises residential desirability (%f -> %f)" % [dr_before2, dr[0]])

