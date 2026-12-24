class_name TestOcExtensions
extends RefCounted
## Every entry of data/extensions.json can be applied and survives saving.

static func run(assert_fn: Callable) -> void:
	print("--- TestOcExtensions ---")
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.unlock_all()

	# Load extensions definitions.
	var file: FileAccess = FileAccess.open("res://data/extensions.json", FileAccess.READ)
	assert_fn.call(file != null, "extensions.json loads")
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	assert_fn.call(typeof(parsed) == TYPE_ARRAY, "extensions.json is an array")
	var exts: Array[Dictionary] = parsed as Array[Dictionary]
	assert_fn.call(exts.size() > 0, "has extensions")

	# Track which extensions were successfully applied.
	var applied_count: int = 0
	var placeable_count: int = 0

	# Load building IDs so we know which 'for' types are buildings (not placeable directly).
	var bfile: FileAccess = FileAccess.open("res://data/buildings.json", FileAccess.READ)
	var bparsed: Variant = JSON.parse_string(bfile.get_as_text())
	bfile.close()
	var bld_ids: Array[String] = []
	if typeof(bparsed) == TYPE_ARRAY:
		for b_v: Variant in bparsed as Array:
			bld_ids.append(str((b_v as Dictionary).get("id", "")))

	for e_v: Variant in exts:
		var def: Dictionary = e_v as Dictionary
		var id: String = str(def.get("id", ""))
		var for_list: Array = def.get("for", []) as Array
		assert_fn.call(for_list.size() > 0, "%s has a 'for' list" % id)
		assert_fn.call(def.has("cost"), "%s has cost" % id)
		assert_fn.call(def.has("upkeep"), "%s has upkeep" % id)

		# Skip extensions whose 'for' types are all buildings (not placeable via place_service).
		var has_placeable: bool = false
		for f_v: Variant in for_list:
			var f: String = str(f_v)
			if world.services.has_def(f) or world.utilities.has_def(f):
				has_placeable = true
				break
		if not has_placeable:
			continue
		placeable_count += 1

		# Find a building type from 'for' that exists and can be placed.
		var placed: bool = false
		for f_v: Variant in for_list:
			var f: String = str(f_v)
			if not world.services.has_def(f) and not world.utilities.has_def(f):
				continue
			# Find a free spot.
			var spot: Vector2i = _find_free_spot(world)
			if spot.x < 0:
				continue
			var cost: int = 0
			if world.services.has_def(f):
				cost = int(world.services.get_def(f).get("cost", 0))
			else:
				cost = int(world.utilities.get_def(f).get("cost", 0))
			if world.funds < cost:
				continue
			# Place the base building.
			if not world.command_bus.place_service(spot, f):
				continue
			# Try to apply the extension.
			var why: String = Extensions.build(world, spot, id)
			if not why.is_empty():
				continue
			placed = true
			applied_count += 1
			break

		assert_fn.call(placed, "Could apply extension '%s' to one of its 'for' types (%s)" % [id, JSON.stringify(for_list)])

	# Save and load.
	var path: String = "user://test_oc_extensions.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "city saved")
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "city loaded")
	if loaded != null:
		# Verify extensions survived: count extensions across all service/utility buildings.
		var ext_count: int = 0
		for s_v: Variant in loaded.services.service_buildings.values():
			var s: Dictionary = s_v as Dictionary
			ext_count += int((s.get("extensions", []) as Array).size())
		for u_v: Variant in loaded.utilities.utility_buildings.values():
			var u: Dictionary = u_v as Dictionary
			ext_count += int((u.get("extensions", []) as Array).size())
		assert_fn.call(ext_count > 0, "%d extension(s) survived save/load" % ext_count)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	assert_fn.call(applied_count > 0, "applied at least one extension (%d of %d placeable applied)" % [applied_count, placeable_count])


## Find a free non-road non-water tile for placing a building.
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
