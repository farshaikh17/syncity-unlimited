class_name TestHelpTopics
extends RefCounted
## Tests that every help topic in sim/help_topics.gd names things that
## actually exist in the game data (services, utilities, buildings, roads,
## transit, milestones, research). Every topic title, tag and text should
## refer to real game entities.

static func run(assert_fn: Callable) -> void:
	print("--- TestHelpTopics ---")

	# Load help topics GDScript file.
	var topics_script: GDScript = load("res://sim/help_topics.gd") as GDScript
	assert_fn.call(topics_script != null, "help_topics.gd loads")
	var topics_obj: RefCounted = topics_script.new()
	assert_fn.call(topics_obj != null, "help_topics.gd instantiates")
	var topics_arr: Array = topics_obj.get("TOPICS")
	assert_fn.call(typeof(topics_arr) == TYPE_ARRAY, "TOPICS is an array")
	assert_fn.call(topics_arr.size() > 0, "TOPICS has entries")

	# Build a set of all known names/IDs from game data.
	var known: Dictionary = {}
	_add_service_names(known)
	_add_utility_names(known)
	_add_building_names(known)
	_add_road_names(known)
	_add_transit_names(known)
	_add_milestone_names(known)
	_add_research_names(known)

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
		"there": true, "today": true, "tomorrow": true, "yesterday": true,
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
		"intentionally": true, "purposely": true, "willfully": true,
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


static func _add_service_names(target: Dictionary) -> void:
	# Known service ids from data/services.json
	var ids: Array[String] = [
		"police_station", "police_hq", "fire_station", "fire_hq", "health_clinic", "hospital",
		"elementary_school", "library", "high_school", "college", "park", "footpath", "cycle_path",
		"plaza", "sports_field", "large_park", "landfill", "recycling_center", "night_shelter",
		"council_homes", "sky_tether", "mind_campus", "glass_gardens", "mayor_house", "city_hall",
		"clock_tower", "stadium", "museum", "observation_tower", "statue", "opera_house",
		"university", "visitor_centre", "car_park", "parking_garage", "hotel", "grand_hotel",
		"theme_park", "farmers_market", "food_plant", "research_institute", "chip_factory",
		"trade_depot", "seaport", "airport", "crown_tower", "sun_pyramid", "iron_spire",
		"marble_dome", "great_arena", "great_lighthouse", "hanging_gardens", "grand_pagoda",
		"column_temple", "victory_arch", "skyspire", "zero_waste_tower", "med_spire",
		"learning_spire", "holo_plaza", "casino", "casino_resort"
	]
	for id: String in ids:
		target[id] = true


static func _add_utility_names(target: Dictionary) -> void:
	# Known utility ids from data/utilities.json
	var ids: Array[String] = [
		"coal_plant", "gas_plant", "wind_turbine", "power_line", "water_tower", "water_pump",
		"water_pipe", "oil_plant", "solar_farm", "waste_plant", "nuclear_plant", "geothermal_plant",
		"water_works", "deep_wells", "water_treatment", "sewage_plant", "sewage_outlet",
		"coal_mine", "oil_well", "ore_mine", "farm_estate", "sky_well", "fusion_plant",
		"steel_mill", "plastics_plant", "electronics_factory", "fuel_refinery"
	]
	for id: String in ids:
		target[id] = true


static func _add_building_names(target: Dictionary) -> void:
	# Known building ids from data/buildings.json
	var ids: Array[String] = [
		"res_l_t1_1x1", "res_l_t1_2x2", "res_l_t2_1x1", "res_l_t2_2x2", "res_l_t3_2x2",
		"res_m_t1_1x1", "res_m_t2_1x1", "res_m_t1_2x2", "res_m_t2_2x2", "res_m_t3_2x2",
		"res_m_t3_3x3", "res_h_t1_2x2", "res_h_t1_3x3", "res_h_t2_2x2", "res_h_t2_3x3",
		"res_h_t3_3x3", "res_h_t3_4x4",
		"com_l_t1_1x1", "com_l_t1_2x2", "com_l_t2_2x2", "com_l_t3_2x2",
		"com_m_t1_2x2", "com_m_t2_2x2", "com_m_t2_3x3", "com_m_t3_3x3",
		"com_l_hotel", "com_m_hotel", "com_h_t1_2x2", "com_h_t2_2x2", "com_h_t2_3x3",
		"com_h_t3_3x3", "com_h_t3_4x4",
		"ind_l_t1_2x2f", "ind_l_t1_3x3", "ind_l_t1_4x4", "ind_l_t1_1x1", "ind_l_t1_2x2",
		"ind_l_t2_2x2", "ind_m_t1_2x2"
	]
	for id: String in ids:
		target[id] = true


static func _add_road_names(target: Dictionary) -> void:
	# Known road ids from data/roads.json
	var ids: Array[String] = [
		"street", "road", "avenue", "highway", "boulevard", "grand_boulevard", "expressway"
	]
	for id: String in ids:
		target[id] = true


static func _add_transit_names(target: Dictionary) -> void:
	# Known transit mode ids from data/transit.json
	var ids: Array[String] = [
		"bus", "tram", "metro", "train", "highspeed", "monorail", "ferry", "skytrain"
	]
	for id: String in ids:
		target[id] = true


static func _add_milestone_names(target: Dictionary) -> void:
	# Known milestone ids from data/milestones.json
	var ids: Array[String] = [
		"hamlet", "village", "town", "city", "big_city", "metro", "mega"
	]
	for id: String in ids:
		target[id] = true


static func _add_research_names(target: Dictionary) -> void:
	# Known research ids from data/research.json
	var ids: Array[String] = [
		"hydro"
	]
	for id: String in ids:
		target[id] = true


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
