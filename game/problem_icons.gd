class_name ProblemIcons
extends Node3D
## Floating billboarded MultiMesh markers above buildings lacking power, water, or jobs.

var sim_world: SimWorld
var _mmi: MultiMeshInstance3D


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_node()
	sim_world.month_passed.connect(func(_m: int, _t: int) -> void: rebuild())
	sim_world.utilities_changed.connect(rebuild)
	sim_world.building_removed.connect(func(_id: int) -> void: rebuild())
	rebuild()


func rebuild() -> void:
	if sim_world == null:
		return
	_ensure_node()
	var icons: Array[Dictionary] = []
	var ts: float = sim_world.terrain.tile_size

	for b_v: Variant in sim_world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var color: Color = _problem_color(b)
		if color.a <= 0.0:
			continue
		var origin: Vector2i = b["origin"] as Vector2i
		var sz: Vector2i = b["size"] as Vector2i
		var cx: float = (float(origin.x) + float(sz.x) * 0.5) * ts
		var cz: float = (float(origin.y) + float(sz.y) * 0.5) * ts
		var gy: float = maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level)
		var top_y: float = gy + float(b.get("height_m", 6.0)) + 2.5
		icons.append({"pos": Vector3(cx, top_y, cz), "color": color})

	var mm: MultiMesh = _mmi.multimesh
	mm.instance_count = icons.size()
	for i: int in range(icons.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, icons[i]["pos"] as Vector3))
		mm.set_instance_color(i, icons[i]["color"] as Color)


func get_icon_count() -> int:
	return _mmi.multimesh.instance_count if _mmi != null else 0


func _problem_color(b: Dictionary) -> Color:
	if bool(b.get("abandoned", false)):
		return Color(0.45, 0.45, 0.45, 1.0)
	if not bool(b.get("has_power", true)):
		return Color(1.0, 0.85, 0.15, 1.0)
	if int(b.get("density", 1)) >= 2 and not bool(b.get("has_water", true)):
		return Color(0.15, 0.72, 1.0, 1.0)
	if int(b.get("zone_cat", 0)) == Zones.Category.RESIDENTIAL and float(b.get("unemployed_ratio", 0.0)) > 0.5:
		return Color(0.95, 0.25, 0.20, 1.0)
	return Color(0, 0, 0, 0)


func _ensure_node() -> void:
	if _mmi != null:
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.6, 2.6)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "ProblemIcons"
	_mmi.multimesh = mm
	_mmi.material_override = mat
	add_child(_mmi)
