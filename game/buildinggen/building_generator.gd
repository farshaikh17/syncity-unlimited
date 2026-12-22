class_name BuildingGenerator
extends RefCounted
## Procedural architectural building generator producing real-scale metric meshes, designed lots, and 3-tier LODs.

const STYLES_PATH: String = "res://data/styles.json"

var _palettes: Dictionary = {}
var _theme_palettes: Dictionary = {} # group -> Array of "#rrggbb"; set while a themed building is built
var _cache: Dictionary = {} # String key -> Dictionary {"full": ArrayMesh, "mid": ArrayMesh, "far": ArrayMesh}


func _init() -> void:
	var f: FileAccess = FileAccess.open(STYLES_PATH, FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			_palettes = (parsed as Dictionary).get("palettes", {}) as Dictionary
	var extra: Dictionary = ModLoader.palettes()
	for group: Variant in extra.keys():
		_palettes[group] = (_palettes.get(group, []) as Array) + (extra[group] as Array)


func get_or_build(style_id: String, sz_tiles: Vector2i, tile_size: float, floors: int, tier: int, variant_bucket: int, abandoned: bool) -> Dictionary:
	var key: String = "%s_%dx%d_%d_%d_%d_%s" % [style_id, sz_tiles.x, sz_tiles.y, floors, tier, variant_bucket, "ab" if abandoned else "ok"]
	var theme: String = ""
	var base_id: String = style_id
	if style_id.contains(":"):
		theme = style_id.get_slice(":", 0)
		base_id = style_id.get_slice(":", 1)
	_theme_palettes = CityThemes.palette_overrides(theme) if not theme.is_empty() else {}
	if _cache.has(key):
		return _cache[key] as Dictionary
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = key.hash()
	var seed_f: float = rng.randf()
	var lw: float = float(sz_tiles.x) * tile_size
	var ld: float = float(sz_tiles.y) * tile_size

	var st_full: SurfaceTool = SurfaceTool.new()
	st_full.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_mid: SurfaceTool = SurfaceTool.new()
	st_mid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_far: SurfaceTool = SurfaceTool.new()
	st_far.begin(Mesh.PRIMITIVE_TRIANGLES)

	var tinted: bool = theme.begins_with("mono")
	BuildingMeshOps.glass_kind = BuildingMeshOps.MAT_GLASS_TINTED if tinted else BuildingMeshOps.MAT_GLASS
	BuildingMeshOps.glass_tint = Color(str((_theme_palettes["glass"] as Array)[0])) if tinted and _theme_palettes.has("glass") else Color(0, 0, 0, 0)
	var themed: bool = not theme.is_empty() and ThemeLooks.build(theme, base_id, [st_full, st_mid, st_far] as Array[SurfaceTool], lw, ld, floors, tier, variant_bucket, rng, seed_f, abandoned)
	match "" if themed else base_id:
		"":
			pass
		"bungalow":
			_gen_bungalow(st_full, st_mid, st_far, lw, ld, tier, rng, seed_f, abandoned)
		"suburban":
			_gen_suburban(st_full, st_mid, st_far, lw, ld, tier, rng, seed_f, abandoned)
		"row_house":
			_gen_row_house(st_full, st_mid, st_far, lw, ld, floors, tier, rng, seed_f, abandoned)
		"walkup":
			_gen_walkup(st_full, st_mid, st_far, lw, ld, floors, tier, rng, seed_f, abandoned)
		"main_street_shop":
			_gen_shop(st_full, st_mid, st_far, lw, ld, floors, tier, rng, seed_f, abandoned)
		"convenience_store":
			_gen_convenience(st_full, st_mid, st_far, lw, ld, rng, seed_f, abandoned)
		"office_1930s":
			_gen_office_1930s(st_full, st_mid, st_far, lw, ld, floors, rng, seed_f, abandoned)
		"office_glass":
			_gen_office_glass(st_full, st_mid, st_far, lw, ld, floors, rng, seed_f, abandoned)
		"farm", "heavy_works", "tech_campus", "condo_tower":
			ZoneLooks.build(base_id, [st_full, st_mid, st_far] as Array[SurfaceTool], lw, ld, floors, rng, seed_f, abandoned)
		_:
			_gen_industrial(st_full, st_mid, st_far, lw, ld, floors, rng, seed_f, abandoned)

	BuildingMeshOps.glass_kind = BuildingMeshOps.MAT_GLASS
	BuildingMeshOps.glass_tint = Color(0, 0, 0, 0)
	var pack: Dictionary = {
		"full": st_full.commit(),
		"mid": st_mid.commit(),
		"far": st_far.commit(),
	}
	_cache[key] = pack
	return pack


## The look of one building: "base" for the classic style, or "theme:base" when the city (or its district) has a theme.
static func pick_style_for_building(b: Dictionary) -> String:
	var base: String = _pick_base_style(b)
	var theme: String = str(b.get("theme", ""))
	return base if theme.is_empty() else "%s:%s" % [theme, base]


static func _pick_base_style(b: Dictionary) -> String:
	var district_look: String = DistrictsSystem.style_override(b)
	if not district_look.is_empty():
		return district_look
	var cat: int = int(b.get("zone_cat", Zones.Category.RESIDENTIAL))
	var den: int = int(b.get("density", 1))
	var tier: int = int(b.get("tier", 1))
	var bid: int = int(b.get("id", 1))
	var sz: Vector2i = b.get("size", Vector2i(2, 2)) as Vector2i
	match str(b.get("kind", "")):
		"farming":
			return "farm"
		"heavy":
			return "heavy_works"
		"high_tech":
			return "tech_campus"
		"row":
			return "row_house"
		"flats":
			return "walkup"
		"tower":
			return "walkup" if bid % 4 == 0 and tier < 3 else "condo_tower"
		"offices":
			return "office_1930s" if bid % 3 == 0 else "office_glass"
		"shops":
			if den >= 3:
				return "condo_tower" if bid % 3 == 0 else "office_1930s"
	if cat == Zones.Category.RESIDENTIAL:
		if den <= 1:
			if sz.x == 1 or sz.y == 1:
				return "row_house" if (bid % 2 == 0) else "bungalow"
			if tier == 1:
				return "bungalow" if (bid % 2 == 0) else "suburban"
			return "suburban"
		elif den == 2:
			return "row_house" if (bid % 3 == 0) else "walkup"
		else:
			return "office_glass" if (tier >= 3 and bid % 3 == 0) else "walkup"
	elif cat == Zones.Category.COMMERCIAL:
		if den <= 1:
			return "convenience_store" if (bid % 3 == 0) else "main_street_shop"
		elif den == 2:
			return "office_1930s" if (bid % 2 == 0) else "main_street_shop"
		else:
			return "office_1930s" if (bid % 2 == 0) else "office_glass"
	return "industrial"


static func floors_for_building(b: Dictionary, p_style_id: String) -> int:
	var style_id: String = p_style_id.get_slice(":", 1) if p_style_id.contains(":") else p_style_id
	var h_m: float = float(b.get("height_m", 6.5))
	var sz: Vector2i = b.get("size", Vector2i(2, 2)) as Vector2i
	var max_span: int = maxi(sz.x, sz.y)
	match style_id:
		"bungalow": return 1
		"suburban": return 2
		"convenience_store": return 1
		"row_house": return clampi(roundi(h_m / 3.0), 2, 4)
		"condo_tower": return clampi(roundi(h_m / 3.3), 8, 26)
		"walkup": return clampi(roundi(h_m / 3.0), 3, 14 if max_span <= 2 else 16)
		"main_street_shop": return clampi(roundi((h_m - 1.5) / 3.2), 2, 5)
		"office_1930s": return clampi(roundi(h_m / 3.6), 6, 16 if max_span <= 2 else 22)
		"office_glass": return clampi(roundi(h_m / 3.6), 5, 14 if max_span <= 2 else 21)
		_: return clampi(roundi(h_m / 4.2), 1, 5)


func _gen_bungalow(sf: SurfaceTool, sm: SurfaceTool, sfar: SurfaceTool, lw: float, ld: float, tier: int, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> void:
	var hw: float = clampf(lw * rng.randf_range(0.58, 0.72), 5.6, lw - 1.8)
	var hd: float = clampf(ld * rng.randf_range(0.52, 0.65), 5.4, ld - 2.6)
	var h: float = 3.25
	var use_brick: bool = rng.randf() < 0.25
	var mat_w: float = BuildingMeshOps.MAT_BRICK if use_brick else BuildingMeshOps.MAT_WALL
	var wall: Color = _pal("brick" if use_brick else "siding", rng, abandoned)
	var roof: Color = _pal("roof_pitch", rng, abandoned)
	var trim: Color = Color(0.78, 0.76, 0.71)
	var z_off: float = -0.6
	BuildingLotBuilder.add_residential_lot(sf, lw, ld, hw, hd, tier, rng, seed_f, abandoned)
	BuildingMeshOps.add_box(sf, Vector3(0.0, h * 0.5, z_off), Vector3(hw, h, hd), wall, mat_w, 0.0, seed_f, BuildingMeshOps.MAT_ROOF)
	# Base foundation plinth
	BuildingMeshOps.add_box(sf, Vector3(0.0, 0.20, z_off), Vector3(hw + 0.16, 0.40, hd + 0.16), Color(0.48, 0.46, 0.43), BuildingMeshOps.MAT_STONE, 0.0, seed_f)
	if rng.randf() < 0.6:
		BuildingMeshOps.add_gable_roof(sf, Vector3(0.0, h, z_off), hw, hd, 2.25, roof, wall, mat_w, 0.0, seed_f)
		if rng.randf() < 0.5:
			BuildingMeshOps.add_dormer(sf, Vector3(0.0, h + 0.75, z_off + hd * 0.26), 2.1, 1.35, 1.9, wall, roof, mat_w, 0.0, seed_f)
	else:
		BuildingMeshOps.add_hip_roof(sf, Vector3(0.0, h, z_off), hw, hd, 2.35, roof, 0.0, seed_f)
	# Front covered porch with slim posts + steps
	var pw: float = hw * 0.64
	var pz: float = z_off + hd * 0.5 + 1.15
	BuildingMeshOps.add_box(sf, Vector3(0.0, 0.20, pz), Vector3(pw, 0.40, 2.3), Color(0.50, 0.42, 0.34), BuildingMeshOps.MAT_TRIM, 0.0, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(0.0, 2.48, pz + 0.06), Vector3(pw + 0.26, 0.16, 2.45), roof, BuildingMeshOps.MAT_ROOF, 0.0, seed_f, BuildingMeshOps.MAT_ROOF)
	for sx: float in [-pw * 0.44, pw * 0.44]:
		BuildingMeshOps.add_box(sf, Vector3(sx, 1.42, pz + 0.96), Vector3(0.16, 2.05, 0.16), trim, BuildingMeshOps.MAT_TRIM, 0.0, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(0.0, 1.08, z_off + hd * 0.5 + 0.06), Vector3(1.05, 2.12, 0.14), _pal("awning", rng, abandoned).darkened(0.15), BuildingMeshOps.MAT_TRIM, 0.0, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(-hw * 0.28, h + 1.65, z_off - hd * 0.15), Vector3(0.76, 2.3, 0.76), Color(0.50, 0.29, 0.22), BuildingMeshOps.MAT_BRICK, 0.0, seed_f, BuildingMeshOps.MAT_TRIM)
	_emit_mid_far(sm, sfar, Vector3(0.0, 0.0, z_off), hw, hd, h, 2.1, wall, roof, mat_w, 0.0, seed_f, true)


func _gen_suburban(sf: SurfaceTool, sm: SurfaceTool, sfar: SurfaceTool, lw: float, ld: float, tier: int, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> void:
	var hw: float = clampf(lw * rng.randf_range(0.60, 0.76), 7.2, lw - 1.6)
	var hd: float = clampf(ld * rng.randf_range(0.48, 0.62), 6.8, ld - 3.2)
	var h: float = 6.0
	var use_brick: bool = rng.randf() < 0.48
	var mat_w: float = BuildingMeshOps.MAT_BRICK if use_brick else BuildingMeshOps.MAT_WALL
	var wall: Color = _pal("brick" if use_brick else "siding", rng, abandoned)
	var roof: Color = _pal("roof_pitch", rng, abandoned)
	var g_side: float = 1.0 if rng.randf() < 0.5 else -1.0
	var z_off: float = -0.7
	var main_x: float = -g_side * 0.75
	BuildingLotBuilder.add_residential_lot(sf, lw, ld, hw, hd, tier, rng, seed_f, abandoned, g_side)
	BuildingMeshOps.add_box(sf, Vector3(main_x, h * 0.5, z_off), Vector3(hw * 0.78, h, hd), wall, mat_w, 0.0, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(sf, Vector3(main_x, 0.22, z_off), Vector3(hw * 0.78 + 0.16, 0.44, hd + 0.16), Color(0.46, 0.44, 0.41), BuildingMeshOps.MAT_STONE, 0.0, seed_f)
	if rng.randf() < 0.65:
		BuildingMeshOps.add_gable_roof(sf, Vector3(main_x, h, z_off), hw * 0.78, hd, 2.75, roof, wall, mat_w, 0.0, seed_f)
		if rng.randf() < 0.55:
			BuildingMeshOps.add_dormer(sf, Vector3(main_x, h + 0.9, z_off + hd * 0.26), 2.2, 1.45, 2.0, wall, roof, mat_w, 0.0, seed_f)
	else:
		BuildingMeshOps.add_hip_roof(sf, Vector3(main_x, h, z_off), hw * 0.78, hd, 2.85, roof, 0.0, seed_f)
	# Attached side garage + paneled overhead door facing +Z driveway
	var gx: float = g_side * (hw * 0.36)
	BuildingMeshOps.add_box(sf, Vector3(gx, 1.6, z_off + 0.8), Vector3(3.6, 3.2, 5.8), wall.darkened(0.04), mat_w, 0.0, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_garage_door(sf, Vector3(gx, 1.25, z_off + 3.74), 2.8, 2.2, 0.0, seed_f)
	BuildingMeshOps.add_hip_roof(sf, Vector3(gx, 3.2, z_off + 0.8), 3.6, 5.8, 1.35, roof, 0.0, seed_f)
	# Entry portico & front door
	var px: float = main_x
	BuildingMeshOps.add_box(sf, Vector3(px, 2.75, z_off + hd * 0.5 + 0.8), Vector3(2.6, 0.20, 1.6), Color(0.76, 0.74, 0.70), BuildingMeshOps.MAT_TRIM, 0.0, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(px - 1.05, 1.35, z_off + hd * 0.5 + 1.45), Vector3(0.16, 2.7, 0.16), Color(0.80, 0.78, 0.74), BuildingMeshOps.MAT_TRIM, 0.0, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(px + 1.05, 1.35, z_off + hd * 0.5 + 1.45), Vector3(0.16, 2.7, 0.16), Color(0.80, 0.78, 0.74), BuildingMeshOps.MAT_TRIM, 0.0, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(px, 1.10, z_off + hd * 0.5 + 0.06), Vector3(1.10, 2.15, 0.14), Color(0.32, 0.20, 0.16), BuildingMeshOps.MAT_TRIM, 0.0, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(main_x - g_side * hw * 0.20, h + 1.9, z_off - 0.5), Vector3(0.82, 2.5, 0.82), Color(0.48, 0.27, 0.21), BuildingMeshOps.MAT_BRICK, 0.0, seed_f, BuildingMeshOps.MAT_TRIM)
	_emit_mid_far(sm, sfar, Vector3(0.0, 0.0, z_off), hw, hd, h, 2.5, wall, roof, mat_w, 0.0, seed_f, true)


func _gen_row_house(sf: SurfaceTool, sm: SurfaceTool, sfar: SurfaceTool, lw: float, ld: float, floors: int, tier: int, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> void:
	var h: float = float(floors) * 3.0
	var count: int = maxi(1, int(lw / 6.0))
	var unit_w: float = (lw - 0.4) / float(count)
	var hd: float = clampf(ld * 0.72, 6.2, ld - 2.0)
	var roof: Color = _pal("roof_flat", rng, abandoned)
	var first_wall: Color = _pal("brick", rng, abandoned)
	BuildingLotBuilder.add_residential_lot(sf, lw, ld, lw - 0.4, hd, tier, rng, seed_f, abandoned)
	for i: int in range(count):
		var ux: float = -lw * 0.5 + 0.2 + (float(i) + 0.5) * unit_w
		var w_col: Color = first_wall if i == 0 else _pal("brick" if i % 2 == 0 else "render", rng, abandoned)
		var m_id: float = BuildingMeshOps.MAT_BRICK if i % 2 == 0 else BuildingMeshOps.MAT_WALL
		var h_i: float = h + float(i % 2) * 0.55
		BuildingMeshOps.add_box(sf, Vector3(ux, h_i * 0.5, 0.4), Vector3(unit_w - 0.08, h_i, hd), w_col, m_id, 0.0, seed_f + float(i) * 0.13, BuildingMeshOps.MAT_ROOF)
		# Projecting cornice band & parapet
		BuildingMeshOps.add_box(sf, Vector3(ux, h_i - 0.16, 0.4 + hd * 0.5 + 0.16), Vector3(unit_w, 0.34, 0.38), Color(0.76, 0.73, 0.68), BuildingMeshOps.MAT_STONE, 0.0, seed_f)
		BuildingMeshOps.add_parapet_roof(sf, Vector3(ux, h_i, 0.4), unit_w - 0.08, hd, roof, Color(0.74, 0.71, 0.66), 0.80, 0.0, seed_f)
		if i % 2 == 0:
			BuildingMeshOps.add_box(sf, Vector3(ux - unit_w * 0.16, h_i * 0.48, 0.4 + hd * 0.5 + 0.42), Vector3(unit_w * 0.44, h_i * 0.70, 0.84), w_col.darkened(0.03), m_id, 0.0, seed_f, BuildingMeshOps.MAT_TRIM)
		# Front stoop steps + door
		BuildingMeshOps.add_box(sf, Vector3(ux + unit_w * 0.2, 0.35, 0.4 + hd * 0.5 + 0.65), Vector3(1.6, 0.7, 1.3), Color(0.56, 0.54, 0.50), BuildingMeshOps.MAT_STONE, 0.0, seed_f)
		BuildingMeshOps.add_box(sf, Vector3(ux + unit_w * 0.2, 1.75, 0.4 + hd * 0.5 + 0.06), Vector3(1.02, 2.1, 0.14), Color(0.24, 0.28, 0.22), BuildingMeshOps.MAT_TRIM, 0.0, seed_f)
	_emit_mid_far(sm, sfar, Vector3(0.0, 0.0, 0.4), lw - 0.4, hd, h, 0.6, first_wall, roof, BuildingMeshOps.MAT_BRICK, 0.0, seed_f, false)


func _gen_walkup(sf: SurfaceTool, sm: SurfaceTool, sfar: SurfaceTool, lw: float, ld: float, floors: int, tier: int, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> void:
	var hw: float = clampf(lw * 0.84, 7.0, lw - 1.2)
	var hd: float = clampf(ld * 0.76, 7.0, ld - 1.6)
	var h: float = float(floors) * 3.0
	var use_brick: bool = rng.randf() < 0.58
	var mat_w: float = BuildingMeshOps.MAT_BRICK if use_brick else BuildingMeshOps.MAT_WALL
	var wall: Color = _pal("brick" if use_brick else "render", rng, abandoned)
	var roof: Color = _pal("roof_flat", rng, abandoned)
	var style_c: float = 0.0 if floors <= 4 else 0.45
	BuildingLotBuilder.add_residential_lot(sf, lw, ld, hw, hd, tier, rng, seed_f, abandoned)
	BuildingMeshOps.add_box(sf, Vector3(0.0, h * 0.5, 0.0), Vector3(hw, h, hd), wall, mat_w, style_c, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(sf, Vector3(0.0, h - 0.20, hd * 0.5 + 0.22), Vector3(hw + 0.4, 0.40, 0.48), Color(0.74, 0.71, 0.66), BuildingMeshOps.MAT_STONE, style_c, seed_f)
	BuildingMeshOps.add_parapet_roof(sf, Vector3(0.0, h, 0.0), hw, hd, roof, Color(0.72, 0.70, 0.65), 0.95, style_c, seed_f)
	var bal_n: int = maxi(1, int(hw / 5.5))
	for f: int in range(1, mini(floors, 12)):
		var by: float = float(f) * 3.0 + 0.1
		for bi: int in range(bal_n):
			var bx: float = -hw * 0.34 + float(bi) * (hw * 0.68 / float(maxi(1, bal_n - 1))) if bal_n > 1 else 0.0
			BuildingMeshOps.add_box(sf, Vector3(bx, by, hd * 0.5 + 0.55), Vector3(2.8, 0.16, 1.1), Color(0.60, 0.58, 0.55), BuildingMeshOps.MAT_STONE, style_c, seed_f)
			BuildingMeshOps.add_box(sf, Vector3(bx, by + 0.52, hd * 0.5 + 1.04), Vector3(2.8, 0.92, 0.10), Color(0.22, 0.23, 0.25), BuildingMeshOps.MAT_TRIM, style_c, seed_f)
	# Rooftop wooden water tower OR mechanical penthouse + HVAC
	if floors >= 5 and rng.randf() < 0.65:
		BuildingMeshOps.add_water_tower(sf, Vector3(hw * 0.24, h + 0.15, -hd * 0.22), style_c, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(-hw * 0.22, h + 1.3, -hd * 0.2), Vector3(3.2, 2.4, 2.8), Color(0.54, 0.52, 0.49), BuildingMeshOps.MAT_STONE, style_c, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_hvac_unit(sf, Vector3(hw * 0.14, h + 0.20, hd * 0.20), seed_f, style_c)
	_emit_mid_far(sm, sfar, Vector3.ZERO, hw, hd, h, 0.8, wall, roof, mat_w, style_c, seed_f, false)


func _gen_shop(sf: SurfaceTool, sm: SurfaceTool, sfar: SurfaceTool, lw: float, ld: float, floors: int, _tier: int, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> void:
	var hw: float = clampf(lw * 0.90, 6.2, lw - 0.6)
	var hd: float = clampf(ld * 0.78, 6.0, ld - 1.4)
	var h: float = 4.5 + float(maxi(1, floors - 1)) * 3.0
	var wall: Color = _pal("brick" if rng.randf() < 0.5 else "render", rng, abandoned)
	var mat_w: float = BuildingMeshOps.MAT_BRICK if wall.r > wall.b + 0.15 else BuildingMeshOps.MAT_WALL
	var awn: Color = _pal("awning", rng, abandoned)
	var roof: Color = _pal("roof_flat", rng, abandoned)
	BuildingLotBuilder.add_shop_lot(sf, lw, ld, false, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(0.0, h * 0.5, -0.3), Vector3(hw, h, hd), wall, mat_w, 0.45, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(sf, Vector3(0.0, h - 0.18, -0.3 + hd * 0.5 + 0.2), Vector3(hw + 0.36, 0.36, 0.44), Color(0.76, 0.73, 0.68), BuildingMeshOps.MAT_STONE, 0.45, seed_f)
	BuildingMeshOps.add_parapet_roof(sf, Vector3(0.0, h, -0.3), hw, hd, roof, Color(0.76, 0.73, 0.68), 0.78, 0.45, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(0.0, 3.65, -0.3 + hd * 0.5 + 0.95), Vector3(hw * 0.94, 0.24, 1.9), awn, BuildingMeshOps.MAT_TRIM, 0.45, seed_f, BuildingMeshOps.MAT_TRIM)
	BuildingMeshOps.add_hvac_unit(sf, Vector3(hw * 0.22, h + 0.20, -0.3 - hd * 0.16), seed_f, 0.45)
	if not abandoned:
		BuildingMeshOps.add_box(sf, Vector3(0.0, 4.25, -0.3 + hd * 0.5 + 0.16), Vector3(hw * 0.70, 0.60, 0.18), awn.lightened(0.18), BuildingMeshOps.MAT_SIGN, 0.45, seed_f)
	_emit_mid_far(sm, sfar, Vector3(0.0, 0.0, -0.3), hw, hd, h, 0.7, wall, roof, mat_w, 0.45, seed_f, false)


func _gen_convenience(sf: SurfaceTool, sm: SurfaceTool, sfar: SurfaceTool, lw: float, ld: float, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> void:
	var hw: float = clampf(lw * 0.88, 6.2, lw - 0.8)
	var hd: float = clampf(ld * 0.48, 5.2, ld - 4.0)
	var h: float = 4.6
	var wall: Color = _pal("render", rng, abandoned)
	var awn: Color = _pal("awning", rng, abandoned)
	var roof: Color = _pal("roof_flat", rng, abandoned)
	BuildingLotBuilder.add_shop_lot(sf, lw, ld, true, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(0.0, h * 0.5, -ld * 0.20), Vector3(hw, h, hd), wall, BuildingMeshOps.MAT_WALL, 0.45, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(sf, Vector3(0.0, 4.15, -ld * 0.20 + hd * 0.5 + 0.15), Vector3(hw + 0.2, 0.85, 0.35), awn, BuildingMeshOps.MAT_TRIM, 0.45, seed_f)
	BuildingMeshOps.add_parapet_roof(sf, Vector3(0.0, h, -ld * 0.20), hw, hd, roof, awn, 0.6, 0.45, seed_f)
	BuildingMeshOps.add_hvac_unit(sf, Vector3(0.0, h + 0.20, -ld * 0.20), seed_f, 0.45)
	if not abandoned:
		# Roadside framed lightbox sign pylon
		BuildingMeshOps.add_box(sf, Vector3(-lw * 0.38, 2.2, ld * 0.40), Vector3(0.28, 4.4, 0.28), Color(0.26, 0.27, 0.29), BuildingMeshOps.MAT_TRIM, 0.45, seed_f)
		BuildingMeshOps.add_box(sf, Vector3(-lw * 0.38, 4.5, ld * 0.40), Vector3(1.96, 1.24, 0.28), Color(0.22, 0.24, 0.26), BuildingMeshOps.MAT_TRIM, 0.45, seed_f)
		BuildingMeshOps.add_box(sf, Vector3(-lw * 0.38, 4.5, ld * 0.40 + 0.16), Vector3(1.66, 0.94, 0.06), awn.lightened(0.18), BuildingMeshOps.MAT_SIGN, 0.45, seed_f)
		BuildingMeshOps.add_box(sf, Vector3(-lw * 0.38, 4.5, ld * 0.40 - 0.16), Vector3(1.66, 0.94, 0.06), awn.lightened(0.18), BuildingMeshOps.MAT_SIGN, 0.45, seed_f)
	_emit_mid_far(sm, sfar, Vector3(0.0, 0.0, -ld * 0.20), hw, hd, h, 0.5, wall, roof, BuildingMeshOps.MAT_WALL, 0.45, seed_f, false)


func _gen_office_1930s(sf: SurfaceTool, sm: SurfaceTool, sfar: SurfaceTool, lw: float, ld: float, floors: int, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> void:
	var hw: float = clampf(lw * 0.88, 10.0, lw - 1.0)
	var hd: float = clampf(ld * 0.88, 10.0, ld - 1.0)
	var total_h: float = float(floors) * 3.6
	var wall: Color = _pal("stone" if rng.randf() < 0.6 else "brick", rng, abandoned)
	var mat_w: float = BuildingMeshOps.MAT_STONE if wall.r < wall.g + 0.12 else BuildingMeshOps.MAT_BRICK
	var roof: Color = _pal("roof_flat", rng, abandoned)
	var h1: float = total_h * 0.35
	var h2: float = total_h * 0.40
	var h3: float = total_h * 0.25
	BuildingLotBuilder.add_office_plaza(sf, lw, ld, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(0.0, h1 * 0.5, 0.0), Vector3(hw, h1, hd), wall, mat_w, 0.85, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(sf, Vector3(0.0, h1 + 0.12, 0.0), Vector3(hw + 0.45, 0.45, hd + 0.45), wall.lightened(0.08), BuildingMeshOps.MAT_STONE, 0.85, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(sf, Vector3(0.0, h1 + h2 * 0.5, 0.0), Vector3(hw * 0.80, h2, hd * 0.80), wall.lightened(0.03), mat_w, 0.85, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(sf, Vector3(0.0, h1 + h2 + 0.12, 0.0), Vector3(hw * 0.80 + 0.4, 0.42, hd * 0.80 + 0.4), wall.lightened(0.10), BuildingMeshOps.MAT_STONE, 0.85, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(sf, Vector3(0.0, h1 + h2 + h3 * 0.5, 0.0), Vector3(hw * 0.58, h3, hd * 0.58), wall.lightened(0.06), mat_w, 0.85, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_parapet_roof(sf, Vector3(0.0, total_h, 0.0), hw * 0.58, hd * 0.58, roof, wall.lightened(0.1), 1.0, 0.85, seed_f)
	# Corner art-deco vertical piers
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			BuildingMeshOps.add_box(sf, Vector3(sx * hw * 0.48, h1 * 0.5, sz * hd * 0.48), Vector3(0.95, h1 + 0.5, 0.95), wall.lightened(0.05), BuildingMeshOps.MAT_STONE, 0.85, seed_f)
	BuildingMeshOps.add_oct_prism(sf, Vector3(0.0, total_h + 0.15, 0.0), 1.6, 2.2, 8, wall.lightened(0.1), BuildingMeshOps.MAT_STONE, 0.85, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(sf, Vector3(0.0, total_h + 4.9, 0.0), Vector3(0.36, 5.8, 0.36), Color(0.56, 0.57, 0.59), BuildingMeshOps.MAT_TRIM, 0.85, seed_f)
	_emit_mid_far(sm, sfar, Vector3.ZERO, hw * 0.82, hd * 0.82, total_h * 0.92, 0.8, wall, roof, mat_w, 0.85, seed_f, false)


func _gen_office_glass(sf: SurfaceTool, sm: SurfaceTool, sfar: SurfaceTool, lw: float, ld: float, floors: int, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> void:
	var hw: float = clampf(lw * 0.86, 10.0, lw - 1.2)
	var hd: float = clampf(ld * 0.86, 10.0, ld - 1.2)
	var total_h: float = float(floors) * 3.6
	var glass: Color = _pal("glass", rng, abandoned)
	var stone: Color = _pal("stone", rng, abandoned)
	var roof: Color = _pal("roof_flat", rng, abandoned)
	var pod_h: float = minf(9.0, total_h * 0.25)
	BuildingLotBuilder.add_office_plaza(sf, lw, ld, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(0.0, pod_h * 0.5, 0.0), Vector3(hw, pod_h, hd), stone, BuildingMeshOps.MAT_STONE, 0.85, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(sf, Vector3(0.0, pod_h + (total_h - pod_h) * 0.5, 0.0), Vector3(hw * 0.78, total_h - pod_h, hd * 0.78), glass, BuildingMeshOps.MAT_GLASS, 0.85, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_parapet_roof(sf, Vector3(0.0, total_h, 0.0), hw * 0.78, hd * 0.78, roof, Color(0.28, 0.31, 0.34), 1.15, 0.85, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(0.0, total_h + 1.85, 0.0), Vector3(hw * 0.38, 3.3, hd * 0.38), Color(0.38, 0.40, 0.43), BuildingMeshOps.MAT_TRIM, 0.85, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(sf, Vector3(hw * 0.14, total_h + 5.6, -hd * 0.14), Vector3(0.22, 4.4, 0.22), Color(0.55, 0.56, 0.58), BuildingMeshOps.MAT_TRIM, 0.85, seed_f)
	_emit_mid_far(sm, sfar, Vector3.ZERO, hw * 0.78, hd * 0.78, total_h, 0.8, glass, roof, BuildingMeshOps.MAT_GLASS, 0.85, seed_f, false)


func _gen_industrial(sf: SurfaceTool, sm: SurfaceTool, sfar: SurfaceTool, lw: float, ld: float, floors: int, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> void:
	var hw: float = clampf(lw * 0.86, 8.0, lw - 1.2)
	var hd: float = clampf(ld * 0.76, 8.0, ld - 1.8)
	var h: float = maxf(6.5, float(floors) * 3.8)
	var wall: Color = Color(0.50, 0.49, 0.46) if not abandoned else Color(0.32, 0.31, 0.29)
	if rng.randf() < 0.45:
		wall = _pal("brick", rng, abandoned).darkened(0.10)
	var roof: Color = Color(0.34, 0.35, 0.36)
	BuildingLotBuilder.add_industrial_yard(sf, lw, ld, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(0.0, h * 0.5, -0.5), Vector3(hw, h, hd), wall, BuildingMeshOps.MAT_STONE, 1.0, seed_f, BuildingMeshOps.MAT_ROOF)
	var bays: int = maxi(2, int(hw / 5.5))
	var bw: float = hw / float(bays)
	for i: int in range(bays):
		var bx: float = -hw * 0.5 + (float(i) + 0.5) * bw
		BuildingMeshOps.add_gable_roof(sf, Vector3(bx, h, -0.5), bw * 0.96, hd, 1.65, roof, wall, BuildingMeshOps.MAT_STONE, 1.0, seed_f, 0.1)
	if floors >= 2 or rng.randf() < 0.55:
		BuildingMeshOps.add_oct_prism(sf, Vector3(hw * 0.32, h, -hd * 0.25), 0.78, 10.0, 8, Color(0.42, 0.40, 0.38), BuildingMeshOps.MAT_BRICK, 1.0, seed_f, BuildingMeshOps.MAT_TRIM)
		BuildingMeshOps.add_oct_prism(sf, Vector3(hw * 0.32, h + 9.2, -hd * 0.25), 0.86, 0.75, 8, Color(0.72, 0.26, 0.20), BuildingMeshOps.MAT_TRIM, 1.0, seed_f)
	if rng.randf() < 0.55:
		BuildingMeshOps.add_oct_prism(sf, Vector3(-hw * 0.30, 0.05, -0.5), 1.6, h * 0.92, 10, Color(0.60, 0.61, 0.62), BuildingMeshOps.MAT_TRIM, 1.0, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(-hw * 0.22, 1.8, -0.5 + hd * 0.5 + 0.08), Vector3(3.2, 3.6, 0.14), Color(0.28, 0.30, 0.32), BuildingMeshOps.MAT_TRIM, 1.0, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(hw * 0.22, 1.8, -0.5 + hd * 0.5 + 0.08), Vector3(3.2, 3.6, 0.14), Color(0.28, 0.30, 0.32), BuildingMeshOps.MAT_TRIM, 1.0, seed_f)
	BuildingMeshOps.add_box(sf, Vector3(0.0, 3.9, -0.5 + hd * 0.5 + 0.85), Vector3(hw * 0.78, 0.22, 1.7), Color(0.36, 0.37, 0.39), BuildingMeshOps.MAT_TRIM, 1.0, seed_f, BuildingMeshOps.MAT_ROOF)
	_emit_mid_far(sm, sfar, Vector3(0.0, 0.0, -0.5), hw, hd, h, 1.2, wall, roof, BuildingMeshOps.MAT_STONE, 1.0, seed_f, false)


func _emit_mid_far(sm: SurfaceTool, sfar: SurfaceTool, base: Vector3, hw: float, hd: float, h: float, roof_h: float, wall: Color, roof: Color, mat_w: float, style_c: float, seed_f: float, pitched: bool) -> void:
	BuildingMeshOps.add_box(sm, base + Vector3(0.0, h * 0.5, 0.0), Vector3(hw, h, hd), wall, mat_w, style_c, seed_f, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(sfar, base + Vector3(0.0, h * 0.5, 0.0), Vector3(hw, h, hd), wall, mat_w, style_c, seed_f, BuildingMeshOps.MAT_ROOF)
	if pitched:
		BuildingMeshOps.add_gable_roof(sm, base + Vector3(0.0, h, 0.0), hw, hd, roof_h, roof, wall, mat_w, style_c, seed_f, 0.2)
		BuildingMeshOps.add_gable_roof(sfar, base + Vector3(0.0, h, 0.0), hw, hd, roof_h, roof, wall, mat_w, style_c, seed_f, 0.1)
	else:
		BuildingMeshOps.add_box(sm, base + Vector3(0.0, h + 0.2, 0.0), Vector3(hw, 0.4, hd), roof, BuildingMeshOps.MAT_ROOF, style_c, seed_f, BuildingMeshOps.MAT_ROOF)
		BuildingMeshOps.add_box(sfar, base + Vector3(0.0, h + 0.15, 0.0), Vector3(hw, 0.3, hd), roof, BuildingMeshOps.MAT_ROOF, style_c, seed_f, BuildingMeshOps.MAT_ROOF)


func _pal(group: String, rng: RandomNumberGenerator, abandoned: bool) -> Color:
	var arr: Array = (_theme_palettes[group] if _theme_palettes.has(group) else _palettes.get(group, ["#9a958b"])) as Array
	var hex: String = str(arr[rng.randi_range(0, arr.size() - 1)])
	var col: Color = Color(hex)
	if abandoned:
		col = col.lerp(Color(0.28, 0.27, 0.25), 0.52)
	return col
