extends RefCounted
## The text and data written overnight: it loads, links up with the game and keeps its promises.


static func run(assert_fn: Callable) -> void:
	assert_fn.call(NewsEngine.all_lines().size() > NewsLines.LINES.size() + 250, "extra news lines load")
	var bad: int = 0
	for line_v: Variant in NewsEngine.all_lines():
		var line: Array = line_v as Array
		bad += int(line.size() != 2 or str(line[1]).is_empty())
	assert_fn.call(bad == 0, "every news line has a condition and a text")
	assert_fn.call(HelpTopics.all_topics().size() > HelpTopics.TOPICS.size() + 30, "extra help topics load")
	assert_fn.call(not HelpTopics.search("poor towers").is_empty(), "search finds a new help topic")

	var policies: PolicySystem = PolicySystem.new()
	var ids: Dictionary = {}
	var groups_seen: Array[String] = []
	for d: Dictionary in policies.defs:
		ids[str(d["id"])] = true
		if groups_seen.is_empty() or groups_seen.back() != str(d["group"]):
			groups_seen.append(str(d["group"]))
	assert_fn.call(ids.size() == policies.defs.size() and ids.size() >= 59, "the new city rules load with their own ids")
	assert_fn.call(groups_seen.size() == 5, "each group of city rules stays together, so City Hall shows one heading each")

	for kind: String in ["streets", "districts", "shops", "parks", "stations"]:
		assert_fn.call(NamePools.pool(kind).size() >= 40, "name list: " + kind)
	assert_fn.call(NamePools.pick("districts", 1) != NamePools.pick("districts", 2), "two districts get different names")

	for problem: String in AdviserVoice.MATCH:
		assert_fn.call(not AdviserVoice.lines_for({"problem": problem}).is_empty(), "adviser lines exist for " + problem)
	assert_fn.call(AdviserVoice.lines_for({"problem": "nothing_like_this"}).is_empty(), "no lines for an unknown problem")
	assert_fn.call(StartingCities.all().size() == 12, "twelve starting cities")

	var world: SimWorld = SimWorld.new(42, 48, 48)
	var ach: AchievementSystem = AchievementSystem.new()
	var known: Array[String] = ["population", "rating", "months", "funds", "loans", "max_tax", "life_expectancy", "education",
		"poor_towers", "rich_villas", "abandoned", "taller_homes", "policies", "heavy_industry", "net", "upkeep", "crime", "neighbours"]
	for d: Dictionary in ach.defs:
		for c_v: Variant in d.get("all", []) as Array:
			var stat: String = str((c_v as Array)[0])
			assert_fn.call(known.has(stat) or stat.begins_with("service:"), "%s measures something real (%s)" % [d["id"], stat])
	ach.evaluate(world)
	assert_fn.call(not ach.is_unlocked("treasury_1m"), "an empty town has not earned the million")
	world.funds = 2000000
	ach.evaluate(world)
	assert_fn.call(ach.is_unlocked("treasury_1m"), "a million and no loans unlocks")
	var cheat: AchievementSystem = AchievementSystem.new()
	world.cheats.used = true
	cheat.evaluate(world)
	assert_fn.call(cheat.unlocked.is_empty(), "a city that cheated unlocks nothing")
