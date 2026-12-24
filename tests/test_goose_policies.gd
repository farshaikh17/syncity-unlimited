class_name TestGoosePolicies
extends RefCounted
## Tests for sim/policies.gd: get_def, is_active, set_active, points, factor, monthly_cost, monthly_cost_of.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var policies: PolicySystem = world.policies

	# get_def returns a non-empty dictionary for a known policy id.
	var def: Dictionary = policies.get_def("neighbourhood_watch")
	assert_fn.call(not def.is_empty() and str(def.get("id")) == "neighbourhood_watch", "Policies: get_def('neighbourhood_watch') returns its definition")

	# get_def returns an empty dictionary for an unknown id.
	var missing: Dictionary = policies.get_def("does_not_exist")
	assert_fn.call(missing.is_empty(), "Policies: get_def('does_not_exist') returns empty")

	# is_active is false on a fresh world.
	assert_fn.call(not policies.is_active("neighbourhood_watch"), "Policies: neighbourhood_watch is not active on a fresh world")

	# set_active turns a policy on and returns true.
	assert_fn.call(policies.set_active("neighbourhood_watch", true), "Policies: set_active('neighbourhood_watch', true) returns true")
	assert_fn.call(policies.is_active("neighbourhood_watch"), "Policies: neighbourhood_watch is active after set_active(true)")

	# set_active on an already-active policy returns false (refused).
	assert_fn.call(not policies.set_active("neighbourhood_watch", true), "Policies: set_active('neighbourhood_watch', true) again returns false")

	# set_active on an unknown id returns false (refused).
	assert_fn.call(not policies.set_active("does_not_exist", true), "Policies: set_active('does_not_exist', true) returns false")

	# set_active turns a policy off and returns true.
	assert_fn.call(policies.set_active("neighbourhood_watch", false), "Policies: set_active('neighbourhood_watch', false) returns true")
	assert_fn.call(not policies.is_active("neighbourhood_watch"), "Policies: neighbourhood_watch is not active after set_active(false)")

	# points sums the effects of active policies.
	policies.set_active("neighbourhood_watch", true)
	assert_fn.call(is_equal_approx(policies.points("crime"), -0.12), "Policies: points('crime') is -0.12 with neighbourhood_watch active")

	# factor is maxf(0.1, 1.0 + points).
	assert_fn.call(is_equal_approx(policies.factor("crime"), 0.88), "Policies: factor('crime') is 0.88 with neighbourhood_watch active")
	assert_fn.call(is_equal_approx(policies.factor("nonexistent_effect"), 1.0), "Policies: factor('nonexistent_effect') is 1.0 with no effect")

	# monthly_cost_of computes the cost for a policy and a population.
	var cost: int = PolicySystem.monthly_cost_of(def, 1000)
	assert_fn.call(cost == 120, "Policies: monthly_cost_of(neighbourhood_watch, 1000) is 120")

	# monthly_cost sums the cost of all active policies.
	policies.set_active("speed_cameras", true)
	var total: int = policies.monthly_cost(1000)
	# neighbourhood_watch: 30 * 1 * 4 = 120; speed_cameras: -25 * 1 * 4 = -100; total = 20
	assert_fn.call(total == 20, "Policies: monthly_cost(1000) with two active policies is 20")

	# Clean up: deactivate everything tested.
	policies.set_active("neighbourhood_watch", false)
	policies.set_active("speed_cameras", false)

