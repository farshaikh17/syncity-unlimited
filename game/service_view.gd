class_name ServiceView
extends Node3D
## Renders civic service buildings and parks with distinct placeholder colored boxes via MultiMeshInstance3D.

var sim_world: SimWorld
var _mmi: MultiMeshInstance3D


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_node()
	sim_world.services_changed.connect(rebuild)
	rebuild()


func rebuild() -> void:
	if sim_world == null:
		return
	_ensure_node()
	var list: Array = sim_world.services.service_buildings.values()
	var mm: MultiMesh = _mmi.multimesh
	mm.instance_count = list.size()
	var ts: float = sim_world.terrain.tile_size
	for i: int in range(list.size()):
		var s: Dictionary = list[i] as Dictionary
		var origin: Vector2i = s["origin"] as Vector2i
		var sz: Vector2i = s["size"] as Vector2i
		var cat: String = str(s["category"])
		var h: float = 2.0 if cat == "park" else 11.0
		var cx: float = (float(origin.x) + float(sz.x) * 0.5) * ts
		var cz: float = (float(origin.y) + float(sz.y) * 0.5) * ts
		var gy: float = maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(float(sz.x) * ts * 0.85, h, float(sz.y) * ts * 0.85)), Vector3(cx, gy + h * 0.5, cz)))
		mm.set_instance_color(i, _service_color(cat))


func _service_color(cat: String) -> Color:
	match cat:
		"police":
			return Color(0.15, 0.35, 0.95)
		"fire":
			return Color(0.92, 0.22, 0.18)
		"health":
			return Color(0.95, 0.95, 0.95)
		"education":
			return Color(0.95, 0.62, 0.18)
		"park":
			return Color(0.18, 0.78, 0.28)
		_:
			return Color(0.7, 0.7, 0.7)


func _ensure_node() -> void:
	if _mmi != null:
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = mm
	_mmi.material_override = mat
	add_child(_mmi)
