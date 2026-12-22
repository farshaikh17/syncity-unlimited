class_name BuildingView
extends Node3D
## Renders buildings in 32x32 chunks using MultiMeshInstance3D batched per model_path and chunk.

const DEFAULT_LOD_FULL_DISTANCE: float = 420.0
const DEFAULT_LOD_CULL_DISTANCE: float = 1600.0

var sim_world: SimWorld
var lod_full_distance: float = DEFAULT_LOD_FULL_DISTANCE
var lod_cull_distance: float = DEFAULT_LOD_CULL_DISTANCE
var _chunk_multimeshes: Dictionary = {} # Vector2i chunk -> Dictionary(model_key -> MultiMeshInstance3D)
var _chunk_lod_boxes: Dictionary = {} # Vector2i chunk -> Dictionary(model_key -> MultiMeshInstance3D)
var _dirty_chunks: Dictionary = {}
var _placeholder_box: BoxMesh
var _model_mesh_cache: Dictionary = {}
var _material: StandardMaterial3D


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_shared_resources()
	sim_world.building_added.connect(_on_building_changed)
	sim_world.building_removed.connect(_on_building_changed)
	sim_world.building_state_changed.connect(_on_building_changed)
	mark_all_dirty()
	flush_dirty_chunks()


func _process(_delta: float) -> void:
	if not _dirty_chunks.is_empty():
		flush_dirty_chunks()


func mark_all_dirty() -> void:
	if sim_world == null:
		return
	for cy: int in range(sim_world.terrain.get_chunk_count_y()):
		for cx: int in range(sim_world.terrain.get_chunk_count_x()):
			_dirty_chunks[Vector2i(cx, cy)] = true


func flush_dirty_chunks() -> void:
	if sim_world == null or _dirty_chunks.is_empty():
		return
	_ensure_shared_resources()
	var cs: int = sim_world.terrain.chunk_size
	var chunk_buckets: Dictionary = {}
	for coord_v: Variant in _dirty_chunks.keys():
		chunk_buckets[coord_v as Vector2i] = {}

	for bid_v: Variant in sim_world.buildings.keys():
		var b: Dictionary = sim_world.buildings[bid_v] as Dictionary
		var origin: Vector2i = b["origin"] as Vector2i
		var chunk: Vector2i = Vector2i(origin.x / cs, origin.y / cs)
		if not chunk_buckets.has(chunk):
			continue
		var by_model: Dictionary = chunk_buckets[chunk] as Dictionary
		var m_key: String = str(b.get("model_path", "placeholder"))
		if not by_model.has(m_key):
			by_model[m_key] = []
		(by_model[m_key] as Array).append(b)

	for chunk_v: Variant in chunk_buckets.keys():
		_rebuild_chunk(chunk_v as Vector2i, chunk_buckets[chunk_v] as Dictionary)
	_dirty_chunks.clear()


func get_rendered_instance_count() -> int:
	var total: int = 0
	for by_model_v: Variant in _chunk_multimeshes.values():
		for mmi_v: Variant in (by_model_v as Dictionary).values():
			total += (mmi_v as MultiMeshInstance3D).multimesh.instance_count
	return total


func get_multimesh_batch_count() -> int:
	var count: int = 0
	for by_model_v: Variant in _chunk_multimeshes.values():
		count += (by_model_v as Dictionary).size()
	return count


func get_lod_box_batch_count() -> int:
	var count: int = 0
	for by_model_v: Variant in _chunk_lod_boxes.values():
		count += (by_model_v as Dictionary).size()
	return count


func has_real_mesh(model_path: String) -> bool:
	_ensure_shared_resources()
	var m: Mesh = _resolve_mesh(model_path)
	return m != null and m != _placeholder_box


func set_lod_distances(full_dist: float, cull_dist: float) -> void:
	lod_full_distance = maxf(1.0, full_dist)
	lod_cull_distance = maxf(lod_full_distance + 1.0, cull_dist)
	for by_model_v: Variant in _chunk_multimeshes.values():
		for mmi_v: Variant in (by_model_v as Dictionary).values():
			_apply_full_lod_range(mmi_v as MultiMeshInstance3D)
	for by_model_v: Variant in _chunk_lod_boxes.values():
		for mmi_v: Variant in (by_model_v as Dictionary).values():
			_apply_box_lod_range(mmi_v as MultiMeshInstance3D)


func get_lod_level_for_distance(distance_m: float) -> String:
	if distance_m < lod_full_distance:
		return "full"
	if distance_m < lod_cull_distance:
		return "box"
	return "culled"


func _on_building_changed(building_id: int) -> void:
	if sim_world == null:
		return
	var cs: int = sim_world.terrain.chunk_size
	if sim_world.buildings.has(building_id):
		var origin: Vector2i = sim_world.buildings[building_id]["origin"] as Vector2i
		_dirty_chunks[Vector2i(origin.x / cs, origin.y / cs)] = true
	else:
		mark_all_dirty()


func _rebuild_chunk(chunk: Vector2i, by_model: Dictionary) -> void:
	var existing: Dictionary = _chunk_multimeshes.get(chunk, {}) as Dictionary
	var existing_boxes: Dictionary = _chunk_lod_boxes.get(chunk, {}) as Dictionary
	for old_key: Variant in existing.keys():
		if not by_model.has(old_key):
			(existing[old_key] as MultiMeshInstance3D).queue_free()
			existing.erase(old_key)
	for old_key: Variant in existing_boxes.keys():
		if not by_model.has(old_key):
			(existing_boxes[old_key] as MultiMeshInstance3D).queue_free()
			existing_boxes.erase(old_key)

	var ts: float = sim_world.terrain.tile_size
	for model_key_v: Variant in by_model.keys():
		var model_key: String = str(model_key_v)
		var list: Array = by_model[model_key] as Array
		var mmi: MultiMeshInstance3D = existing.get(model_key) as MultiMeshInstance3D
		if mmi == null:
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = _resolve_mesh(model_key)
			mmi = MultiMeshInstance3D.new()
			mmi.name = "Bld_%d_%d_%s" % [chunk.x, chunk.y, model_key.get_file().get_basename()]
			mmi.multimesh = mm
			mmi.material_override = _material
			_apply_full_lod_range(mmi)
			add_child(mmi)
			existing[model_key] = mmi

		var mm_ref: MultiMesh = mmi.multimesh
		mm_ref.instance_count = list.size()
		var use_box_scale: bool = (mm_ref.mesh == _placeholder_box)

		var box_mmi: MultiMeshInstance3D = null
		if not use_box_scale:
			box_mmi = existing_boxes.get(model_key) as MultiMeshInstance3D
			if box_mmi == null:
				var bmm: MultiMesh = MultiMesh.new()
				bmm.transform_format = MultiMesh.TRANSFORM_3D
				bmm.use_colors = true
				bmm.mesh = _placeholder_box
				box_mmi = MultiMeshInstance3D.new()
				box_mmi.name = "BldLodBox_%d_%d_%s" % [chunk.x, chunk.y, model_key.get_file().get_basename()]
				box_mmi.multimesh = bmm
				box_mmi.material_override = _material
				_apply_box_lod_range(box_mmi)
				add_child(box_mmi)
				existing_boxes[model_key] = box_mmi
			box_mmi.multimesh.instance_count = list.size()
		elif existing_boxes.has(model_key):
			(existing_boxes[model_key] as MultiMeshInstance3D).queue_free()
			existing_boxes.erase(model_key)

		var bmm_ref: MultiMesh = box_mmi.multimesh if box_mmi != null else null
		for i: int in range(list.size()):
			var b: Dictionary = list[i] as Dictionary
			var origin: Vector2i = b["origin"] as Vector2i
			var sz: Vector2i = b["size"] as Vector2i
			var h_m: float = float(b.get("height_m", 6.0))
			var center_x: float = (float(origin.x) + float(sz.x) * 0.5) * ts
			var center_z: float = (float(origin.y) + float(sz.y) * 0.5) * ts
			var ground_y: float = maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level)
			var sx: float = float(sz.x) * ts * 0.82
			var sz_m: float = float(sz.y) * ts * 0.82
			var basis: Basis = Basis.from_scale(Vector3(sx, h_m, sz_m))
			var col: Color = _building_color(b)
			if use_box_scale:
				mm_ref.set_instance_transform(i, Transform3D(basis, Vector3(center_x, ground_y + h_m * 0.5, center_z)))
			else:
				# Real .glb models are normalized to [-0.5, 0.5] X/Z and [0.0, 1.0] Y so base rests at ground_y.
				mm_ref.set_instance_transform(i, Transform3D(basis, Vector3(center_x, ground_y, center_z)))
				if bmm_ref != null:
					bmm_ref.set_instance_transform(i, Transform3D(basis, Vector3(center_x, ground_y + h_m * 0.5, center_z)))
					bmm_ref.set_instance_color(i, col)
			mm_ref.set_instance_color(i, col)

	if existing.is_empty():
		_chunk_multimeshes.erase(chunk)
	else:
		_chunk_multimeshes[chunk] = existing
	if existing_boxes.is_empty():
		_chunk_lod_boxes.erase(chunk)
	else:
		_chunk_lod_boxes[chunk] = existing_boxes


func _apply_full_lod_range(mmi: MultiMeshInstance3D) -> void:
	mmi.visibility_range_begin = 0.0
	mmi.visibility_range_end = lod_full_distance if mmi.multimesh.mesh != _placeholder_box else lod_cull_distance
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


func _apply_box_lod_range(mmi: MultiMeshInstance3D) -> void:
	mmi.visibility_range_begin = lod_full_distance
	mmi.visibility_range_end = lod_cull_distance
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


func _resolve_mesh(model_path: String) -> Mesh:
	if _model_mesh_cache.has(model_path):
		return _model_mesh_cache[model_path] as Mesh
	if not model_path.is_empty() and ResourceLoader.exists(model_path):
		var res: Resource = load(model_path)
		if res is Mesh:
			_model_mesh_cache[model_path] = res
			return res as Mesh
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			var found: Mesh = _find_first_mesh(inst)
			inst.free()
			if found != null:
				_model_mesh_cache[model_path] = found
				return found
	return _placeholder_box


func _find_first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			return mi.mesh
	for child: Node in node.get_children():
		var m: Mesh = _find_first_mesh(child)
		if m != null:
			return m
	return null


func _ensure_shared_resources() -> void:
	if _placeholder_box == null:
		_placeholder_box = BoxMesh.new()
		_placeholder_box.size = Vector3(1.0, 1.0, 1.0)
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.82


func _building_color(b: Dictionary) -> Color:
	if bool(b.get("abandoned", false)):
		return Color(0.28, 0.28, 0.28)
	var cat: int = int(b.get("zone_cat", Zones.Category.RESIDENTIAL))
	var tier: int = int(b.get("tier", 1))
	var lum: float = 0.55 + 0.14 * float(tier)
	match cat:
		Zones.Category.RESIDENTIAL:
			return Color(0.22, lum, 0.28)
		Zones.Category.COMMERCIAL:
			return Color(0.22, 0.42, lum)
		Zones.Category.INDUSTRIAL:
			return Color(lum, lum * 0.85, 0.18)
		_:
			return Color(0.7, 0.7, 0.7)
