class_name TestGooseGoals
extends RefCounted
## Tests for sim/goals.gd: title, met, open_goals, step_month.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var goals: CityGoals = world.goals

	# title: people goal returns non-empty string
	var t1: String = goals.title("people")
	assert_fn.call(t1 != "", "Goals: title for people is non-empty")

	# title: jobs goal returns non-empty string
	var t2: String = goals.title("jobs")
	assert_fn.call(t2 != "", "Goals: title for jobs is non-empty")

	# title: clean goal returns non-empty string
	var t3: String = goals.title("clean")
	assert_fn.call(t3 != "", "Goals: title for clean is non-empty")

	# title: unknown kind returns the kind itself
	var t4: String = goals.title("bogus")
	assert_fn.call(t4 == "bogus", "Goals: title for unknown kind returns the kind")

	# open_goals: returns an Array
	var open: Array[String] = goals.open_goals(world)
	assert_fn.call(open is Array, "Goals: open_goals returns an Array")

	# open_goals: returns at most 3 goals
	assert_fn.call(open.size() <= 3, "Goals: open_goals returns at most 3 goals")

	# met: people goal not met on fresh world (pop below target)
	if open.has("people"):
		assert_fn.call(goals.met(world, "people") == false, "Goals: met(people) false on fresh world")

	# met: returns a bool for any open goal
	if open.size() > 0:
		var m: bool = goals.met(world, open[0])
		assert_fn.call(m is bool, "Goals: met returns a bool")

	# step_month: on fresh world with low pop, does nothing and sets no title
	goals.step_month(world)
	assert_fn.call(goals.last_title == "", "Goals: step_month with low pop sets no last_title")

