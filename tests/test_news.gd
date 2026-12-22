class_name TestNews
extends RefCounted
## The ticker needs at least 150 lines, filled-in numbers, honest conditions and no repeats within 40 lines.


static func run(assert_fn: Callable) -> void:
	assert_fn.call(NewsLines.LINES.size() >= 150, "The ticker has at least 150 lines (%d)" % NewsLines.LINES.size())
	var texts: Dictionary = {}
	var dupes: int = 0
	for line: Array in NewsLines.LINES:
		if texts.has(str(line[1])):
			dupes += 1
		texts[str(line[1])] = true
	assert_fn.call(dupes == 0, "No line is written twice")

	var w: SimWorld = ShowcaseBuilder.build_showcase_world()
	var tags: Dictionary = NewsEngine.tags_for(w, false)
	assert_fn.call(tags.has("city") and tags.has("day") and not tags.has("night") and not tags.has("empty"), "A big showcase city is tagged as a city, in daytime")
	var empty_tags: Dictionary = NewsEngine.tags_for(SimWorld.new(1), true)
	assert_fn.call(empty_tags.has("empty") and empty_tags.has("night") and not empty_tags.has("city"), "Empty land at night is tagged as such")
	w.funds = -100
	assert_fn.call(NewsEngine.tags_for(w, false).has("broke"), "Debt is reported as 'broke'")

	var engine: NewsEngine = NewsEngine.new(11)
	var recent: Array[String] = []
	var repeats: int = 0
	var unfilled: int = 0
	for i: int in range(200):
		var text: String = engine.next_line(w, false)
		if recent.has(text):
			repeats += 1
		recent.append(text)
		if recent.size() > NewsEngine.NO_REPEAT:
			recent.pop_front()
		if text.contains("{"):
			unfilled += 1
	assert_fn.call(repeats == 0, "No line repeats within 40 lines over 200 picks")
	assert_fn.call(unfilled == 0, "Every number is filled into the text")

	w.funds = -100
	var broke_texts: Dictionary = {}
	for line: Array in NewsLines.LINES:
		if str(line[0]) == "broke":
			broke_texts[NewsEngine.fill(str(line[1]), w)] = true
	var e2: NewsEngine = NewsEngine.new(3)
	var seen_debt: bool = false
	for i: int in range(40):
		if broke_texts.has(e2.next_line(w, false)):
			seen_debt = true
	assert_fn.call(seen_debt, "Debt news is chosen while the city is in debt")
	var blocked: bool = true
	for line: Array in NewsLines.LINES:
		if str(line[0]) == "broke" and NewsEngine.eligible(line, NewsEngine.tags_for(SimWorld.new(1), false)):
			blocked = false
	assert_fn.call(blocked, "Debt news is never chosen when the city is not in debt")
