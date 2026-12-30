class_name BridgeModels
extends RefCounted
## Loads and caches approved bridge GLB models from res://assets/models/,
## preserving each surface's embedded PBR material and normalizing pivots/scale.

const ROOT: String = "res://assets/models/"

## Width and pier height of the model parts (metres): the b17 parts are 9.4 m wide and the pier is 8.8 m tall.
const MODEL_WIDTH: float = 9.4
const PIER_HEIGHT: float = 8.8
const DATA_PATH: String = "res://data/bridge_models.json"
static var _data: Dictionary = {}


## data/bridge_models.json: the model parts of every bridge type and the default look by road class.
static func data() -> Dictionary:
	if _data.is_empty():
		var f: FileAccess = FileAccess.open(DATA_PATH, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		_data = parsed as Dictionary if parsed is Dictionary else {"styles": {}}
	return _data


## The model files of a bridge type: {"folder", "prefix", "has_tower"}, or {} when it has none.
static func parts_for(style_id: String) -> Dictionary:
	var d: Dictionary = (data().get("styles", {}) as Dictionary).get(style_id, {}) as Dictionary
	if d.is_empty():
		return {}
	return {"folder": str(d["folder"]), "prefix": str(d["prefix"]), "has_tower": str(d.get("towers", "none")) != "none"}


## Where a bridge type has towers: "none", "ends" (two, near each end) or "mid" (one in the middle).
static func tower_mode(style_id: String) -> String:
	return str(((data().get("styles", {}) as Dictionary).get(style_id, {}) as Dictionary).get("towers", "none"))


## The type that is drawn for a bridge: its own type, or for the default type the look of its road class (a railway has its own).
static func look_of(style_id: String, road_type: String, has_rail: bool, explicit: bool = false) -> String:
	# Legacy callers use beam as the default marker; the saved picker distinguishes auto from explicit beam.
	if style_id != "auto" and (style_id != "beam" or explicit):
		return style_id
	if has_rail and (data().has("rail")):
		return str(data()["rail"])
	return str((data().get("default_by_road", {}) as Dictionary).get(road_type, "beam"))


# Cache: style_id -> {"near": {"end": Mesh, "pier": Mesh, "span": Mesh, "tower": Mesh}, "mid": {...}, "far": {...}}
static var _bridge_cache: Dictionary = {}

static func _load_raw_mesh(full_path: String) -> ArrayMesh:
	var scene: PackedScene = ResourceLoader.load(full_path) as PackedScene
	if scene == null:
		return null
	var root: Node = scene.instantiate()
	var nodes: Array[MeshInstance3D] = []
	_collect_meshes(root, nodes)
	if nodes.is_empty():
		root.free()
		return null
	var out: ArrayMesh = ArrayMesh.new()
	var total_surfaces: int = 0
	for mi0: MeshInstance3D in nodes:
		if mi0.mesh != null:
			total_surfaces += mi0.mesh.get_surface_count()
	var join: bool = total_surfaces > 120
	var buckets: Dictionary = {}
	var bucket_order: Array[Material] = []
	for mi: MeshInstance3D in nodes:
		var src: Mesh = mi.mesh
		if src == null:
			continue
		var xf: Transform3D = _relative_transform(mi, root)
		var norm_basis: Basis = xf.basis.inverse().transposed()
		for s: int in range(src.get_surface_count()):
			var arrays: Array = src.surface_get_arrays(s)
			if arrays.is_empty():
				continue
			var verts: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
			for i: int in range(verts.size()):
				verts[i] = xf * verts[i]
			arrays[Mesh.ARRAY_VERTEX] = verts
			if arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
				var norms: PackedVector3Array = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
				for i: int in range(norms.size()):
					norms[i] = (norm_basis * norms[i]).normalized()
				arrays[Mesh.ARRAY_NORMAL] = norms
			if arrays[Mesh.ARRAY_TANGENT] is PackedFloat32Array:
				var tans: PackedFloat32Array = (arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).duplicate()
				var ti: int = 0
				while ti + 3 < tans.size():
					var tvec: Vector3 = (xf.basis * Vector3(tans[ti], tans[ti + 1], tans[ti + 2])).normalized()
					tans[ti] = tvec.x
					tans[ti + 1] = tvec.y
					tans[ti + 2] = tvec.z
					ti += 4
				arrays[Mesh.ARRAY_TANGENT] = tans
			var mat: Material = mi.get_active_material(s)
			if mat == null:
				mat = src.surface_get_material(s)
			if join:
				if not buckets.has(mat):
					buckets[mat] = []
					bucket_order.append(mat)
				(buckets[mat] as Array).append(arrays)
				continue
			var surf_idx: int = out.get_surface_count()
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			if mat != null:
				out.surface_set_material(surf_idx, mat)
	for mat_key: Material in bucket_order:
		var joined: Array = _join_arrays(buckets[mat_key] as Array)
		var idx: int = out.get_surface_count()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, joined)
		if mat_key != null:
			out.surface_set_material(idx, mat_key)
	root.free()
	return out if out.get_surface_count() > 0 else null

static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out)

static func _relative_transform(node: Node3D, root: Node) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

static func _join_arrays(list: Array) -> Array:
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var tans: PackedFloat32Array = PackedFloat32Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var has_n: bool = true
	var has_t: bool = true
	var has_uv: bool = true
	for a_v: Variant in list:
		var a: Array = a_v as Array
		has_n = has_n and a[Mesh.ARRAY_NORMAL] is PackedVector3Array
		has_t = has_t and a[Mesh.ARRAY_TANGENT] is PackedFloat32Array
		has_uv = has_uv and a[Mesh.ARRAY_TEX_UV] is PackedVector2Array
	for a_v: Variant in list:
		var a: Array = a_v as Array
		var base: int = verts.size()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX] as PackedVector3Array
		verts.append_array(v)
		if has_n:
			norms.append_array(a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		if has_t:
			tans.append_array(a[Mesh.ARRAY_TANGENT] as PackedFloat32Array)
		if has_uv:
			uvs.append_array(a[Mesh.ARRAY_TEX_UV] as PackedVector2Array)
		if a[Mesh.ARRAY_INDEX] is PackedInt32Array:
			for i: int in a[Mesh.ARRAY_INDEX] as PackedInt32Array:
				idx.append(i + base)
		else:
			for i: int in range(v.size()):
				idx.append(base + i)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	if has_n:
		out[Mesh.ARRAY_NORMAL] = norms
	if has_t:
		out[Mesh.ARRAY_TANGENT] = tans
	if has_uv:
		out[Mesh.ARRAY_TEX_UV] = uvs
	out[Mesh.ARRAY_INDEX] = idx
	return out

## Returns {"end": ArrayMesh, "pier": ArrayMesh, "span": ArrayMesh, "tower": ArrayMesh} for a bridge style and LOD.
## Returns empty dict if the style has no GLB models.
static func bridge_parts(style_id: String, lod: String) -> Dictionary:
	var key: String = "%s|%s" % [style_id, lod]
	if _bridge_cache.has(key):
		return _bridge_cache[key] as Dictionary
	var parts_info: Dictionary = parts_for(style_id)
	if parts_info.is_empty():
		_bridge_cache[key] = {}
		return {}
	var folder: String = parts_info["folder"]
	var prefix: String = parts_info["prefix"]
	var has_tower: bool = parts_info["has_tower"]
	var part_names: Array[String] = ["end", "pier", "span"]
	if has_tower:
		part_names.append("tower")
	var result: Dictionary = {}
	for part: String in part_names:
		var path: String = "%s%s/%s_%s_%s.glb" % [ROOT, folder, prefix, part, lod]
		if not ResourceLoader.exists(path):
			# Try without prefix for some models
			path = "%s%s/%s_%s.glb" % [ROOT, folder, part, lod]
			if not ResourceLoader.exists(path):
				continue
		var mesh: ArrayMesh = _load_raw_mesh(path)
		if mesh != null:
			result[part] = mesh
	if result.is_empty():
		_bridge_cache[key] = {}
		return {}
	_bridge_cache[key] = result
	return result

## Checks if a bridge style has GLB models available.
static func has_bridge_models(style_id: String) -> bool:
	return not parts_for(style_id).is_empty()