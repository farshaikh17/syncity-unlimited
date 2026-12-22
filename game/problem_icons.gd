class_name ProblemIcons
extends Node3D
## Compact billboarded icon badges above buildings lacking power, water, or jobs (clustered/hidden far out).

var sim_world: SimWorld
var _mmis: Dictionary = {} # String kind -> MultiMeshInstance3D
var _total_icons: int = 0


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_nodes()
	if not sim_world.month_passed.is_connected(_on_month):
		sim_world.month_passed.connect(_on_month)
	if not sim_world.utilities_changed.is_connected(rebuild):
		sim_world.utilities_changed.connect(rebuild)
	if not sim_world.building_removed.is_connected(_on_bld_removed):
		sim_world.building_removed.connect(_on_bld_removed)
	rebuild()


func _on_month(_m: int, _t: int) -> void:
	rebuild()


func _on_bld_removed(_id: int) -> void:
	rebuild()


func rebuild() -> void:
	if sim_world == null:
		return
	_ensure_nodes()
	var buckets: Dictionary = {"power": [], "water": [], "jobs": [], "abandoned": []}
	var ts: float = sim_world.terrain.tile_size
	_total_icons = 0

	for b_v: Variant in sim_world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var kind: String = _problem_kind(b)
		if kind.is_empty():
			continue
		var origin: Vector2i = b["origin"] as Vector2i
		var sz: Vector2i = b["size"] as Vector2i
		var cx: float = (float(origin.x) + float(sz.x) * 0.5) * ts
		var cz: float = (float(origin.y) + float(sz.y) * 0.5) * ts
		var gy: float = maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level)
		var top_y: float = gy + float(b.get("height_m", 6.0)) + 2.2
		(buckets[kind] as Array).append(Vector3(cx, top_y, cz))
		_total_icons += 1

	for kind_v: Variant in buckets.keys():
		var list: Array = buckets[kind_v] as Array
		var mmi: MultiMeshInstance3D = _mmis[str(kind_v)] as MultiMeshInstance3D
		var mm: MultiMesh = mmi.multimesh
		mm.instance_count = list.size()
		for i: int in range(list.size()):
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, list[i] as Vector3))


func get_icon_count() -> int:
	return _total_icons


func _problem_kind(b: Dictionary) -> String:
	if bool(b.get("abandoned", false)):
		return "abandoned"
	if not bool(b.get("has_power", true)):
		return "power"
	if int(b.get("density", 1)) >= 2 and not bool(b.get("has_water", true)):
		return "water"
	if int(b.get("zone_cat", 0)) == Zones.Category.RESIDENTIAL and float(b.get("unemployed_ratio", 0.0)) > 0.5:
		return "jobs"
	return ""


func _ensure_nodes() -> void:
	if not _mmis.is_empty():
		return
	var specs: Dictionary = {
		"power": Color(0.98, 0.78, 0.16),
		"water": Color(0.18, 0.66, 0.96),
		"jobs": Color(0.92, 0.28, 0.22),
		"abandoned": Color(0.50, 0.50, 0.52),
	}
	for kind_v: Variant in specs.keys():
		var kind: String = str(kind_v)
		var tex: ImageTexture = _make_badge_texture(kind, specs[kind_v] as Color)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.no_depth_test = false
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2(1.9, 1.9)
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "Problem_%s" % kind
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.visibility_range_end = 420.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_mmis[kind] = mmi


static func _make_badge_texture(kind: String, fg: Color) -> ImageTexture:
	var s: int = 32
	var img: Image = Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bg: Color = Color(0.08, 0.10, 0.12, 0.88)
	var rim: Color = fg
	for y: int in range(s):
		for x: int in range(s):
			var dx: float = (float(x) + 0.5) - 16.0
			var dy: float = (float(y) + 0.5) - 16.0
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist <= 13.5:
				img.set_pixel(x, y, rim if dist >= 11.4 else bg)
	# Crisp miniature icon glyphs inside circle
	for y: int in range(7, 25):
		for x: int in range(7, 25):
			var draw: bool = false
			if kind == "power":
				# Lightning bolt
				draw = (y < 16 and x >= 15 - (y - 7) / 2 and x <= 19 - (y - 7) / 3) or (y >= 14 and y <= 17 and x >= 11 and x <= 20) or (y > 16 and x >= 14 - (24 - y) / 4 and x <= 17 + (24 - y) / 3)
			elif kind == "water":
				# Teardrop
				var d2: float = (float(x) - 16.0) * (float(x) - 16.0) + (float(y) - 19.0) * (float(y) - 19.0)
				draw = (d2 <= 20.0) or (y >= 9 and y <= 17 and absf(float(x) - 16.0) <= float(y - 8) * 0.5)
			elif kind == "jobs":
				# Briefcase / exclamation
				draw = (x >= 14 and x <= 17 and y >= 9 and y <= 18) or (x >= 14 and x <= 17 and y >= 20 and y <= 23)
			else:
				# Cross / X for abandoned
				draw = (absi((x - 16) - (y - 16)) <= 2 or absi((x - 16) + (y - 16)) <= 2) and x >= 10 and x <= 21 and y >= 10 and y <= 21
			if draw:
				img.set_pixel(x, y, fg)
	return ImageTexture.create_from_image(img)
