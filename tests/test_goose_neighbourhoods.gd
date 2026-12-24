class_name TestGooseNeighbourhoods
extends RefCounted
## Tests for sim/neighbourhoods.gd: HAPPY, CONTENT, WHAT, HELP, PLACES, report (V3-855).


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# 1. HAPPY threshold is 70.
	assert_fn.call(Neighbourhoods.HAPPY == 70, "Neighbourhoods: HAPPY threshold is 70")

	# 2. CONTENT threshold is 45.
	assert_fn.call(Neighbourhoods.CONTENT == 45, "Neighbourhoods: CONTENT threshold is 45")

	# 3. WHAT lists 8 desirability factors (including noise).
	assert_fn.call(Neighbourhoods.WHAT.size() == 8, "Neighbourhoods: WHAT lists 8 factors")

	# 4. HELP lists 8 help messages, one per factor.
	assert_fn.call(Neighbourhoods.HELP.size() == 8, "Neighbourhoods: HELP lists 8 messages")
	assert_fn.call(Neighbourhoods.WHAT.size() == Neighbourhoods.HELP.size(), "Neighbourhoods: WHAT and HELP have identical length")

	# 5. PLACES lists 9 compass positions.
	assert_fn.call(Neighbourhoods.PLACES.size() == 9, "Neighbourhoods: PLACES lists 9 positions")

	# 6. report() returns an Array.
	var rep: Array[Dictionary] = Neighbourhoods.report(world)
	assert_fn.call(rep is Array, "Neighbourhoods: report() returns an Array")

	# 7. report() is empty on a fresh city with no homes.
	assert_fn.call(rep.is_empty(), "Neighbourhoods: report() empty on fresh city")

	# 8. Every WHAT factor name is a non-empty string.
	var all_named: bool = true
	for w: String in Neighbourhoods.WHAT:
		if w.is_empty():
			all_named = false
			break
	assert_fn.call(all_named, "Neighbourhoods: every WHAT factor has a name")

	# 9. Every HELP advice is a non-empty string.
	var all_help: bool = true
	for h: String in Neighbourhoods.HELP:
		if h.is_empty():
			all_help = false
			break
	assert_fn.call(all_help, "Neighbourhoods: every HELP entry has advice")

	# 10. Town with homes reports neighbourhoods with people and scores.
	var town: SimWorld = TestMapGrowth._town()
	var town_rep: Array[Dictionary] = Neighbourhoods.report(town)
	assert_fn.call(not town_rep.is_empty(), "Neighbourhoods: town has neighbourhood reports")
	var total_people: int = 0
	var sorted: bool = true
	var last_score: int = -1
	for a: Dictionary in town_rep:
		total_people += int(a["people"])
		var score: int = int(a["score"])
		if score < last_score or score > 100 or score < 0:
			sorted = false
		last_score = score
		var word: String = str(a["word"])
		var expected_word: String = "happy" if score >= Neighbourhoods.HAPPY else ("content" if score >= Neighbourhoods.CONTENT else "unhappy")
		assert_fn.call(word == expected_word, "Neighbourhoods: word matches threshold for score %d (%s)" % [score, word])
	assert_fn.call(total_people > 0, "Neighbourhoods: total residents reported (%d)" % total_people)
	assert_fn.call(sorted, "Neighbourhoods: neighbourhoods sorted ascending by score")

	# 11. Painted district names override default compass names.
	var dist_id: int = town.wide.districts.create("Harbour View")
	town.wide.districts.paint(Rect2i(30, 61, 25, 4), dist_id)
	var has_district_name: bool = false
	for a: Dictionary in Neighbourhoods.report(town):
		if str(a["name"]) == "Harbour View":
			has_district_name = true
			break
	assert_fn.call(has_district_name, "Neighbourhoods: painted district appears by custom name")
