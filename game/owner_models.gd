class_name OwnerModels
extends RefCounted
## Loads and caches approved owner GLB models from res://assets/models/owner/,
## preserving each surface's embedded PBR material and normalizing pivots/scale.

const ROOT: String = "res://assets/models/owner/"

const STREET_ROWS: Array[String] = [
	"Street_Row_01",
	"Street_Row_02",
	"Street_Row_03",
	"Street_Row_04",
	"Street_Row_05",
]
const STREET_CORNERS: Array[String] = [
	"Street_Corner_01",
	"Street_Corner_02",
	"Street_Corner_03",
]

# Maps NatureView's 6 tree species (0..5) to owner GLB near/mid pairs + target heights (m).
const TREE_SPECIES: Array[Dictionary] = [
	{"near": "trees/tree_pine_2500.glb", "mid": "trees/tree_pine_500.glb", "height": 10.5},
	{"near": "trees/street_tree_round_2500.glb", "mid": "trees/street_tree_round_500.glb", "height": 8.0},
	{"near": "trees/tree_tall_narrow_2500.glb", "mid": "trees/tree_tall_narrow_500.glb", "height": 10.0},
	{"near": "trees/tree_small_flowering_2500.glb", "mid": "trees/tree_small_flowering_500.glb", "height": 6.0},
	{"near": "trees/gleditsia_triacanthos_5k.glb", "mid": "trees/gleditsia_triacanthos_1k.glb", "height": 9.0},
	{"near": "trees/street_tree_round_2500.glb", "mid": "trees/street_tree_round_500.glb", "height": 8.5},
]

static var _building_cache: Dictionary = {} # building_id -> {"near", "mid", "far", "base_size"}
static var _tree_cache: Dictionary = {} # key -> {"near", "mid"}
static var _mesh_cache: Dictionary = {} # key -> ArrayMesh


## Returns {"near": ArrayMesh, "mid": ArrayMesh, "far": ArrayMesh, "base_size": Vector3}
## centered in X/Z on the _far footprint with y = 0 at the base and front facade facing +Z.
static func street_building(building_id: String) -> Dictionary:
	if building_id.is_empty():
		return {}
	if _building_cache.has(building_id):
		return _building_cache[building_id] as Dictionary
	var far_path: String = "%sstreet_buildings/%s_far.glb" % [ROOT, building_id]
	var mid_path: String = "%sstreet_buildings/%s_mid.glb" % [ROOT, building_id]
	var near_path: String = "%sstreet_buildings/%s_near.glb" % [ROOT, building_id]
	if not ResourceLoader.exists(near_path) or not ResourceLoader.exists(mid_path) or not ResourceLoader.exists(far_path):
		_building_cache[building_id] = {}
		return {}
	var far_raw: ArrayMesh = _load_raw_mesh(far_path)
	if far_raw == null:
		_building_cache[building_id] = {}
		return {}
	var far_box: AABB = far_raw.get_aabb()
	var offset: Vector3 = Vector3(
		-(far_box.position.x + far_box.size.x * 0.5),
		-far_box.position.y,
		-(far_box.position.z + far_box.size.z * 0.5)
	)
	var xf: Transform3D = Transform3D(Basis.IDENTITY, offset)
	var near_raw: ArrayMesh = _load_transformed_mesh(near_path, xf)
	var mid_raw: ArrayMesh = _load_transformed_mesh(mid_path, xf)
	var far_mesh: ArrayMesh = _load_transformed_mesh(far_path, xf)
	if near_raw == null or mid_raw == null or far_mesh == null:
		_building_cache[building_id] = {}
		return {}
	# Few surfaces, shared calm materials (see OwnerBuildingBake). Shapes are untouched.
	var near_mesh: ArrayMesh = OwnerBuildingBake.bake(near_raw)
	var mid_mesh: ArrayMesh = OwnerBuildingBake.bake(mid_raw)
	for s: int in range(far_mesh.get_surface_count()):
		var fm: BaseMaterial3D = far_mesh.surface_get_material(s) as BaseMaterial3D
		if fm != null and fm.albedo_texture != null:
			far_mesh.surface_set_material(s, OwnerBuildingBake.far_material(fm))
	var pack: Dictionary = {
		"near": near_mesh,
		"mid": mid_mesh,
		"far": far_mesh,
		"base_size": far_box.size,
		"near_tris": triangle_count(near_mesh),
		"mid_tris": triangle_count(mid_mesh),
	}
	_building_cache[building_id] = pack
	return pack


static func triangle_count(mesh: Mesh) -> int:
	var n: int = 0
	for s: int in range(mesh.get_surface_count()):
		var a: Array = mesh.surface_get_arrays(s)
		n += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] is PackedInt32Array else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


## Returns {"near": ArrayMesh, "mid": ArrayMesh} for a NatureView tree species (0..5),
## normalized so base sits at y = 0 and height matches target_height.
static func tree_species(species_idx: int) -> Dictionary:
	var idx: int = clampi(species_idx, 0, TREE_SPECIES.size() - 1)
	var key: String = "sp_%d" % idx
	if _tree_cache.has(key):
		return _tree_cache[key] as Dictionary
	var spec: Dictionary = TREE_SPECIES[idx]
	var pack: Dictionary = _load_tree_pair(str(spec["near"]), str(spec["mid"]), float(spec["height"]))
	_tree_cache[key] = pack
	return pack


## Returns {"near": ArrayMesh, "mid": ArrayMesh} for the owner round bush.
static func bush_pair() -> Dictionary:
	if _tree_cache.has("bush"):
		return _tree_cache["bush"] as Dictionary
	var pack: Dictionary = _load_tree_pair("trees/bush_round_2500.glb", "trees/bush_round_500.glb", 1.0)
	_tree_cache["bush"] = pack
	return pack


## Returns {"near": ArrayMesh, "mid": ArrayMesh} for street/median trees.
static func street_tree_pair() -> Dictionary:
	if _tree_cache.has("street_tree"):
		return _tree_cache["street_tree"] as Dictionary
	var pack: Dictionary = _load_tree_pair("trees/street_tree_round_2500.glb", "trees/street_tree_round_500.glb", 7.0)
	_tree_cache["street_tree"] = pack
	return pack


static func _load_tree_pair(near_rel: String, mid_rel: String, target_h: float) -> Dictionary:
	var near_path: String = ROOT + near_rel
	var mid_path: String = ROOT + mid_rel
	if not ResourceLoader.exists(near_path) or not ResourceLoader.exists(mid_path):
		return {}
	var near_mesh: ArrayMesh = _load_height_normalized(near_path, target_h)
	var mid_mesh: ArrayMesh = _load_height_normalized(mid_path, target_h)
	if near_mesh == null or mid_mesh == null:
		return {}
	return {"near": near_mesh, "mid": mid_mesh}


## Loads an owner street item or vehicle GLB, grounded at y = 0 with optional yaw rotation and scale.
static func item_mesh(rel_path: String, yaw_rad: float = 0.0, uniform_scale: float = 1.0, center_xz: bool = true) -> ArrayMesh:
	var key: String = "%s|%.3f|%.3f|%s" % [rel_path, yaw_rad, uniform_scale, str(center_xz)]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var full_path: String = ROOT + rel_path
	if not ResourceLoader.exists(full_path):
		return null
	var raw: ArrayMesh = _load_raw_mesh(full_path)
	if raw == null:
		return null
	var box: AABB = raw.get_aabb()
	var offset: Vector3 = Vector3(
		-(box.position.x + box.size.x * 0.5) if center_xz else 0.0,
		-box.position.y,
		-(box.position.z + box.size.z * 0.5) if center_xz else 0.0
	)
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw_rad).scaled(Vector3.ONE * uniform_scale), Vector3.ZERO) * Transform3D(Basis.IDENTITY, offset)
	var result: ArrayMesh = _load_transformed_mesh(full_path, xf)
	if result != null:
		# Small props have many little surfaces; merging them keeps every prop to a few draw calls.
		result = OwnerBuildingBake.bake(result)
		_mesh_cache[key] = result
	return result


## Loads an owner vehicle GLB, grounded at y = 0, centered in X/Z, scaled to target_length along Z,
## and rotated by yaw_rad (use PI if the caller expects opposite Z forward).
static func vehicle_mesh(rel_path: String, target_length: float, yaw_rad: float = 0.0) -> ArrayMesh:
	var key: String = "veh|%s|%.3f|%.3f" % [rel_path, target_length, yaw_rad]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var full_path: String = ROOT + rel_path
	if not ResourceLoader.exists(full_path):
		return null
	var raw: ArrayMesh = _load_raw_mesh(full_path)
	if raw == null:
		return null
	var box: AABB = raw.get_aabb()
	var cur_len: float = maxf(0.1, box.size.z)
	var sc: float = target_length / cur_len if target_length > 0.0 else 1.0
	var offset: Vector3 = Vector3(
		-(box.position.x + box.size.x * 0.5),
		-box.position.y,
		-(box.position.z + box.size.z * 0.5)
	)
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw_rad).scaled(Vector3.ONE * sc), Vector3.ZERO) * Transform3D(Basis.IDENTITY, offset)
	var result: ArrayMesh = _load_transformed_mesh(full_path, xf)
	if result != null:
		result = OwnerBuildingBake.bake(result)
		_mesh_cache[key] = result
	return result


static func _load_height_normalized(full_path: String, target_h: float) -> ArrayMesh:
	var raw: ArrayMesh = _load_raw_mesh(full_path)
	if raw == null:
		return null
	var box: AABB = raw.get_aabb()
	var sc: float = target_h / maxf(0.1, box.size.y)
	var offset: Vector3 = Vector3(
		-(box.position.x + box.size.x * 0.5),
		-box.position.y,
		-(box.position.z + box.size.z * 0.5)
	)
	var xf: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), Vector3.ZERO) * Transform3D(Basis.IDENTITY, offset)
	return _load_transformed_mesh(full_path, xf)


static func _load_raw_mesh(full_path: String) -> ArrayMesh:
	return _load_transformed_mesh(full_path, Transform3D.IDENTITY)


static func _load_transformed_mesh(full_path: String, extra_xf: Transform3D) -> ArrayMesh:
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
	for mi: MeshInstance3D in nodes:
		var src: Mesh = mi.mesh
		if src == null:
			continue
		var xf: Transform3D = extra_xf * _relative_transform(mi, root)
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
			var surf_idx: int = out.get_surface_count()
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var mat: Material = mi.get_active_material(s)
			if mat == null:
				mat = src.surface_get_material(s)
			if mat != null:
				out.surface_set_material(surf_idx, mat)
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
