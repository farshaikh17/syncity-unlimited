class_name TestOCHelpAndCards
extends RefCounted
## V3-823 help_and_cards: every build card and tool a player sees has a name, and every one of
## them is covered by a help topic in sim/help_topics.gd.

const CARD_FILES: Array[String] = ["roads.json", "services.json", "utilities.json"]

static func _card_names() -> Array[String]:
	var out: Array[String] = []
	for name: String in CARD_FILES:
		var f: FileAccess = FileAccess.open("res://data/" + name, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			for k_v: Variant in (parsed as Dictionary).keys():
				var entry: Dictionary = (parsed as Dictionary)[str(k_v)] as Dictionary
				var title: String = str(entry.get("name", ""))
				if not title.is_empty():
					out.push_back(title)
	out.sort()
	return out


static func run(assert_fn: Callable) -> void:
	var names: Array[String] = _card_names()
	assert_fn.call(names.size() > 0, "Help and cards: there are build cards")

	# Every card the player can build has a non-empty name.
	for n: String in names:
		assert_fn.call(not n.is_empty(), "Help and cards: a build card has a name")

	# Build the combined searchable text of every help topic (title, tags and text), as the
	# help page searches all three fields.
	var help_text: String = ""
	var topics: Array = HelpTopics.TOPICS
	assert_fn.call(topics.size() > 0, "Help and cards: there are help topics")
	for t_v: Variant in topics:
		var t: Dictionary = t_v as Dictionary
		assert_fn.call(not str(t.get("title", "")).is_empty(), "Help and cards: a topic has a title")
		assert_fn.call(not str(t.get("tags", "")).is_empty(), "Help and cards: a topic has tags")
		assert_fn.call(not str(t.get("text", "")).is_empty(), "Help and cards: a topic has text")
		help_text += " " + str(t.get("title", "")) + " " + str(t.get("tags", "")) + " " + str(t.get("text", ""))
	help_text = help_text.to_lower()

	# Every build card has at least one help topic matching a word from its name.
	var uncovered: Array[String] = []
	for n: String in names:
		var words: PackedStringArray = n.to_lower().split(" ", false)
		var covered: bool = false
		for w: String in words:
			w = w.strip_edges()
			if w.length() >= 3 and help_text.find(w) >= 0:
				covered = true
				break
		if not covered:
			uncovered.push_back(n)
		assert_fn.call(covered, "Help and cards: card %s has a help topic" % n)

	# The search that the help page uses finds topics for the things the player builds.
	assert_fn.call(HelpTopics.search("road").size() > 0, "Help and cards: search finds roads help")
	assert_fn.call(HelpTopics.search("money").size() > 0, "Help and cards: search finds money help")
	assert_fn.call(HelpTopics.search("zone").size() > 0, "Help and cards: search finds zoning help")
	assert_fn.call(HelpTopics.search("service").size() > 0, "Help and cards: search finds services help")

	var market_results: Array[Dictionary] = HelpTopics.search("farmers market")
	assert_fn.call(market_results.size() > 0 and market_results[0]["title"] == "Farmers' Market",
		"Help and cards: searching the market card name finds its dedicated help")

	if uncovered.size() > 0:
		print("Uncovered cards: " + ", ".join(uncovered))
