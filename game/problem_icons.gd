class_name ProblemIcons
extends Node3D
## Small constant-size warning badges above buildings lacking power, water or jobs, wrecked by a disaster or (public buildings)
## run by a city in money trouble. Grouped by district when zoomed out.

enum Glyph { NONE = -1, POWER, WATER, JOBS, ABANDONED, DAMAGED, MONEY }

const GROUP_DISTANCES: Array[float] = [170.0, 480.0]
const PUBLIC_TOP_M: float = 16.0
const GROUP_TILES: Array[int] = [0, 8, 20]

var sim_world: SimWorld
var _mmi: MultiMeshInstance3D
var _group_level: int = 0
var _dirty: bool = false
var _public_seen: int = 0 # broken public buildings and months of money trouble at the last look


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_node()
	sim_world.month_passed.connect(func(_m: int, _t: int) -> void: _dirty = true)
	sim_world.utilities_changed.connect(func() -> void: _dirty = true)
	sim_world.building_removed.connect(func(_id: int) -> void: _dirty = true)
	sim_world.building_state_changed.connect(func(_id: int) -> void: _dirty = true)
	# Repair crews finish on any day, not only at the end of a month.
	sim_world.tick_passed.connect(func(_t: int) -> void:
		if _public_state() != _public_seen:
			_dirty = true)
	rebuild()


func set_view_distance(distance_m: float) -> void:
	var level: int = 0
	for limit: float in GROUP_DISTANCES:
		if distance_m > limit:
			level += 1
	if level != _group_level:
		_group_level = level
		rebuild()


func rebuild() -> void:
	if sim_world == null:
		return
	_dirty = false
	_ensure_node()
	var ts: float = sim_world.terrain.tile_size
	var cell: int = GROUP_TILES[_group_level]
	var groups: Dictionary = {} # Vector3i(cell x, cell y, glyph) or building id -> {"sum", "count", "top", "glyph"}
	_public_seen = _public_state()
	var marked: Array[Dictionary] = [] # {"glyph", "origin", "size", "top", "key"}

	for b_v: Variant in sim_world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var glyph: Glyph = _problem_glyph(b)
		if glyph == Glyph.NONE:
			continue
		marked.append({"glyph": glyph, "origin": b["origin"], "size": b["size"], "top": _roof_height(b), "key": int(b["id"])})
	_add_public(marked)

	for m: Dictionary in marked:
		var glyph: Glyph = m["glyph"] as Glyph
		var origin: Vector2i = m["origin"] as Vector2i
		var sz: Vector2i = m["size"] as Vector2i
		var gy: float = maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level)
		var pos: Vector3 = Vector3((float(origin.x) + float(sz.x) * 0.5) * ts, gy + float(m["top"]) + 4.0, (float(origin.y) + float(sz.y) * 0.5) * ts)
		var key: Variant = m["key"] if cell == 0 else Vector3i(origin.x / cell, origin.y / cell, glyph)
		if not groups.has(key):
			groups[key] = {"sum": Vector3.ZERO, "count": 0, "top": 0.0, "glyph": glyph}
		var g: Dictionary = groups[key] as Dictionary
		g["sum"] = (g["sum"] as Vector3) + pos
		g["count"] = int(g["count"]) + 1
		g["top"] = maxf(float(g["top"]), pos.y)

	var mm: MultiMesh = _mmi.multimesh
	mm.instance_count = groups.size()
	var i: int = 0
	for g_v: Variant in groups.values():
		var g: Dictionary = g_v as Dictionary
		var p: Vector3 = (g["sum"] as Vector3) / float(int(g["count"]))
		p.y = float(g["top"])
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
		mm.set_instance_color(i, _glyph_color(int(g["glyph"]) as Glyph))
		mm.set_instance_custom_data(i, Color(float(int(g["glyph"])), 0.0, 0.0, 0.0))
		i += 1


## Public buildings that are broken, and all of them while the city is in money trouble. Parks have nothing to mark.
func _add_public(marked: Array[Dictionary]) -> void:
	var broke: bool = sim_world.budget.bankruptcy_enabled and sim_world.budget.months_in_bankruptcy > 0
	for list: Array in [[sim_world.services.service_buildings, "s"], [sim_world.utilities.utility_buildings, "u"]]:
		var buildings: Dictionary = list[0] as Dictionary
		for id: int in buildings:
			var b: Dictionary = buildings[id] as Dictionary
			if str(b.get("category", "")) in ["park", "landmark"]:
				continue
			var glyph: Glyph = Glyph.DAMAGED if bool(b.get("broken", false)) else (Glyph.MONEY if broke else Glyph.NONE)
			if glyph != Glyph.NONE:
				marked.append({"glyph": glyph, "origin": b["origin"], "size": b.get("size", Vector2i.ONE), "top": PUBLIC_TOP_M, "key": "%s%d" % [list[1], id]})


func _public_state() -> int:
	return sim_world.wide.disasters.repairs.jobs.size() * 1000 + (sim_world.budget.months_in_bankruptcy if sim_world.budget.bankruptcy_enabled else 0)


func get_icon_count() -> int:
	return _mmi.multimesh.instance_count if _mmi != null else 0


func _process(_delta: float) -> void:
	if _dirty and FrameShare.claim():
		rebuild()
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and sim_world != null:
		# Distance along the view ray to the ground approximates the zoom level.
		var down: float = maxf(0.15, absf(cam.global_basis.z.y))
		set_view_distance(cam.global_position.y / down / ViewScale.factor)


## Models have minimum storey counts, so they can stand taller than the sim's nominal height.
func _roof_height(b: Dictionary) -> float:
	var style_id: String = BuildingGenerator.pick_style_for_building(b)
	return maxf(float(b.get("height_m", 6.0)), float(BuildingGenerator.floors_for_building(b, style_id)) * (3.1 if style_id.ends_with("walkup") or style_id.ends_with("row_house") else 3.8) + 1.5)


func _problem_glyph(b: Dictionary) -> Glyph:
	if bool(b.get("damaged", false)):
		return Glyph.DAMAGED
	if bool(b.get("abandoned", false)):
		return Glyph.ABANDONED
	if not bool(b.get("has_power", true)):
		return Glyph.POWER
	if int(b.get("density", 1)) >= 2 and not bool(b.get("has_water", true)):
		return Glyph.WATER
	if int(b.get("zone_cat", 0)) == Zones.Category.RESIDENTIAL and float(b.get("unemployed_ratio", 0.0)) > 0.5:
		return Glyph.JOBS
	return Glyph.NONE


func _glyph_color(glyph: Glyph) -> Color:
	match glyph:
		Glyph.POWER:
			return Color(0.90, 0.58, 0.08)
		Glyph.WATER:
			return Color(0.14, 0.48, 0.84)
		Glyph.JOBS:
			return Color(0.80, 0.22, 0.18)
		Glyph.DAMAGED:
			return Color(0.72, 0.10, 0.45)
		Glyph.MONEY:
			return Color(0.12, 0.52, 0.28)
		_:
			return Color(0.32, 0.34, 0.37)


func _ensure_node() -> void:
	if _mmi != null:
		return
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://game/shaders/problem_icon.gdshader") as Shader
	mat.render_priority = 10
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "ProblemIcons"
	_mmi.multimesh = mm
	_mmi.material_override = mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi)
