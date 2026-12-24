class_name TestGooseNeighbourhoods extends RefCounted
## Tests for sim/neighbourhoods.gd: HAPPY, CONTENT, WHAT, HELP, PLACES, report.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# 1. HAPPY threshold is 70.
	assert_fn.call(Neighbourhoods.HAPPY == 70, "Neighbourhoods: HAPPY threshold is 70")

	# 2. CONTENT threshold is 45.
	assert_fn.call(Neighbourhoods.CONTENT == 45, "Neighbourhoods: CONTENT threshold is 45")

	# 3. WHAT lists 7 desirability factors.
	assert_fn.call(Neighbourhoods.WHAT.size() == 7, "Neighbourhoods: WHAT lists 7 factors")

	# 4. HELP lists 7 help messages, one per factor.
	assert_fn.call(Neighbourhoods.HELP.size() == 7, "Neighbourhoods: HELP lists 7 messages")

	# 5. PLACES lists 9 compass positions.
	assert_fn.call(Neighbourhoods.PLACES.size() == 9, "Neighbourhoods: PLACES lists 9 positions")

	# 6. report() returns an Array.
	var rep: Array[Dictionary] = Neighbourhoods.report(world)
	assert_fn.call(rep is Array, "Neighbourhoods: report() returns an Array")

	# 7. report() is empty on a fresh city with no homes.
	assert_fn.call(rep.size() == 0, "Neighbourhoods: report() empty on fresh city")

	# 8. Every WHAT factor name is a non-empty string.
	var all_named: bool = true
	for w: String in Neighbourhoods.WHAT:
		if w.is_empty():
			all_named = false
			break
	assert_fn.call(all_named, "Neighbourhoods: every WHAT factor has a name")
