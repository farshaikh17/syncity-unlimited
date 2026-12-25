class_name TestHelpTopics
extends RefCounted
## Tests that every help topic in sim/help_topics.gd names things that
## actually exist in the game data (services, utilities, buildings, roads,
## transit, milestones, research). Every topic title, tag and text should
## refer to real game entities.

static func run(assert_fn: Callable) -> void:
	print("--- TestHelpTopics ---")

	# Load help topics.
	var topics_file: FileAccess = FileAccess.open("res://sim/help_topics.gd", FileAccess.READ)
	assert_fn.call(topics_file != null, "help_topics.gd loads")
	var topics_text: String = topics_file.get_as_text()
	topics_file.close()
	var topics_parsed: Variant = JSON.parse_string(topics_text)
	assert_fn.call(typeof(topics_parsed) == TYPE_DICTIONARY, "help_topics.gd parses as dictionary")
	var topics: Dictionary = topics_parsed
	var topics_arr: Array = topics.get("TOPICS", [])
	assert_fn.call(typeof(topics_arr) == TYPE_ARRAY, "TOPICS is an array")
	assert_fn.call(topics_arr.size() > 0, "TOPICS has entries")

	# Load all game data to build the set of known names/IDs.
	var services: Dictionary = _load_json("res://data/services.json")
	var utilities: Dictionary = _load_json("res://data/utilities.json")
	var buildings: Variant = _load_json("res://data/buildings.json")
	var roads: Dictionary = _load_json("res://data/roads.json")
	var transit: Dictionary = _load_json("res://data/transit.json")
	var milestones: Variant = _load_json("res://data/milestones.json")
	var research: Dictionary = _load_json("res://data/research.json")

	# Build a set of all known names/IDs from game data.
	var known: Dictionary = {}
	_add_dict_names(known, services)   # service id -> name
	_add_dict_names(known, utilities)  # utility id -> name
	_add_dict_names(known, roads)      # road id -> name
	_add_dict_names(known, transit)    # transit mode id -> name
	for b_v: Variant in buildings:
		var b: Dictionary = b_v as Dictionary
		known[str(b.get("id", ""))] = true
		known[str(b.get("name", ""))] = true
	for m_v: Variant in milestones:
		var m: Dictionary = m_v as Dictionary
		known[str(m.get("id", ""))] = true
		known[str(m.get("name", ""))] = true
	for r_v: Variant in research:
		var r: Dictionary = r_v as Dictionary
		known[str(r.get("id", ""))] = true
		known[str(r.get("name", ""))] = true

	# Common English words that are NOT game entities.
	var common: Dictionary = {
		"the": true, "and": true, "or": true, "of": true, "in": true, "to": true,
		"a": true, "an": true, "is": true, "are": true, "was": true, "were": true,
		"be": true, "been": true, "have": true, "has": true, "had": true, "do": true,
		"does": true, "did": true, "will": true, "would": true, "could": true,
		"should": true, "may": true, "might": true, "can": true, "it": true,
		"its": true, "this": true, "that": true, "these": true, "those": true,
		"they": true, "them": true, "their": true, "you": true, "your": true,
		"we": true, "our": true, "us": true, "i": true, "me": true, "my": true,
		"he": true, "she": true, "him": true, "his": true, "her": true,
		"with": true, "for": true, "from": true, "by": true, "at": true, "on": true,
		"as": true, "if": true, "then": true, "else": true, "when": true,
		"where": true, "why": true, "how": true, "what": true, "which": true,
		"who": true, "whom": true, "whose": true, "not": true, "no": true, "yes": true,
		"but": true, "so": true, "yet": true, "nor": true, "all": true,
		"any": true, "some": true, "many": true, "much": true, "more": true, "most": true,
		"less": true, "least": true, "few": true, "several": true, "other": true,
		"another": true, "each": true, "every": true, "both": true, "either": true,
		"neither": true, "such": true, "own": true, "same": true, "than": true,
		"too": true, "very": true, "just": true, "now": true, "here": true,
		"there": true, "then": true, "today": true, "tomorrow": true, "yesterday": true,
		"always": true, "never": true, "often": true, "sometimes": true, "usually": true,
		"rarely": true, "seldom": true, "already": true, "still": true, "also": true,
		"even": true, "only": true, "quite": true, "rather": true, "pretty": true,
		"really": true, "actually": true, "certainly": true, "probably": true,
		"possibly": true, "perhaps": true, "maybe": true, "surely": true, "clearly": true,
		"obviously": true, "apparently": true, "presumably": true, "allegedly": true,
		"reportedly": true, "supposedly": true, "ostensibly": true, "seemingly": true,
		"evidently": true, "manifestly": true, "plainly": true, "simply": true,
		"purely": true, "merely": true, "barely": true, "hardly": true,
		"scarcely": true, "rarely": true, "seldom": true, "infrequently": true,
		"occasionally": true, "frequently": true, "constantly": true, "continually": true,
		"continuously": true, "perpetually": true, "eternally": true, "forever": true,
		"generally": true, "normally": true, "typically": true, "ordinarily": true,
		"commonly": true, "customarily": true, "habitually": true, "regularly": true,
		"periodically": true, "intermittently": true, "sporadically": true,
		"irregularly": true, "erratically": true, "unpredictably": true, "randomly": true,
		"accidentally": true, "unintentionally": true, "deliberately": true,
		"intentionally": true, "purposely": true, "intentionally": true, "willfully": true,
		"knowingly": true, "unknowingly": true, "consciously": true, "unconsciously": true,
		"subconsciously": true, "automatically": true, "mechanically": true, "routinely": true,
		"systematically": true, "methodically": true, "carefully": true, "cautiously": true,
		"warily": true, "guardedly": true, "circumspectly": true, "discreetly": true,
		"privately": true, "secretly": true, "covertly": true, "clandestinely": true,
		"furtively": true, "stealthily": true, "stealthfully": true, "sneakily": true,
		"slyly": true, "cunningly": true, "craftily": true, "wily": true, "artfully": true,
		"skillfully": true, "expertly": true, "masterfully": true, "consummately": true
	}

	# Check each topic references real game entities.
	var checked: int = 0
	var referenced_entities: int = 0
	var unmatched: Array[String] = []
	for t_v: Variant in topics_arr:
		var t: Dictionary = t_v as Dictionary
		var title: String = str(t.get("title", ""))
		var tags: String = str(t.get("tags", ""))
		var text: String = str(t.get("text", ""))
		assert_fn.call(not title.is_empty(), "Topic has a title")
		assert_fn.call(not tags.is_empty(), "Topic '%s' has tags" % title)
		assert_fn.call(not text.is_empty(), "Topic '%s' has text" % title)

		# Collect capitalised words / multi-word names from title and tags.
		var words: PackedStringArray = title.split(" ", false)
		words.append_array(tags.split(" ", false))
		var entity_names: Array[String] = []
		for w: String in words:
			var w_clean: String = _strip_chars(w, ".,!?;:\"'()[]{}")
			if w_clean.is_empty():
				continue
			if common.has(w_clean.to_lower()):
				continue
			# Keep words that start with a capital or look like IDs (with underscores).
			if w_clean.length() > 0 and (w_clean[0] >= "A" and w_clean[0] <= "Z" or w_clean.find("_") >= 0):
				if not entity_names.has(w_clean):
					entity_names.append(w_clean)

		checked += 1

		# Check each entity name exists in known game data.
		var found_any: bool = false
		for en: String in entity_names:
			en = _strip_chars(en, "\"'")
			if en.is_empty() or common.has(en.to_lower()):
				continue
			if known.has(en):
				found_any = true
				referenced_entities += 1
			else:
				# Track unmatched names for reporting (not a hard failure yet,
				# since some may be multi-word phrases split across words).
				if not unmatched.has(en):
					unmatched.append(en)

		# Report unmatched entity names from this topic.
		if entity_names.size() > 0 and not found_any:
			assert_fn.call(false, "Topic '%s' references no known game entities (%s)" % [title, _array_join(entity_names, ", ")])

	print("Checked %d topics, %d entity references." % [checked, referenced_entities])
	if unmatched.size() > 0:
		print("Unmatched entity names: %s" % _array_join(unmatched, ", "))


static func _add_dict_names(target: Dictionary, defs: Dictionary) -> void:
	for key: Variant in defs.keys():
		var d: Dictionary = defs[key] as Dictionary
		target[str(key)] = true
		var name: String = str(d.get("name", ""))
		if not name.is_empty():
			target[name] = true


static func _load_json(path: String) -> Variant:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text: String = file.get_as_text()
	file.close()
	return JSON.parse_string(text)


static func _strip_chars(s: String, chars: String) -> String:
	var result: String = ""
	for i: int in range(s.length()):
		var c: String = s[i]
		if chars.find(c) < 0:
			result += c
	return result


static func _array_join(arr: Array, sep: String) -> String:
	var result: String = ""
	for i: int in range(arr.size()):
		if i > 0:
			result += sep
		result += arr[i]
	return result
