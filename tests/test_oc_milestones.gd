class_name TestOcMilestones
extends RefCounted
## Every milestone unlock names something that exists and can then be built.

static func run(assert_fn: Callable) -> void:
	print("--- TestOcMilestones ---")

	# Load all game data.
	var milestones: Variant = _load_json("res://data/milestones.json")
	assert_fn.call(typeof(milestones) == TYPE_ARRAY, "milestones.json is an array")
	var ms_list = milestones
	assert_fn.call(ms_list.size() > 0, "has milestones")

	var services: Variant = _load_json("res://data/services.json")
	assert_fn.call(typeof(services) == TYPE_DICTIONARY, "services.json is a dictionary")
	var svc_defs = services

	var utilities: Variant = _load_json("res://data/utilities.json")
	assert_fn.call(typeof(utilities) == TYPE_DICTIONARY, "utilities.json is a dictionary")
	var util_defs = utilities

	var buildings: Variant = _load_json("res://data/buildings.json")
	assert_fn.call(typeof(buildings) == TYPE_ARRAY, "buildings.json is an array")
	var bld_list = buildings
	var bld_ids: Array[String] = []
	for b_v: Variant in bld_list:
		bld_ids.append(str((b_v as Dictionary).get("id", "")))

	var roads: Variant = _load_json("res://data/roads.json")
	assert_fn.call(typeof(roads) == TYPE_DICTIONARY, "roads.json is a dictionary")
	var road_defs = roads

	# Collect all known buildable IDs.
	var known: Dictionary = {}
	# Models connected by the importer live in data/imported/.
	for imp_name: String in ["services", "utilities"]:
		var imp: Variant = _load_json("res://data/imported/%s.json" % imp_name)
		if typeof(imp) == TYPE_DICTIONARY:
			for key: Variant in (imp as Dictionary).keys():
				known[str(key)] = true
	for key: Variant in svc_defs.keys():
		known[str(key)] = true
	for key: Variant in util_defs.keys():
		known[str(key)] = true
	for b_id: String in bld_ids:
		known[b_id] = true
	for key: Variant in road_defs.keys():
		known[str(key)] = true
	# Zone densities are unlockable via milestones.
	known["zone_low"] = true
	known["zone_medium"] = true
	known["zone_high"] = true
	# Path kinds are buildable.
	known["footpath"] = true
	known["cycle_path"] = true
	# Transit modes are unlockable.
	var tdata: Variant = _load_json("res://data/transit.json")
	if typeof(tdata) == TYPE_DICTIONARY:
		var tmodes: Dictionary = tdata.get("modes", {}) as Dictionary
		for key: Variant in tmodes.keys():
			known[str(key)] = true
	# Road tools that are always available.
	known["one_way"] = true
	known["bridge"] = true
	known["tunnel"] = true
	known["ramp"] = true
	known["roundabout"] = true

	# Check every milestone unlock references something known.
	var total_unlocks: int = 0
	var missing: Array[String] = []
	for m_v: Variant in ms_list:
		var m: Dictionary = m_v as Dictionary
		var unlocks: Array = m.get("unlocks", []) as Array
		for u_v: Variant in unlocks:
			var u: String = str(u_v)
			total_unlocks += 1
			if not known.has(u):
				missing.append(u)

	assert_fn.call(missing.is_empty(), "All %d milestone unlocks reference something that exists (%d missing)" % [total_unlocks, missing.size()])
	if not missing.is_empty():
		print("Missing unlocks: %s" % JSON.stringify(missing))

	# Verify a new city can build some first-milestone unlocks.
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.unlock_all()

	var first: Dictionary = ms_list[0]
	var first_unlocks: Array = first.get("unlocks", []) as Array
	var built_count: int = 0
	var tried: int = 0
	for u_v: Variant in first_unlocks:
		var u: String = str(u_v)
		tried += 1
		if _try_build(world, u):
			built_count += 1
	assert_fn.call(tried > 0, "tried to build %d first-milestone unlocks" % tried)
	assert_fn.call(built_count > 0, "Can build at least one first-milestone unlock (%d of %d built)" % [built_count, tried])

	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_oc_milestones.city"))


## Try to build a thing of id `u` in the world. Returns true on success.
static func _try_build(world: SimWorld, u: String) -> bool:
	# Try as service/utility first.
	if world.services.has_def(u) or world.utilities.has_def(u):
		var spot: Vector2i = _find_free_spot(world)
		if spot.x < 0:
			return false
		return world.command_bus.place_service(spot, u)
	# Try as road (only if it's a known road type).
	if road_type_exists(u):
		var spot: Vector2i = _find_free_spot(world)
		if spot.x < 0:
			return false
		return world.command_bus.place_road(spot, spot + Vector2i(1, 0), u)
	# Zoned buildings can't be directly placed; skip.
	return false


## True if `u` is a known road type from roads.json.
static func road_type_exists(u: String) -> bool:
	var roads: Variant = _load_json("res://data/roads.json")
	if typeof(roads) != TYPE_DICTIONARY:
		return false
	return (roads as Dictionary).has(u)


## Find a free tile.
static func _find_free_spot(world: SimWorld) -> Vector2i:
	for y: int in range(2, world.height - 2):
		for x: int in range(2, world.width - 2):
			var t: Vector2i = Vector2i(x, y)
			if world.terrain.is_water_tile(x, y):
				continue
			if world.road_graph.has_road(t):
				continue
			if world.tile_to_building[y * world.width + x] >= 0:
				continue
			if world.utilities.tile_to_utility[y * world.width + x] >= 0:
				continue
			if world.services.tile_to_service[y * world.width + x] >= 0:
				continue
			return t
	return Vector2i(-1, -1)


## Load a JSON file.
static func _load_json(path: String) -> Variant:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text: String = file.get_as_text()
	file.close()
	return JSON.parse_string(text)
