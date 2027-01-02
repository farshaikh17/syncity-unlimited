extends RefCounted
## Regression: optional data cannot stop the simulation through unchecked JSON casts.

static func run(assert_fn: Callable) -> void:
	var path: String = "user://test_definition_json_%d.json" % Time.get_ticks_usec()
	for broken: String in ["{", "null", "{}", "[1, {}, null]"]:
		_write(path, broken)
		assert_fn.call(Extensions.read_definitions(path).is_empty(), "Malformed extensions ignored: " + broken)
		assert_fn.call(CityEvents.read_definitions(path).is_empty(), "Malformed events ignored: " + broken)
		assert_fn.call(CityMissions.read_definitions(path).is_empty(), "Malformed missions ignored: " + broken)
		assert_fn.call(Specialisations.read_config(path).is_empty(), "Malformed specialisations ignored: " + broken)
	var list_paths: Array[String] = [Extensions.DEFAULT_PATH, CityEvents.DEFAULT_PATH, CityMissions.DEFAULT_PATH]
	for i: int in range(list_paths.size()):
		var original: Array = JSON.parse_string(FileAccess.get_file_as_string(list_paths[i]))
		var mixed: Array = original.duplicate(true)
		mixed.append({"id": "bad", "name": "Missing required fields"})
		mixed.append(42)
		_write(path, JSON.stringify(mixed))
		match i:
			0:
				assert_fn.call(Extensions.read_definitions(path).size() == original.size(), "All shipped upgrades survive malformed rows")
			1:
				assert_fn.call(CityEvents.read_definitions(path).size() == original.size(), "All shipped events survive malformed rows")
			2:
				assert_fn.call(CityMissions.read_definitions(path).size() == original.size(), "All shipped missions survive malformed rows")
	var good: Dictionary = Specialisations.read_config(Specialisations.DEFAULT_PATH)
	assert_fn.call(not good.is_empty() and (good["tracks"] as Array).size() == Specialisations.TRACKS.size(), "Shipped specialities validated")
	var mixed_config: Dictionary = good.duplicate(true)
	(mixed_config["tracks"] as Array).append(null)
	_write(path, JSON.stringify(mixed_config))
	assert_fn.call((Specialisations.read_config(path)["tracks"] as Array).size() == Specialisations.TRACKS.size(), "A bad extra speciality row cannot corrupt healthy tracks")
	var malformed: Dictionary = good.duplicate(true)
	malformed["prices"] = {"visitor": "bad"}
	_write(path, JSON.stringify(malformed))
	assert_fn.call(Specialisations.read_config(path).is_empty(), "Nested invalid speciality prices rejected")
	# Exercise the live monthly path against the same failure result. Restore
	# the cache afterwards so other tests see the shipped definitions.
	var prior: Dictionary = Specialisations.cfg()
	Specialisations._cfg = Specialisations.read_config(path)
	var world: SimWorld = SimWorld.new(17, 32, 32)
	var sp: Specialisations = world.specialisations
	sp.last_income = 100
	sp.last_promote_cost = 50
	assert_fn.call(sp.step_month(world) == 0 and sp.last_income == 0 and sp.last_promote_cost == 0, "Corrupt optional data does not charge the city or retain stale income")
	assert_fn.call(not sp.promote("food") and sp.pull().is_empty(), "Unavailable specialities cannot be promoted")
	assert_fn.call(Specialisations.track("food").has("levels") and sp.advice(world, "food").contains("unavailable"), "Unavailable definition gives a safe display description")
	Specialisations._cfg = prior
	DirAccess.remove_absolute(path)


static func _write(path: String, content: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(content)
	file.close()
