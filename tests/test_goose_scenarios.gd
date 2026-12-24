class_name TestGooseScenarios extends RefCounted
## Tests for sim/scenarios.gd: load_all, find, compare, begin, months_left, goal_progress, step_month.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# load_all returns the scenarios from data/scenarios.json.
	var all: Array[Dictionary] = ScenarioSystem.load_all()
	assert_fn.call(all.size() > 0, "ScenarioSystem: load_all returns scenarios")

	# find returns a scenario for a known id.
	var first: Dictionary = ScenarioSystem.find("first_steps", all)
	assert_fn.call(not first.is_empty() and str(first["id"]) == "first_steps", "ScenarioSystem: find('first_steps') returns the scenario")

	# find returns an empty dictionary for an unknown id (refused).
	var missing: Dictionary = ScenarioSystem.find("does_not_exist", all)
	assert_fn.call(missing.is_empty(), "ScenarioSystem: find('does_not_exist') returns empty")

	# compare works for >=.
	assert_fn.call(ScenarioSystem.compare(10.0, ">=", 5.0), "ScenarioSystem: compare(10, '>=', 5) is true")
	assert_fn.call(not ScenarioSystem.compare(3.0, ">=", 5.0), "ScenarioSystem: compare(3, '>=', 5) is false")

	# compare works for <=.
	assert_fn.call(ScenarioSystem.compare(3.0, "<=", 5.0), "ScenarioSystem: compare(3, '<=', 5) is true")
	assert_fn.call(not ScenarioSystem.compare(10.0, "<=", 5.0), "ScenarioSystem: compare(10, '<=', 5) is false")

	# compare works for ==.
	assert_fn.call(ScenarioSystem.compare(5.0, "==", 5.0), "ScenarioSystem: compare(5, '==', 5) is true")
	assert_fn.call(not ScenarioSystem.compare(5.0, "==", 6.0), "ScenarioSystem: compare(5, '==', 6) is false")

	# compare works for >.
	assert_fn.call(ScenarioSystem.compare(10.0, ">", 5.0), "ScenarioSystem: compare(10, '>', 5) is true")
	assert_fn.call(not ScenarioSystem.compare(5.0, ">", 5.0), "ScenarioSystem: compare(5, '>', 5) is false")

	# compare works for <.
	assert_fn.call(ScenarioSystem.compare(3.0, "<", 5.0), "ScenarioSystem: compare(3, '<', 5) is true")
	assert_fn.call(not ScenarioSystem.compare(5.0, "<", 5.0), "ScenarioSystem: compare(5, '<', 5) is false")

	# compare returns false for an unknown operator.
	assert_fn.call(not ScenarioSystem.compare(5.0, "bogus", 5.0), "ScenarioSystem: compare with unknown op returns false")

	# begin sets active_id and status (instance methods on ScenarioSystem instance).
	var ss: ScenarioSystem = ScenarioSystem.new()
	ss.begin(world, first)
	assert_fn.call(ss.active_id == "first_steps", "ScenarioSystem: begin sets active_id")
	assert_fn.call(ss.status == "playing", "ScenarioSystem: begin sets status to playing")

	# months_left returns the time limit minus months passed (no months passed yet).
	var left: int = ss.months_left(world)
	assert_fn.call(left == int(first["time_limit_months"]), "ScenarioSystem: months_left returns full limit at start")

	# goal_progress returns one entry per goal with done flags.
	var prog: Array[Dictionary] = ss.goal_progress(world)
	assert_fn.call(prog.size() == (first["goals"] as Array).size(), "ScenarioSystem: goal_progress returns one entry per goal")
	assert_fn.call(prog[0].has("label") and prog[0].has("value") and prog[0].has("target") and prog[0].has("done"), "ScenarioSystem: goal entry has label/value/target/done")

	# step_month on a fresh world with unmet goals does not crash and keeps playing.
	ss.step_month(world)
	assert_fn.call(ss.status == "playing", "ScenarioSystem: step_month keeps playing when goals unmet")

	# step_month when not playing does nothing.
	ss.status = ""
	ss.step_month(world)
	assert_fn.call(ss.status == "", "ScenarioSystem: step_month does nothing when not playing")

