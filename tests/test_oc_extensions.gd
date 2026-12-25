class_name TestOcExtensions
extends RefCounted
## Every entry of data/extensions.json can be applied and survives saving.

static func run(assert_fn: Callable) -> void:
	print("--- TestOcExtensions ---")

	# Load extensions definitions.
	var file: FileAccess = FileAccess.open("res://data/extensions.json", FileAccess.READ)
	assert_fn.call(file != null, "extensions.json loads")
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	assert_fn.call(typeof(parsed) == TYPE_ARRAY, "extensions.json is an array")
	var exts: Array = parsed
	assert_fn.call(exts.size() > 0, "has extensions")

	# Track which extensions were successfully applied.
	var applied_count: int = 0
	var last_world: SimWorld = null

	for e_v: Variant in exts:
		var def: Dictionary = e_v as Dictionary
		var id: String = str(def.get("id", ""))
		var for_list: Array = def.get("for", []) as Array
		assert_fn.call(for_list.size() > 0, "%s has a 'for' list" % id)
		assert_fn.call(def.has("cost"), "%s has cost" % id)
		assert_fn.call(def.has("upkeep"), "%s has upkeep" % id)

		# Use a fresh world per extension so state (funds, occupied tiles,
		# prior extensions) from earlier entries cannot cause a later entry
		# to fail for reasons unrelated to the extension itself.
		var world: SimWorld = SimWorld.new(42, 48, 48)
		world.milestones.enforce_unlocks = false
		world.terrain.heights.fill(2.0)
		world.funds = 1000000
		world.milestones.unlock_all()
		# Research-gated extensions (solar_top, wind_top, hydro_top,
		# mantle_shaft, mantle_well, fusion_top) need their research branch
		# to be marked as researched. unlock_all() on milestones does NOT
		# affect research, so unlock research branches directly.
		world.research.unlock_all(world)

		# Set resource richness so extractor buildings (coal_mine, ore_mine,
		# oil_well, farm_estate) can find deposits in their catchment area.
		# Without this, can_extract() returns false and place_utility()
		# rejects the building.
		world.deposits.richness = {"coal": 3, "oil": 3, "ore": 3, "farmland": 3}

		# Create some water tiles so water-required buildings (seaport,
		# water_pump) can be placed beside water.
		for y in range(5, 15):
			for x in range(5, 15):
				world.terrain.heights[y * world.width + x] = -1.0

		# Find a building type from 'for' that exists and can be placed.
		var placed: bool = false
		for f_v: Variant in for_list:
			var f: String = str(f_v)
			if not world.services.has_def(f) and not world.utilities.has_def(f):
				continue
			var fdef: Dictionary = world.services.get_def(f) if world.services.has_def(f) else world.utilities.get_def(f)
			var needs_water: bool = bool(fdef.get("requires_water", false))
			# Find a free spot (near water if the building requires it).
			var spot: Vector2i = _find_free_spot(world, fdef, needs_water)
			if spot.x < 0:
				continue
			var cost: int = int(fdef.get("cost", 0))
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
			if last_world == null:
				last_world = world
			break

		assert_fn.call(placed, "Could apply extension '%s' to one of its 'for' types (%s)" % [id, JSON.stringify(for_list)])

	# Save and load using a world that has at least one extension applied.
	var path: String = "user://test_oc_extensions.city"
	var save_world: SimWorld = last_world
	if save_world == null:
		save_world = SimWorld.new(42, 48, 48)
		save_world.milestones.enforce_unlocks = false
		save_world.terrain.heights.fill(2.0)
		save_world.funds = 1000000
		save_world.milestones.unlock_all()
		save_world.research.unlock_all(save_world)
	assert_fn.call(SaveLoad.save_to_file(save_world, path), "city saved")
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

	assert_fn.call(applied_count > 0, "applied at least one extension (%d applied)" % applied_count)


## Find a free tile where the full building footprint fits.
# If near_water is true, the spot must also have water within 2 tiles.
static func _find_free_spot(world: SimWorld, def: Dictionary, near_water: bool = false) -> Vector2i:
	var sz_arr: Array = def.get("size", [1, 1]) as Array
	var sz: Vector2i = Vector2i(int(sz_arr[0]), int(sz_arr[1]))
	var is_extractor: bool = str(def.get("kind", "")) == "extractor"
	for y: int in range(2, world.height - 2 - sz.y):
		for x: int in range(2, world.width - 2 - sz.x):
			var ok: bool = true
			for dy: int in range(sz.y):
				for dx: int in range(sz.x):
					var t: Vector2i = Vector2i(x + dx, y + dy)
					if world.terrain.is_water_tile(t.x, t.y):
						ok = false
						break
					if world.road_graph.has_road(t):
						ok = false
						break
					var i: int = t.y * world.width + t.x
					if world.tile_to_building[i] >= 0 or world.utilities.tile_to_utility[i] >= 0 or world.services.tile_to_service[i] >= 0:
						ok = false
						break
				if not ok:
					break
			if not ok:
				continue
			# For extractor buildings, verify there are resources in the catchment area.
			if is_extractor and not world.deposits.can_extract(def, Vector2i(x, y), sz):
				continue
			if near_water:
				var has_near_water: bool = false
				for dy: int in range(-2, 3):
					for dx: int in range(-2, 3):
						if world.terrain.is_water_tile(x + dx, y + dy):
							has_near_water = true
							break
					if has_near_water:
						break
				if not has_near_water:
					continue
			return Vector2i(x, y)
	return Vector2i(-1, -1)