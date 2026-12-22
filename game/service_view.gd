class_name ServiceView
extends Node3D
## Renders detailed procedural civic service landmarks and pocket parks sharing the facade PBR shader.

var sim_world: SimWorld
var _facade_material: ShaderMaterial
var _batches: Dictionary = {} # batch_key -> MultiMeshInstance3D
var _mesh_cache: Dictionary = {} # batch_key -> ArrayMesh


func get_facade_material() -> ShaderMaterial:
	_ensure_material()
	return _facade_material


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_material()
	if not sim_world.services_changed.is_connected(rebuild):
		sim_world.services_changed.connect(rebuild)
	rebuild()


func rebuild() -> void:
	if sim_world == null:
		return
	_ensure_material()
	for old_v: Variant in _batches.values():
		(old_v as MultiMeshInstance3D).queue_free()
	_batches.clear()

	var ts: float = sim_world.terrain.tile_size
	var grouped: Dictionary = {} # key -> {"mesh": ArrayMesh, "xforms": Array[Transform3D]}
	for s_v: Variant in sim_world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		var origin: Vector2i = s["origin"] as Vector2i
		var sz: Vector2i = s["size"] as Vector2i
		var cat: String = str(s["category"])
		var variant: int = (origin.x + origin.y) % 2 if cat == "park" else 0
		var lw: float = float(sz.x) * ts
		var ld: float = float(sz.y) * ts
		var key: String = "%s_%dx%d_%d" % [cat, sz.x, sz.y, variant]
		if not _mesh_cache.has(key):
			_mesh_cache[key] = LandmarkGenerator.build_service_mesh(cat, lw, ld, variant)
		if not grouped.has(key):
			grouped[key] = []
		var cx: float = (float(origin.x) + float(sz.x) * 0.5) * ts
		var cz: float = (float(origin.y) + float(sz.y) * 0.5) * ts
		var gy: float = maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level)
		var yaw: float = _road_facing_yaw(origin, sz)
		(grouped[key] as Array).append(Transform3D(Basis(Vector3.UP, yaw), Vector3(cx, gy, cz)))

	for key_v: Variant in grouped.keys():
		var key: String = str(key_v)
		var xforms: Array = grouped[key] as Array
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mesh_cache[key] as ArrayMesh
		mm.instance_count = xforms.size()
		for i: int in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i] as Transform3D)
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "Service_%s" % key
		mmi.multimesh = mm
		mmi.material_override = _facade_material
		add_child(mmi)
		_batches[key] = mmi


func _road_facing_yaw(origin: Vector2i, sz: Vector2i) -> float:
	if sim_world == null:
		return 0.0
	for x: int in range(origin.x, origin.x + sz.x):
		if sim_world.road_graph.has_road(Vector2i(x, origin.y + sz.y)):
			return 0.0
		if sim_world.road_graph.has_road(Vector2i(x, origin.y - 1)):
			return PI
	for y: int in range(origin.y, origin.y + sz.y):
		if sim_world.road_graph.has_road(Vector2i(origin.x + sz.x, y)):
			return PI * 0.5
		if sim_world.road_graph.has_road(Vector2i(origin.x - 1, y)):
			return -PI * 0.5
	return 0.0


func _ensure_material() -> void:
	if _facade_material == null:
		_facade_material = ShaderMaterial.new()
		_facade_material.shader = load("res://game/shaders/building_facade.gdshader") as Shader
		_facade_material.set_shader_parameter("abandoned_mode", 0.0)
