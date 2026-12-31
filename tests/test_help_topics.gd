class_name TestHelpTopics
extends RefCounted
## The Help page search.


static func run(assert_fn: Callable) -> void:
	assert_fn.call(HelpTopics.search("").size() == HelpTopics.all_topics().size(), "Help: an empty search shows every topic")
	var undo: Array[Dictionary] = HelpTopics.search("undo")
	assert_fn.call(undo.size() >= 1 and "Undo" in str(undo[0]["title"]), "Help: searching undo finds the undo topic")
	assert_fn.call(HelpTopics.search("UNDO redo").size() >= 1, "Help: search ignores case and wants every word")
	assert_fn.call(HelpTopics.search("zzzqqq").is_empty(), "Help: a nonsense word finds nothing")
	var all_ok: bool = true
	for t: Dictionary in HelpTopics.TOPICS:
		if str(t["title"]).is_empty() or str(t["text"]).length() < 30:
			all_ok = false
	assert_fn.call(all_ok, "Help: every topic has a title and real text")
	# The player sees Garbage, but searches with either spelling still work.
	var garbage: Array[Dictionary] = HelpTopics.player_search("garbage")
	var legacy: Array[Dictionary] = HelpTopics.player_search("rubbish")
	assert_fn.call(garbage.any(func(topic: Dictionary) -> bool: return str(topic["title"]) == "Garbage") and legacy.any(func(topic: Dictionary) -> bool: return str(topic["title"]) == "Garbage"), "Garbage help is named consistently and the old search spelling still works")
	var missing: PackedStringArray = PackedStringArray()
	for word: String in ["turning lanes", "bus lane", "loan", "sell power", "city options", "worst junctions", "small streets", "greenhouse", "mods", "tax 10%", "deep wells", "nowhere left to build", "sky train", "4 km", "ai player", "own mp3", "slums", "council homes", "mega projects", "goals", "lends", "checkpoint", "resume guide", "before after", "planning", "timeline", "keep this moment", "what next", "parking", "rubbish"]:
		if HelpTopics.search(word).is_empty():
			missing.append(word)
	assert_fn.call(missing.is_empty(), "Help: every newer feature is explained (missing: %s)" % ", ".join(missing))
	var service_names: Dictionary = {"glass_gardens": "12,000", "mind_campus": "20,000", "sky_tether": "50,000"}
	var mega: String = str((HelpTopics.search("mega projects")[0] as Dictionary)["text"])
	var defs_now: Dictionary = SimWorld.new(3, 32, 32).services.defs
	var right: bool = true
	for id: String in service_names.keys():
		right = right and mega.contains(str(service_names[id])) and int((defs_now[id] as Dictionary)["needs_people"]) == int(str(service_names[id]).replace(",", ""))
	assert_fn.call(right, "Help: the mega project numbers match data/services.json")
	var cams: Array[Dictionary] = HelpTopics.search("f6")
	assert_fn.call(cams.size() == 1, "Help: the camera topic mentions the camera places")
	var sights: Array[Dictionary] = HelpTopics.search("pyramid")
	assert_fn.call(sights.size() == 1, "Help: the landmark topic is found by name")
	# The numbers in the landmark text must match the game data.
	var defs: Dictionary = SimWorld.new(3, 32, 32).services.defs
	var text: String = str(sights[0]["text"]) if not sights.is_empty() else ""
	var ok: bool = true
	for pair: Array in [["crown_tower", "landmark_jobs", "2,400"], ["sun_pyramid", "attraction", "160"], ["sun_pyramid", "limit_shops", "1,200"], ["iron_spire", "landmark_jobs", "150"], ["iron_spire", "attraction", "45"], ["marble_dome", "attraction", "60"], ["marble_dome", "limit_homes", "400"]]:
		var v: int = int((defs.get(str(pair[0]), {}) as Dictionary).get(str(pair[1]), -1))
		if not text.contains(str(pair[2])) or v != int(str(pair[2]).replace(",", "")):
			ok = false
	assert_fn.call(ok, "Help: the landmark numbers match data/services.json")
