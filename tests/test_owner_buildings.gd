class_name TestOwnerBuildings
extends RefCounted
## The new brick buildings: which model a plot gets, how it fits, which detail level it is drawn at, and what it costs.

const MODELS: Array[String] = ["Street_Row_01", "Street_Row_02", "Street_Row_03", "Street_Row_04", "Street_Row_05", "Street_Corner_01", "Street_Corner_02", "Street_Corner_03"]


static func run(assert_fn: Callable) -> void:
	print("--- TestOwnerBuildings ---")
	_test_table(assert_fn)
	_test_singular_model_transform(assert_fn)
	_test_surface_limit(assert_fn)
	_test_embedded_texture_cache(assert_fn)
	_test_choice(assert_fn)
	_test_fit(assert_fn)
	_test_distance(assert_fn)
	_test_models(assert_fn)
	_test_layer(assert_fn)
	_test_in_city(assert_fn)
	_test_trees(assert_fn)


static func _test_table(assert_fn: Callable) -> void:
	var rows: Array = OwnerBuildingTable.models()
	assert_fn.call(rows.size() >= 8, "The table has a row for every building model")
	var all_files: bool = true
	for row_v: Variant in rows:
		var id: String = str((row_v as Dictionary)["id"])
		var folder: String = OwnerModels.model_folder(id)
		for tier: String in ["near", "mid", "far"]:
			# The suburban houses come as a near and a far file; the near one serves as the middle level.
			if tier == "mid" and folder == "houses":
				continue
			all_files = all_files and ResourceLoader.exists("res://assets/models/owner/%s/%s_%s.glb" % [folder, id, tier])
		all_files = all_files and not OwnerModels.street_building(id).is_empty()
	assert_fn.call(all_files, "Every row of the table has its files and loads")
	assert_fn.call(OwnerBuildingTable.theme_allowed("") and OwnerBuildingTable.theme_allowed("european") and not OwnerBuildingTable.theme_allowed("indian"), "Only the plain, European and American looks use the brick buildings")


## Homes the owner approved later and the importer connected with the density and wealth the owner gave (docs/APPROVED-MODELS.md).
static func _approved_new(id: String) -> bool:
	for p: String in ["g_h", "l2_", "m2_", "w14_", "cn_home_", "eu_home_", "in_home_"]:
		if id.begins_with(p):
			return true
	return false


static func _ids(zone: int, density: int, tier: int, corner: bool = false, kind: String = "") -> Array[String]:
	var out: Array[String] = []
	for r: Dictionary in OwnerBuildingTable.candidates(zone, density, tier, kind, corner):
		out.append(str(r["id"]))
	return out


static func _test_choice(assert_fn: Callable) -> void:
	var a: String = OwnerBuildingTable.pick(1, 2, 2, "flats", false, 77)
	assert_fn.call(a == OwnerBuildingTable.pick(1, 2, 2, "flats", false, 77), "The same building always gets the same model")
	var seen: Dictionary = {}
	for bid: int in range(60):
		seen[OwnerBuildingTable.pick(1, 1, 2, "home", false, bid)] = true
	assert_fn.call(seen.size() >= 2, "Neighbouring homes get different models (%d kinds)" % seen.size())
	# Wealth and density are separate: a dense poor area gets plain towers, a rich low-density area gets houses.
	var poor_dense: Array[String] = _ids(1, 3, 1)
	var rich_dense: Array[String] = _ids(1, 3, 3)
	var rich_sparse: Array[String] = _ids(1, 1, 3)
	var poor_sparse: Array[String] = _ids(1, 1, 1)
	var no_house: Callable = func(id: String) -> bool: return not id.begins_with("suburban_house") and not id.begins_with("Street_") and not id.begins_with("villa_") and not id.begins_with("cheap_home_") and not id.begins_with("rowhouse_") and not id.begins_with("apartment_")
	assert_fn.call(not poor_dense.is_empty() and poor_dense.all(no_house), "Dense poor homes get towers, not houses or low rows")
	assert_fn.call(not rich_dense.is_empty() and rich_dense.all(no_house), "Dense rich homes get towers too: wealth does not turn a tower into a house")
	assert_fn.call(not rich_sparse.is_empty() and rich_sparse.all(func(id: String) -> bool: return id.begins_with("villa_") or id.begins_with("corner_home_") or _approved_new(id)), "Rich low-density homes get villas, never towers")
	assert_fn.call(not poor_sparse.is_empty() and poor_sparse.all(func(id: String) -> bool: return id.begins_with("cheap_home_") or id.begins_with("brick_cottage_") or id.begins_with("w14_home_") or id.begins_with("corner_home_") or _approved_new(id)) and not poor_sparse.has("construction_small_home"), "Poor low-density homes get cheap homes: density decides the kind of building, wealth the kind of house")
	assert_fn.call(_ids(1, 1, 2).all(func(id: String) -> bool: return id.begins_with("suburban_house") or id.begins_with("rowhouse_") or id.begins_with("corner_home_") or _approved_new(id)) and not _ids(1, 1, 2).is_empty(), "Middle wealth, low density gets ordinary houses and row houses")
	assert_fn.call(_ids(1, 2, 2).all(func(id: String) -> bool: return id.begins_with("Street_Row") or id.begins_with("Building-") or id.begins_with("apartment_") or id.begins_with("rowhouse_") or id.begins_with("mid_rise_apartments_") or id.begins_with("corner_home_") or _approved_new(id)) and not _ids(1, 2, 2).has("damaged_home_cottage_sample"), "The middle density gets the brick buildings, small apartment houses and row houses")
	# A city shows a share of a very large catalogue (max_models_in_a_city), so ask for any tall model rather than one named one.
	assert_fn.call(_ids(2, 3, 2, false, "offices").any(func(id: String) -> bool: return id.begins_with("Skyscraper") or id.begins_with("dt_")), "Offices downtown get a tall model")
	assert_fn.call(not OwnerBuildingTable.candidates(2, 3, 2, "offices", false, 20.0).any(func(r: Dictionary) -> bool: return str(r["id"]).begins_with("Skyscraper")), "A low plot does not get a skyscraper")
	assert_fn.call(_ids(1, 2, 2, true).all(func(id: String) -> bool: return id.begins_with("Street_Corner") or id.begins_with("corner_home_")), "Corner plots get corner models")
	var corner_tower: String = OwnerBuildingTable.pick(1, 3, 2, "flats", true, 3)
	assert_fn.call(corner_tower.begins_with("Building-") or corner_tower.begins_with("Skyscraper") or corner_tower.begins_with("dt_") or corner_tower.begins_with("corner_home_"), "A dense corner plot with no corner tower falls back to a tower (%s)" % corner_tower)
	var ind_ok: bool = true
	for den: int in range(1, 4):
		for bid: int in range(20):
			var iid: String = OwnerBuildingTable.pick(3, den, 1, "heavy", false, bid)
			ind_ok = ind_ok and not iid.is_empty() and OwnerModels.model_folder(iid) == "industry"
	assert_fn.call(ind_ok, "Industry gets the new factory, warehouse, workshop and farm models at every density")
	assert_fn.call(OwnerBuildingTable.slots_for(16.0, 1, "home") == 2 and OwnerBuildingTable.slots_for(8.0, 1, "home") == 1 and OwnerBuildingTable.slots_for(16.0, 3, "flats") == 1, "Wide plots take two houses, towers take the whole plot")


static func _test_fit(assert_fn: Callable) -> void:
	var ok: bool = true
	var min_ok: bool = true
	for model: String in MODELS:
		var pack: Dictionary = OwnerModels.street_building(model)
		var base: Vector3 = pack["base_size"] as Vector3
		for plot: Vector2 in [Vector2(8, 8), Vector2(16, 16), Vector2(8, 16), Vector2(16, 8)]:
			var f: Dictionary = OwnerBuildingTable.fit(plot.x, plot.y, base, base.y)
			var fp: Vector2 = f["footprint"] as Vector2
			ok = ok and fp.x <= plot.x + 0.001 and fp.y <= plot.y + 0.001
			if plot.x <= 16.0 and plot.y >= 8.0:
				min_ok = min_ok and bool(f["fits"])
	assert_fn.call(ok, "A fitted building never leaves its plot")
	assert_fn.call(min_ok, "Every model fits an 8 m or 16 m plot without shrinking below the minimum scale")
	var tall: Dictionary = OwnerBuildingTable.fit(16.0, 16.0, Vector3(10, 24.9, 10), 200.0)
	assert_fn.call(float(tall["height_scale"]) <= float(tall["scale"]) * 1.31, "Height is stretched only a little")


static func _test_distance(assert_fn: Callable) -> void:
	assert_fn.call(OwnerBuildingTable.tier_for_distance(5.0) == "near" and OwnerBuildingTable.tier_for_distance(80.0) == "mid" and OwnerBuildingTable.tier_for_distance(600.0) == "far", "Near, mid and far by distance")
	var order: Dictionary = {"near": 0, "mid": 1, "far": 2}
	var last: int = 0
	var monotone: bool = true
	for d: int in range(0, 600, 5):
		var t: int = int(order[OwnerBuildingTable.tier_for_distance(float(d))])
		monotone = monotone and t >= last
		last = t
	assert_fn.call(monotone, "Detail never goes up with distance")
	assert_fn.call(OwnerBuildingTable.tier_for_distance(30.0, 0.5) == "mid" and OwnerBuildingTable.tier_for_distance(250.0, 0.5) == "far" and OwnerBuildingTable.tier_for_distance(250.0) == "mid", "Low quality switches to less detail sooner")


static func _test_models(assert_fn: Callable) -> void:
	var few: bool = true
	var cheap_far: bool = true
	var mid_ok: bool = true
	for model: String in MODELS:
		var pack: Dictionary = OwnerModels.street_building(model)
		few = few and (pack["near"] as Mesh).get_surface_count() <= 6 and (pack["mid"] as Mesh).get_surface_count() <= 6
		cheap_far = cheap_far and OwnerModels.triangle_count(pack["far"] as Mesh) <= 24
		mid_ok = mid_ok and int(pack["mid_tris"]) <= 4000 and int(pack["near_tris"]) <= 9500
	assert_fn.call(few, "Each building draws in at most 6 calls per level (the files had 15 to 17)")
	assert_fn.call(cheap_far, "The far box is at most 24 triangles")
	assert_fn.call(mid_ok, "Mid is at most 4,000 and near at most 9,500 triangles")
	# Calm materials: nothing metal, nothing see-through, glass dark.
	var calm: bool = true
	var pack1: Dictionary = OwnerModels.street_building("Street_Row_01")
	for s: int in range((pack1["mid"] as Mesh).get_surface_count()):
		var m: Material = (pack1["mid"] as Mesh).surface_get_material(s)
		if m is BaseMaterial3D:
			var b: BaseMaterial3D = m as BaseMaterial3D
			calm = calm and b.metallic < 0.05 and b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and b.roughness >= 0.1
	assert_fn.call(calm, "Materials are not metal or see-through")
	var glass: Color = OwnerBuildingBake.GLASS_COLOUR
	assert_fn.call(glass.v < 0.15 and OwnerBuildingBake.glass_material().roughness < 0.3, "Window glass is dark with a soft shine")
	var tint_ok: bool = true
	var clearly: int = 0
	for i: int in range(40):
		var c: Color = BuildingView.owner_tint(i)
		var n: Color = BuildingView.owner_tint(i + 1)
		tint_ok = tint_ok and c.v >= 0.75 and c.v <= 1.25
		if absf(c.r - n.r) + absf(c.g - n.g) + absf(c.b - n.b) > 0.12:
			clearly += 1
	assert_fn.call(tint_ok and BuildingView.owner_tint(3) != BuildingView.owner_tint(4), "Tints are never dark or blown out, and neighbours differ")
	assert_fn.call(clearly >= 34, "Neighbouring buildings differ clearly in colour (%d of 40 pairs)" % clearly)


static func _test_layer(assert_fn: Callable) -> void:
	var layer: OwnerBuildingLayer = OwnerBuildingLayer.new()
	var parts: Array = []
	for i: int in range(400):
		var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(float(i % 20) * 12.0, 0.0, float(i / 20) * 12.0))
		parts.append({"id": MODELS[i % 5], "xf": xf, "col": Color.WHITE})
	layer.set_chunk_parts(Vector2i(0, 0), parts)
	layer.commit()
	layer.refresh(Vector3(20.0, 25.0, 20.0), Vector3(0, -1, 0.001).normalized())
	var near: int = int(layer.stats["near"])
	var mid: int = int(layer.stats["mid"])
	var far: int = int(layer.stats["far"])
	assert_fn.call(near > 0 and mid > 0 and far > 0 and near + mid + far == 400, "Close buildings get detail, the rest are boxes (%d/%d/%d)" % [near, mid, far])
	var l: Dictionary = OwnerBuildingTable.lod()
	assert_fn.call(float(layer.stats["near_tris"]) <= float(l["near_tri_budget"]) and float(layer.stats["mid_tris"]) <= float(l["mid_tri_budget"]), "Triangle budgets hold")
	layer.refresh(Vector3(5000.0, 60.0, 5000.0), Vector3(0, -1, 0.001).normalized())
	assert_fn.call(int(layer.stats["near"]) == 0 and int(layer.stats["mid"]) == 0, "Far from the city everything is a box")
	layer.quality_factor = 0.5
	layer.refresh(Vector3(20.0, 25.0, 20.0), Vector3(0, -1, 0.001).normalized())
	assert_fn.call(int(layer.stats["mid"]) + int(layer.stats["near"]) < near + mid, "Low quality draws fewer detailed buildings")
	layer.free()


static func _test_trees(assert_fn: Callable) -> void:
	var ok: bool = true
	for sp: int in range(NatureView.SPECIES_COUNT):
		var pack: Dictionary = OwnerModels.tree_species(sp)
		var h: float = (pack["mid"] as Mesh).get_aabb().size.y
		# Trees are scaled by at most about 1.4 in the game (growth and variation).
		ok = ok and h >= 5.0 and h * 1.4 <= 15.0 + 0.001 and OwnerModels.triangle_count(pack["mid"] as Mesh) <= 1100
	assert_fn.call(ok, "Trees are 5 to 15 m tall and at most 1,100 triangles at their cheaper level")
	var bush: float = (OwnerModels.bush_pair()["mid"] as Mesh).get_aabb().size.y
	assert_fn.call(bush > 0.8 and bush < 1.3, "Bushes are about 1 m")


static func _test_in_city(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.terrain.heights.fill(2.0)
	var view: BuildingView = BuildingView.new()
	view.setup(world)
	var def_r: Dictionary = world.building_registry.get_def("res_l_t1_2x2")
	var def_c: Dictionary = world.building_registry.get_def("com_h_t1_2x2")
	var def_i: Dictionary = world.building_registry.get_def("ind_m_t2_2x2")
	var kinds: Array[Dictionary] = [def_r, def_c, def_i]
	var zones: Array[int] = [Zones.Type.RESIDENTIAL_LOW, Zones.Type.COMMERCIAL_HIGH, Zones.Type.INDUSTRIAL_MEDIUM]
	for i: int in range(3):
		world.lot_subdivider.lots[i + 1] = {"id": i + 1, "origin": Vector2i(4 + i * 6, 4), "size": Vector2i(2, 2), "zone_type": zones[i], "road_tile": Vector2i(4 + i * 6, 6), "facing": Vector2i(0, 1), "building_id": -1}
		world.spawn_building(i + 1, kinds[i], false)
	view.flush_dirty_chunks()
	assert_fn.call(view.get_owner_building_count() == 3, "Homes, shops and industry use the new buildings (%d)" % view.get_owner_building_count())
	# Every new building stands inside its plot, on the ground, facing the road.
	var inside: bool = true
	for p_v: Variant in view._owner_layer._parts_by_chunk.get(Vector2i(0, 0), []) as Array:
		var xf: Transform3D = (p_v as Dictionary)["xf"] as Transform3D
		var pack: Dictionary = OwnerModels.street_building(str((p_v as Dictionary)["id"]))
		var base: Vector3 = pack["base_size"] as Vector3
		var half: Vector2 = Vector2(base.x * xf.basis.x.length(), base.z * xf.basis.z.length()) * 0.5
		inside = inside and absf(xf.origin.y - 2.0) < 0.01 and xf.origin.x - half.x >= 32.0 - 0.01 and xf.origin.z + half.y <= 48.0 + 0.01 and xf.origin.z - half.y >= 32.0 - 0.01 and xf.basis.z.normalized().is_equal_approx(Vector3.BACK)
	assert_fn.call(inside, "New buildings stand flat on the ground, inside their plot, front to the street")
	world.remove_building(1)
	view.flush_dirty_chunks()
	assert_fn.call(view.get_owner_building_count() == 2, "Removing a building removes its new model")
	view.free()


static func _test_singular_model_transform(check: Callable) -> void:
	var root := Node3D.new()
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	root.add_child(part)
	part.transform = Transform3D(Basis.from_scale(Vector3(1, 0, 1)), Vector3.ZERO)
	var mesh: ArrayMesh = OwnerModels._merge_nodes([part], root, Transform3D.IDENTITY)
	var finite: bool = mesh != null
	if mesh != null:
		for n: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]:
			finite = finite and n.is_finite()
	check.call(finite, "Flattened imported mesh keeps finite normals without dropping its geometry")
	root.free()


static func _test_surface_limit(check: Callable) -> void:
	var root := Node3D.new()
	var parts: Array[MeshInstance3D] = []
	var source := BoxMesh.new()
	var count: int = RenderingServer.MAX_MESH_SURFACES + 1
	for i: int in range(count):
		var part := MeshInstance3D.new()
		part.mesh = source
		part.material_override = StandardMaterial3D.new()
		root.add_child(part)
		parts.append(part)
	var merged: ArrayMesh = OwnerModels._merge_nodes(parts, root, Transform3D.IDENTITY)
	check.call(merged != null and merged.get_surface_count() <= RenderingServer.MAX_MESH_SURFACES, "Over-limit imported model stays within surface cap")
	if merged != null:
		check.call(OwnerModels.triangle_count(merged) == OwnerModels.triangle_count(source) * count, "Surface limit fallback preserves every triangle")
	root.free()


static func _test_embedded_texture_cache(check: Callable) -> void:
	OwnerBuildingBake.clear_caches()

	var red_image := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	red_image.fill(Color.RED)
	var blue_image := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	blue_image.fill(Color.BLUE)
	var red := ImageTexture.create_from_image(red_image)
	var blue := ImageTexture.create_from_image(blue_image)
	var a := StandardMaterial3D.new()
	a.albedo_texture = red
	var b := StandardMaterial3D.new()
	b.albedo_texture = blue
	var baked_a: StandardMaterial3D = OwnerBuildingBake.textured_material(a)
	var baked_b: StandardMaterial3D = OwnerBuildingBake.textured_material(b)
	check.call(red.resource_path.is_empty() and blue.resource_path.is_empty() and baked_a != baked_b and baked_a.albedo_texture == red and baked_b.albedo_texture == blue, "Pathless GLB textures do not reuse another building's material")
	check.call(OwnerBuildingBake._average_colour(red) != OwnerBuildingBake._average_colour(blue), "Pathless texture averages stay separate")
	b.albedo_texture = red
	b.normal_texture = blue
	var mapped: StandardMaterial3D = OwnerBuildingBake.textured_material(b)
	check.call(mapped != baked_a and mapped.normal_texture == blue and OwnerBuildingBake.textured_material(b) == mapped, "Different normal maps distinguish otherwise shared materials")

	var uv_arrays: Array = []
	uv_arrays.resize(Mesh.ARRAY_MAX)
	uv_arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ONE])
	OwnerBuildingBake._atlas_colour(red, uv_arrays)
	OwnerBuildingBake._facades["test"] = ShaderMaterial.new()
	assert_fn.call(not OwnerBuildingBake._atlas_images.is_empty() and not OwnerBuildingBake._facades.is_empty(), "Bake caches hold temporary facade and atlas data before clearing")
	OwnerBuildingBake.clear_caches()
	assert_fn.call(OwnerBuildingBake._atlas_images.is_empty() and OwnerBuildingBake._facades.is_empty(), "Clearing model batches releases facade shaders and decoded atlas images")
