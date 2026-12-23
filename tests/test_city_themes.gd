class_name TestCityThemes
extends RefCounted
## City looks (Indian, American, European, glass, futuristic, one colour), mixing, saving, and the Skyspire sections.

const LOOKS: Array[String] = ["indian", "american", "european", "east_asian", "middle_eastern", "latin_american", "african", "glass", "future", "mono#c0392b"]
const BASES: Array[String] = ["industrial", "heavy_works", "bungalow", "suburban", "row_house", "walkup", "condo_tower", "main_street_shop", "convenience_store", "office_1930s", "office_glass"]


static func run(assert_fn: Callable) -> void:
	_resolve(assert_fn)
	_meshes(assert_fn)
	_save(assert_fn)
	_skyspire(assert_fn)
	_future_buildings(assert_fn)
	_variety(assert_fn)


static func _resolve(assert_fn: Callable) -> void:
	assert_fn.call(CityThemes.resolve("default", "", {}, "", 1) == "", "Themes: classic city gives no theme")
	assert_fn.call(CityThemes.resolve("european", "", {}, "", 1) == "european", "Themes: a city theme applies to a building")
	assert_fn.call(CityThemes.resolve("european", "", {}, "american", 1) == "american", "Themes: a district look wins over the city's")
	assert_fn.call(CityThemes.resolve("mono", "e8e2d6", {}, "", 1) == "mono#e8e2d6", "Themes: single colour carries the chosen colour")
	var mix: Dictionary = {"indian": 1.0, "glass": 1.0}
	var seen: Dictionary = {}
	for i in 60:
		var t: String = CityThemes.resolve("mixed", "", mix, "", i)
		seen[t] = true
		assert_fn.call(t == CityThemes.resolve("mixed", "", mix, "", i), "Themes: a mixed city gives the same look to the same building (%d)" % i) if i < 3 else null
	assert_fn.call(seen.has("indian") and seen.has("glass") and seen.size() == 2, "Themes: a mix uses exactly the chosen looks")


static func _meshes(assert_fn: Callable) -> void:
	var gen: BuildingGenerator = BuildingGenerator.new()
	var empty: int = 0
	var checked: int = 0
	for look: String in LOOKS:
		for base: String in BASES:
			for variant in 3:
				var pack: Dictionary = gen.get_or_build("%s:%s" % [look, base], Vector2i(1, 1), 8.0, 3, 2, variant, false)
				checked += 1
				for k: String in ["full", "mid", "far"]:
					var m: ArrayMesh = pack[k] as ArrayMesh
					if m == null or m.get_surface_count() == 0:
						empty += 1
	assert_fn.call(empty == 0, "Themes: every look x building type x variant builds all 3 detail levels (%d built, %d empty)" % [checked, empty])
	var a: Dictionary = gen.get_or_build("indian:walkup", Vector2i(1, 1), 8.0, 3, 2, 0, false)
	var b: Dictionary = gen.get_or_build("american:walkup", Vector2i(1, 1), 8.0, 3, 2, 0, false)
	assert_fn.call((a["full"] as ArrayMesh).get_aabb() != (b["full"] as ArrayMesh).get_aabb(), "Themes: two looks give different shapes, not only colours")
	var b1: Dictionary = {"id": 5, "zone_cat": Zones.Category.RESIDENTIAL, "density": 1, "tier": 1, "size": Vector2i(1, 1), "theme": "european"}
	assert_fn.call(BuildingGenerator.pick_style_for_building(b1).begins_with("european:"), "Themes: the style id carries the theme")
	b1.erase("theme")
	assert_fn.call(not BuildingGenerator.pick_style_for_building(b1).contains(":"), "Themes: no theme keeps the classic style id")


static func _save(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(3, 32, 32)
	world.wide.set_city_theme(world, "mono", {}, "#336699")
	var path: String = "user://test_themes.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "Themes: a themed city saves")
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	assert_fn.call(loaded.wide.city_theme == "mono" and loaded.wide.mono_colour == "336699", "Themes: the look and colour come back after loading")
	var d: Dictionary = SimWorld.new(3, 32, 32).wide.to_dict()
	d.erase("city_theme")
	var old: SimWorld = SimWorld.new(3, 32, 32)
	old.wide.from_dict(d)
	assert_fn.call(old.wide.city_theme == CityThemes.CLASSIC, "Themes: an old save without a look stays classic")
	var grown: SimWorld = SimWorld.new(9, 48, 48)
	grown.milestones.unlock_all()
	grown.terrain.heights.fill(2.0)
	grown.command_bus.place_road(Vector2i(4, 10), Vector2i(40, 10), "road")
	grown.command_bus.place_service(Vector2i(4, 14), "coal_plant")
	grown.command_bus.place_service(Vector2i(8, 14), "water_tower")
	grown.command_bus.zone_area(Rect2i(4, 11, 30, 3), Zones.Type.RESIDENTIAL_LOW)
	grown.funds = 500000
	grown.wide.set_city_theme(grown, "european")
	grown.tick(240)
	var themed: int = 0
	var total: int = 0
	for b_v: Variant in grown.buildings.values():
		total += 1
		if str((b_v as Dictionary).get("theme", "")) == "european":
			themed += 1
	assert_fn.call(total > 0 and themed == total, "Themes: new buildings in a themed city get the look (%d of %d)" % [themed, total])
	grown.wide.set_city_theme(grown, CityThemes.CLASSIC)
	var left: int = 0
	for b_v: Variant in grown.buildings.values():
		if not str((b_v as Dictionary).get("theme", "")).is_empty():
			left += 1
	assert_fn.call(left == 0, "Themes: switching back to classic restyles every building")


static func _skyspire(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(4, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 2000000
	world.command_bus.place_road(Vector2i(2, 9), Vector2i(35, 9), "street")
	assert_fn.call(world.command_bus.place_service(Vector2i(10, 12), "skyspire"), "Skyspire: the tower can be built")
	var tower: Dictionary = Extensions.building_at(world, Vector2i(10, 12))
	assert_fn.call(not tower.is_empty(), "Skyspire: the tower can be found by its tile")
	var homes_before: float = world.services.sum_bonus("limit_homes")
	var used: int = 0
	for y in 48:
		for x in 48:
			if world.tile_to_building[y * 48 + x] >= 0 or world.services.tile_to_service[y * 48 + x] >= 0 or world.utilities.tile_to_utility[y * 48 + x] >= 0:
				used += 1
	assert_fn.call(world.command_bus.extend(Vector2i(10, 12), "sky_homes"), "Skyspire: a homes section can be added")
	assert_fn.call(world.services.sum_bonus("limit_homes") > homes_before, "Skyspire: homes section raises the home limit")
	var used_after: int = 0
	for y in 48:
		for x in 48:
			if world.tile_to_building[y * 48 + x] >= 0 or world.services.tile_to_service[y * 48 + x] >= 0 or world.utilities.tile_to_utility[y * 48 + x] >= 0:
				used_after += 1
	assert_fn.call(used_after == used, "Skyspire: a section takes no extra land")
	assert_fn.call(world.command_bus.extend(Vector2i(10, 12), "sky_homes"), "Skyspire: a second homes section fits")
	assert_fn.call(world.command_bus.extend(Vector2i(10, 12), "sky_homes") and world.command_bus.extend(Vector2i(10, 12), "sky_homes"), "Skyspire: up to four homes sections")
	assert_fn.call(not world.command_bus.extend(Vector2i(10, 12), "sky_homes"), "Skyspire: no fifth homes section")
	assert_fn.call(world.command_bus.extend(Vector2i(10, 12), "sky_crown") and not world.command_bus.extend(Vector2i(10, 12), "sky_crown"), "Skyspire: the crown only once")
	var counts: Array[int] = [2, 1, 0, 1, 1]
	assert_fn.call(FutureLandmarks.unpack_sections(FutureLandmarks.pack_sections(counts)) == counts, "Skyspire: section counts pack and unpack")
	var path: String = "user://test_skyspire.city"
	SaveLoad.save_to_file(world, path)
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	var t2: Dictionary = Extensions.building_at(loaded, Vector2i(10, 12))
	assert_fn.call(Extensions.stack_variant(t2) == Extensions.stack_variant(tower) and Extensions.count(t2, "sky_homes") == 4, "Skyspire: sections come back after loading")
	for variant in [0, FutureLandmarks.pack_sections(counts)]:
		var m: Mesh = LandmarkBuilder.get_mesh("skyspire", Vector2i(3, 3), 8.0, variant)
		assert_fn.call(m != null and m.get_surface_count() > 0, "Skyspire: mesh builds (variant %d)" % variant)


static func _future_buildings(assert_fn: Callable) -> void:
	for id: String in ["fusion_plant", "holo_plaza", "sky_well", "zero_waste_tower", "med_spire", "learning_spire"]:
		var m: Mesh = LandmarkBuilder.get_mesh(id, Vector2i(3, 3) if id != "holo_plaza" else Vector2i(2, 2), 8.0, 0)
		assert_fn.call(m != null and m.get_surface_count() > 0, "Future: %s has a model" % id)
	var world: SimWorld = SimWorld.new(6, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 2000000
	world.command_bus.place_road(Vector2i(2, 9), Vector2i(35, 9), "street")
	assert_fn.call(world.command_bus.place_service(Vector2i(10, 12), "holo_plaza"), "Future: holo plaza can be placed")


static func _variety(assert_fn: Callable) -> void:
	var gen: BuildingGenerator = BuildingGenerator.new()
	for look: String in ["indian", "european"]:
		var boxes: Dictionary = {}
		for v in 5:
			var pack: Dictionary = gen.get_or_build("%s:condo_tower" % look, Vector2i(3, 3), 8.0, 16, 3, v, false)
			boxes[str((pack["full"] as ArrayMesh).get_aabb())] = true
		assert_fn.call(boxes.size() >= 4, "Themes: %s tall towers come in several different shapes (%d)" % [look, boxes.size()])
	for look: String in ["indian", "american", "european", "glass", "future"]:
		var f: Dictionary = gen.get_or_build("%s:industrial" % look, Vector2i(3, 2), 8.0, 1, 1, 0, false)
		var c: Dictionary = gen.get_or_build("industrial", Vector2i(3, 2), 8.0, 1, 1, 0, false)
		assert_fn.call((f["full"] as ArrayMesh).get_aabb() != (c["full"] as ArrayMesh).get_aabb(), "Themes: %s factories differ from the classic one" % look)
	var tint: Dictionary = gen.get_or_build("mono#b07a5a:office_glass", Vector2i(3, 3), 8.0, 12, 3, 0, false)
	var arrays: Array = (tint["full"] as ArrayMesh).surface_get_arrays(0)
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR] as PackedColorArray
	var tinted: int = 0
	for col: Color in cols:
		if absf(col.a - BuildingMeshOps.MAT_GLASS_TINTED) < 0.01:
			tinted += 1
	assert_fn.call(tinted > 0, "Themes: single-colour glass is marked as tinted glass (%d vertices)" % tinted)
	var after: Dictionary = gen.get_or_build("office_glass", Vector2i(3, 3), 8.0, 12, 3, 0, false)
	var ac: PackedColorArray = (after["full"] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray
	var plain: int = 0
	for col: Color in ac:
		if absf(col.a - BuildingMeshOps.MAT_GLASS) < 0.01:
			plain += 1
	assert_fn.call(plain > 0, "Themes: classic glass is unchanged after a single-colour building")
