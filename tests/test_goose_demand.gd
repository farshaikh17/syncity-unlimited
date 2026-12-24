class_name TestGooseDemand extends RefCounted
## Tests for sim/demand.gd: KINDS_C, KINDS_I, pop_total, jobs_c, jobs_i, recompute(), set_tax_rate(), get_tax_rate(), get_kind_demand(), get_tier_demand().

static func run(assert_fn: Callable) -> void:
	var sim_dir = DirAccess.open("res://sim")
	if sim_dir != null:
		load("res://sim/noise_pollution.gd")
		for f in sim_dir.get_files():
			if f.ends_with(".gd") and f != "noise_pollution.gd" and f != "sim_world.gd":
				load("res://sim/" + f)
		load("res://sim/sim_world.gd")
		sim_dir = null

	var world: SimWorld = SimWorld.new(42, 32, 32)
	var dm: DemandModel = DemandModel.new()

	# 1. KINDS_C array has 2 entries
	assert_fn.call(DemandModel.KINDS_C.size() == 2, "Demand: KINDS_C has 2 entries")

	# 2. KINDS_C contains "shops"
	assert_fn.call(DemandModel.KINDS_C.has("shops"), "Demand: KINDS_C contains 'shops'")

	# 3. KINDS_C contains "offices"
	assert_fn.call(DemandModel.KINDS_C.has("offices"), "Demand: KINDS_C contains 'offices'")

	# 4. KINDS_I array has 4 entries
	assert_fn.call(DemandModel.KINDS_I.size() == 4, "Demand: KINDS_I has 4 entries")

	# 5. pop_total is an int
	assert_fn.call(dm.pop_total is int, "Demand: pop_total is an int")

	# 6. set_tax_rate() and get_tax_rate() are consistent
	dm.set_tax_rate(0, 1, 10.0)
	assert_fn.call(dm.get_tax_rate(0, 1) == 10.0, "Demand: get_tax_rate() matches set value")

	# 7. get_kind_demand() returns a float
	assert_fn.call(dm.get_kind_demand("shops") is float, "Demand: get_kind_demand() returns a float")

	# 8. get_tier_demand() returns a float
	assert_fn.call(dm.get_tier_demand(0, 0) is float, "Demand: get_tier_demand() returns a float")

