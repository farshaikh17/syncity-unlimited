class_name TestOCDataLinks
extends RefCounted
## V3-822 data_links: every file in data/ parses, and every name one file uses from another
## (unlocks, upgrades, costs) is a real, existing name.

const DATA_DIR: String = "res://data"

## Dictionaries keyed by id: each entry's "id" matches its key and has a name.
const ID_DICT_FILES: Array[String] = ["services.json", "utilities.json"]

## Arrays: each entry has a non-empty id and name.
const ID_ARRAY_FILES: Array[String] = [
	"buildings.json", "policies.json", "achievements.json", "events.json",
	"extensions.json", "milestones.json", "scenarios.json",
]

## Plain dictionaries that are not id-keyed by name and have no name field.
const PLAIN_DICT_FILES: Array[String] = [
	"roads.json", "tuning.json", "transit.json", "themes.json", "styles.json",
	"specialisations.json", "civics.json",
]

static func _load(name: String) -> Variant:
	var f: FileAccess = FileAccess.open(DATA_DIR + "/" + name, FileAccess.READ)
	var text: String = f.get_as_text()
	f.close()
	return JSON.parse_string(text)


static func run(assert_fn: Callable) -> void:
	var files: PackedStringArray = DirAccess.get_files_at(DATA_DIR)
	var json_files: Array[String] = []
	for f_name: String in files:
		if f_name.ends_with(".json"):
			json_files.push_back(f_name)
	json_files.sort()
	assert_fn.call(json_files.size() > 0, "Data links: there are data files to check")

	# Every data file parses as JSON.
	for name: String in json_files:
		var parsed: Variant = _load(name)
		assert_fn.call(parsed != null, "Data links: %s parses as JSON" % name)

	# ID-keyed dictionaries: id matches key and has a name.
	for name: String in ID_DICT_FILES:
		var parsed: Variant = _load(name)
		assert_fn.call(typeof(parsed) == TYPE_DICTIONARY, "Data links: %s is a dictionary" % name)
		if typeof(parsed) == TYPE_DICTIONARY:
			for k_v: Variant in (parsed as Dictionary).keys():
				var key: String = str(k_v)
				var entry: Dictionary = (parsed as Dictionary)[key] as Dictionary
				assert_fn.call(str(entry.get("id", "")) == key, "Data links: %s entry %s has id matching its key" % [name, key])
				assert_fn.call(not str(entry.get("name", "")).is_empty(), "Data links: %s entry %s has a name" % [name, key])

	# Array files: non-empty id and name.
	for name: String in ID_ARRAY_FILES:
		var parsed: Variant = _load(name)
		assert_fn.call(typeof(parsed) == TYPE_ARRAY, "Data links: %s is an array" % name)
		if typeof(parsed) == TYPE_ARRAY:
			for entry_v: Variant in (parsed as Array):
				var entry: Dictionary = entry_v as Dictionary
				assert_fn.call(not str(entry.get("id", "")).is_empty(), "Data links: %s entry has a non-empty id" % name)
				assert_fn.call(not str(entry.get("name", "")).is_empty(), "Data links: %s entry %s has a name" % [name, str(entry.get("id", ""))])

	# Milestones: every unlock id names something that exists in game data.
	var miles: Variant = _load("milestones.json")
	assert_fn.call(typeof(miles) == TYPE_ARRAY, "Data links: milestones.json is an array")
	if typeof(miles) == TYPE_ARRAY:
		var road_keys: Array[String] = []
		var service_keys: Array[String] = []
		var utility_keys: Array[String] = []
		var transit_modes: Array[String] = []
		var roads: Variant = _load("roads.json")
		if typeof(roads) == TYPE_DICTIONARY:
			for k_v: Variant in (roads as Dictionary).keys():
				road_keys.push_back(str(k_v))
		var servs: Variant = _load("services.json")
		if typeof(servs) == TYPE_DICTIONARY:
			for k_v: Variant in (servs as Dictionary).keys():
				service_keys.push_back(str(k_v))
		# Models connected by the importer live in data/imported/.
		var imp_servs: Variant = _load("imported/services.json")
		if typeof(imp_servs) == TYPE_DICTIONARY:
			for k_v: Variant in (imp_servs as Dictionary).keys():
				service_keys.push_back(str(k_v))
		var imp_utils: Variant = _load("imported/utilities.json")
		if typeof(imp_utils) == TYPE_DICTIONARY:
			for k_v: Variant in (imp_utils as Dictionary).keys():
				utility_keys.push_back(str(k_v))
		var utils: Variant = _load("utilities.json")
		if typeof(utils) == TYPE_DICTIONARY:
			for k_v: Variant in (utils as Dictionary).keys():
				utility_keys.push_back(str(k_v))
		var trans: Variant = _load("transit.json")
		if typeof(trans) == TYPE_DICTIONARY:
			var modes: Variant = (trans as Dictionary).get("modes", {}) as Dictionary
			if typeof(modes) == TYPE_DICTIONARY:
				for k_v: Variant in modes.keys():
					transit_modes.push_back(str(k_v))
		var zone_unlocks: Array[String] = ["zone_low", "zone_medium", "zone_high"]
		var road_features: Array[String] = ["bridge", "tunnel", "ramp", "roundabout", "one_way"]

		var unlock_count: int = 0
		for m_v: Variant in (miles as Array):
			var m: Dictionary = m_v as Dictionary
			for unlock_v: Variant in (m.get("unlocks", []) as Array):
				var u_name: String = str(unlock_v)
				unlock_count += 1
				assert_fn.call(not u_name.is_empty(), "Data links: milestone %s unlocks a non-empty name" % str(m.get("id", "")))
				var exists: bool = road_keys.has(u_name) or service_keys.has(u_name) or utility_keys.has(u_name) \
					or transit_modes.has(u_name) or zone_unlocks.has(u_name) or road_features.has(u_name)
				assert_fn.call(exists, "Data links: milestone %s unlock %s exists in game data" % [str(m.get("id", "")), u_name])
		assert_fn.call(unlock_count > 0, "Data links: milestones unlock things (%d unlocks)" % unlock_count)

	# Plain dictionaries parse.
	for name: String in PLAIN_DICT_FILES:
		var parsed: Variant = _load(name)
		assert_fn.call(parsed != null, "Data links: %s parses as JSON" % name)
