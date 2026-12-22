class_name UtilityView
extends Node3D
## Renders utility plants, power lines, and toggleable underground water pipe overlays.

var sim_world: SimWorld
var underground_mode: bool = false
var _above_ground: MultiMeshInstance3D
var _underground_pipes: MultiMeshInstance3D


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_nodes()
	sim_world.utilities_changed.connect(rebuild)
	rebuild()


func set_underground_mode(enabled: bool) -> void:
	underground_mode = enabled
	if _underground_pipes != null:
		_underground_pipes.visible = underground_mode


func rebuild() -> void:
	if sim_world == null:
		return
	_ensure_nodes()
	var ts: float = sim_world.terrain.tile_size
	var items: Array[Dictionary] = []

	for u_v: Variant in sim_world.utilities.utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		var origin: Vector2i = u["origin"] as Vector2i
		var sz: Vector2i = u["size"] as Vector2i
		var is_power: bool = str(u["kind"]) == "power_plant"
		var cx: float = (float(origin.x) + float(sz.x) * 0.5) * ts
		var cz: float = (float(origin.y) + float(sz.y) * 0.5) * ts
		var gy: float = maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level)
		var h: float = 12.0 if is_power else 10.0
		var col: Color = Color(0.95, 0.55, 0.15) if is_power else Color(0.20, 0.72, 0.96)
		items.append({
			"xform": Transform3D(Basis.from_scale(Vector3(float(sz.x) * ts * 0.85, h, float(sz.y) * ts * 0.85)), Vector3(cx, gy + h * 0.5, cz)),
			"color": col,
		})

	var pipe_transforms: Array[Transform3D] = []
	for y: int in range(sim_world.height):
		for x: int in range(sim_world.width):
			var gy: float = maxf(sim_world.terrain.get_tile_height(x, y), sim_world.terrain.sea_level)
			var c: Vector3 = sim_world.terrain.tile_to_world(x, y)
			if int(sim_world.utilities.power_lines.get_value(x, y)) == 1:
				items.append({
					"xform": Transform3D(Basis.from_scale(Vector3(1.0, 6.0, 1.0)), Vector3(c.x, gy + 3.0, c.z)),
					"color": Color(0.95, 0.85, 0.25),
				})
			if int(sim_world.utilities.water_pipes.get_value(x, y)) == 1:
				pipe_transforms.append(Transform3D(Basis.from_scale(Vector3(ts * 0.35, 0.4, ts * 0.35)), Vector3(c.x, gy + 0.35, c.z)))

	var mm_above: MultiMesh = _above_ground.multimesh
	mm_above.instance_count = items.size()
	for i: int in range(items.size()):
		mm_above.set_instance_transform(i, items[i]["xform"] as Transform3D)
		mm_above.set_instance_color(i, items[i]["color"] as Color)

	var mm_pipes: MultiMesh = _underground_pipes.multimesh
	mm_pipes.instance_count = pipe_transforms.size()
	for i: int in range(pipe_transforms.size()):
		mm_pipes.set_instance_transform(i, pipe_transforms[i])


func _ensure_nodes() -> void:
	if _above_ground != null:
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE

	var mm_a: MultiMesh = MultiMesh.new()
	mm_a.transform_format = MultiMesh.TRANSFORM_3D
	mm_a.use_colors = true
	mm_a.mesh = box
	_above_ground = MultiMeshInstance3D.new()
	_above_ground.multimesh = mm_a
	_above_ground.material_override = mat
	add_child(_above_ground)

	var pipe_mat: StandardMaterial3D = StandardMaterial3D.new()
	pipe_mat.albedo_color = Color(0.15, 0.65, 1.0, 0.85)
	pipe_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pipe_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mm_p: MultiMesh = MultiMesh.new()
	mm_p.transform_format = MultiMesh.TRANSFORM_3D
	mm_p.mesh = box
	_underground_pipes = MultiMeshInstance3D.new()
	_underground_pipes.multimesh = mm_p
	_underground_pipes.material_override = pipe_mat
	_underground_pipes.visible = underground_mode
	add_child(_underground_pipes)
