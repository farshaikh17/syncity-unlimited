class_name TestHelpTopics
extends RefCounted
## Tests that every help topic in sim/help_topics.gd has required fields
## (title, tags, text) and loads without errors.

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

	# Check each topic has required fields.
	var checked: int = 0
	for t_v: Variant in topics_arr:
		var t: Dictionary = t_v as Dictionary
		var title: String = str(t.get("title", ""))
		var tags: String = str(t.get("tags", ""))
		var text: String = str(t.get("text", ""))
		assert_fn.call(not title.is_empty(), "Topic has a title")
		assert_fn.call(not tags.is_empty(), "Topic '%s' has tags" % title)
		assert_fn.call(not text.is_empty(), "Topic '%s' has text" % title)
		checked += 1

	print("Checked %d topics." % checked)


static func _load_json(path: String) -> Variant:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text: String = file.get_as_text()
	file.close()
	return JSON.parse_string(text)