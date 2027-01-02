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

## The suffix of a moving version of a model.
const ANIM: String = "_anim"
const MAX_MOVING_PIECES: int = 12

static var _building_cache: Dictionary = {} # building_id -> {"near", "mid", "far", "base_size"}
static var _info_cache: Dictionary = {} # building_id -> see building_info
static var _tree_cache: Dictionary = {} # key -> {"near", "mid"}
static var _mesh_cache: Dictionary = {} # key -> ArrayMesh


## Drop all model resources held by the validation tool between bounded batches. Runtime callers never need this.
static func clear_caches() -> void:
	_building_cache.clear()
	_info_cache.clear()
	_colour_cache.clear()
	_tree_cache.clear()
	_mesh_cache.clear()
	OwnerBuildingBake.clear_caches()


## The folder of an owner building model: where its description file is, or (for parks and other things that are not zone
## buildings) by its name.
static func model_folder(building_id: String) -> String:
	var folders: Dictionary = OwnerBuildingTable.catalogue().get("folders", {}) as Dictionary
	if folders.has(building_id):
		return str(folders[building_id]).trim_prefix(ROOT)
	var imported: String = ModelDefs.folder_of_model(building_id)
	if not imported.is_empty():
		return imported
	if building_id.begins_with("Street_"):
		return "street_buildings"
	if building_id.begins_with("suburban_house"):
		return "houses"
	for prefix: String in ["rowhouse_", "apartment_", "villa_", "cheap_home_", "construction_small_home", "damaged_home_"]:
		if building_id.begins_with(prefix):
			return "homes"
	if building_id.begins_with("park_"):
		return "parks"
	for prefix: String in ["coal_mine", "factory_", "farm_", "oil_site", "storage_tanks", "warehouse_", "wood_yard", "workshop_"]:
		if building_id.begins_with(prefix):
			return "industry"
	return "towers"


## Returns {"near": ArrayMesh, "mid": ArrayMesh, "far": ArrayMesh, "base_size": Vector3} and more: everything about a model, kept
## in memory from then on. The city's buildings do not use this: they take building_info and load the detail only when near.
## centered in X/Z on the _far footprint with y = 0 at the base and front facade facing +Z.
static func street_building(building_id: String) -> Dictionary:
	if _building_cache.has(building_id):
		return _building_cache[building_id] as Dictionary
	var pack: Dictionary = _make_info(building_id)
	if not pack.is_empty():
		var detail: Dictionary = building_detail(building_id)
		if detail.is_empty():
			pack = {}
		else:
			pack.merge(detail)
	_building_cache[building_id] = pack
	return pack


## What is needed to place a model and draw it from far away: {"base_size", "far_tris", "generic_far", "far_colour", "offset"},
## and "far" (the box mesh) unless the model is drawn with the shared plain box. The near and middle files are not read.
## {} when a file is missing or the far file does not load.
static func building_info(building_id: String) -> Dictionary:
	if _info_cache.has(building_id):
		return _info_cache[building_id] as Dictionary
	var info: Dictionary = _make_info(building_id)
	if bool(info.get("generic_far", false)):
		info.erase("far")
	_info_cache[building_id] = info
	return info


static var _colour_cache: Dictionary = {}


## The colour a model looks from far away (its walls and roof averaged), as the eye sees it. Used to keep two neighbours apart.
static func model_colour(building_id: String) -> Color:
	if _colour_cache.has(building_id):
		return _colour_cache[building_id] as Color
	var info: Dictionary = building_info(building_id)
	var col: Color = Color(0.5, 0.5, 0.5)
	if not info.is_empty():
		if info.has("far"):
			col = OwnerBuildingBake.far_average(info["far"] as Mesh).linear_to_srgb()
		else:
			col = (info["far_colour"] as Color).linear_to_srgb()
	_colour_cache[building_id] = col
	return col


## True when two models would look like the same colour standing side by side: the same hue (or both grey) and nearly the same lightness.
static func similar_colour(a: Color, b: Color) -> bool:
	if absf(a.v - b.v) > 0.16:
		return false
	var grey_a: bool = a.s < 0.14
	var grey_b: bool = b.s < 0.14
	if grey_a or grey_b:
		return grey_a and grey_b
	var dh: float = absf(a.h - b.h)
	dh = minf(dh, 1.0 - dh)
	return dh < 0.07 and absf(a.s - b.s) < 0.3


## The near and middle levels: {"near", "mid", "near_tris", "mid_tris"}, or {} when they do not load. Not kept here: the caller
## holds them for as long as it draws the model, and the memory is freed when it lets them go.
static func building_detail(building_id: String) -> Dictionary:
	if _building_cache.has(building_id):
		var full: Dictionary = _building_cache[building_id] as Dictionary
		if full.is_empty():
			return {}
		var kept: Dictionary = {"near": full["near"], "mid": full["mid"], "near_tris": full["near_tris"], "mid_tris": full["mid_tris"]}
		if full.has("motion"):
			kept["motion"] = full["motion"]
		return kept
	var info: Dictionary = building_info(building_id)
	var paths: Dictionary = building_files(building_id)
	if info.is_empty() or paths.is_empty():
		return {}
	var xf: Transform3D = Transform3D(Basis.IDENTITY, info["offset"] as Vector3)
	var near_raw: ArrayMesh = _load_transformed_mesh(str(paths["near"]), xf)
	var mid_raw: ArrayMesh = _load_transformed_mesh(str(paths["mid"]), xf)
	if near_raw == null or mid_raw == null:
		return {}
	# Few surfaces, shared calm materials (see OwnerBuildingBake). Shapes are untouched.
	var near_mesh: ArrayMesh = OwnerBuildingBake.bake(near_raw)
	var mid_mesh: ArrayMesh = OwnerBuildingBake.bake(mid_raw)
	# Roof things (real boxes) on the tower models at the near and middle levels. The far box stays a plain box of 12 triangles;
	# its roof gets its objects from the shader.
	var folder: String = str(paths["folder"])
	if (folder == "street_buildings" or folder == "towers") and not building_id.begins_with("Street_"):
		for mesh: ArrayMesh in [near_mesh, mid_mesh]:
			OwnerBuildingBake.add_roof_props(mesh, info["base_size"] as Vector3, building_id.hash())
	var out: Dictionary = {"near": near_mesh, "mid": mid_mesh, "near_tris": triangle_count(near_mesh), "mid_tris": triangle_count(mid_mesh)}
	if str(paths["near"]).ends_with(ANIM + "_near.glb"):
		var motion: Dictionary = load_motion(str(paths["near"]), xf)
		if not motion.is_empty():
			out["motion"] = motion
	return out


## {"near", "mid", "far", "folder"}: the model's files, or {} when the near or far one is missing.
static func building_files(building_id: String) -> Dictionary:
	if building_id.is_empty():
		return {}
	var folder: String = model_folder(building_id)
	# A moving version of the design (<id>_anim, beside it) is the look of the building when there is one.
	var animated: String = "%s%s/%s%s_near.glb" % [ROOT, folder, building_id, ANIM]
	if ResourceLoader.exists(animated) and ResourceLoader.exists("%s%s/%s%s_far.glb" % [ROOT, folder, building_id, ANIM]):
		building_id += ANIM
	var far_path: String = "%s%s/%s_far.glb" % [ROOT, folder, building_id]
	var mid_path: String = "%s%s/%s_mid.glb" % [ROOT, folder, building_id]
	var near_path: String = "%s%s/%s_near.glb" % [ROOT, folder, building_id]
	if not ResourceLoader.exists(mid_path):
		# The suburban houses come as a near and a far file only: the near one serves as the middle level too.
		mid_path = near_path
	if not ResourceLoader.exists(near_path) or not ResourceLoader.exists(far_path):
		return {}
	return {"near": near_path, "mid": mid_path, "far": far_path, "folder": folder}


static func _make_info(building_id: String) -> Dictionary:
	var paths: Dictionary = building_files(building_id)
	if paths.is_empty():
		return {}
	var folder: String = str(paths["folder"])
	var far_raw: ArrayMesh = _load_raw_mesh(str(paths["far"]))
	if far_raw == null:
		return {}
	var far_box: AABB = far_raw.get_aabb()
	var offset: Vector3 = Vector3(
		-(far_box.position.x + far_box.size.x * 0.5),
		-far_box.position.y,
		-(far_box.position.z + far_box.size.z * 0.5)
	)
	var far_mesh: ArrayMesh = _load_transformed_mesh(str(paths["far"]), Transform3D(Basis.IDENTITY, offset))
	if far_mesh == null:
		return {}
	for s: int in range(far_mesh.get_surface_count()):
		var fm: BaseMaterial3D = far_mesh.surface_get_material(s) as BaseMaterial3D
		if fm != null and fm.albedo_texture != null:
			far_mesh.surface_set_material(s, OwnerBuildingBake.far_material(fm))
	if folder != "street_buildings" and folder != "towers" and folder != "parks":
		# The far boxes of houses and industry have six to twenty little surfaces; joined, each model costs two or three draw calls, not eight.
		far_mesh = OwnerBuildingBake.bake(far_mesh)
	if folder == "street_buildings" or folder == "towers":
		# Glass towers get windows drawn by the shader at every level; brick rows keep their pattern and get their own colours.
		var glass_tower: bool = building_id.begins_with("Skyscraper") or building_id.begins_with("Building-Big-Wide")
		var hue: float = float(building_id.hash() % 3)
		# The near and middle levels keep the model's own textured walls and glass (its preview look); the shader draws the far level.
		OwnerBuildingBake.apply_facade(far_mesh, 1 if glass_tower else 0, far_box.size, hue)
	# Models whose far box has three or more surfaces (homes, shops, industry) are drawn far away as one shared box in their average colour:
	# one draw call for all of them together. Houses and towers keep their own picture boxes (one surface each).
	var plain: bool = folder != "street_buildings" and folder != "towers" and far_mesh.get_surface_count() >= 3
	var walls_roof: Dictionary = OwnerBuildingBake.far_wall_roof(far_mesh) if plain else {}
	return {
		"far": far_mesh,
		"far_tris": triangle_count(far_mesh),
		"generic_far": plain,
		"far_colour": walls_roof["wall"] if plain else Color.WHITE,
		"roof_colour": walls_roof["roof"] if plain else Color.WHITE,
		"base_size": far_box.size,
		"offset": offset,
	}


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
## A piece of the construction kit: {"still": ArrayMesh, "motion": Dictionary (empty when the piece does not move)}, or {}
## when the file is missing. Standing pieces are read in their resting pose.
static func kit_piece(piece_id: String, clip: String = "") -> Dictionary:
	var key: String = "kit|%s|%s" % [piece_id, clip]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Dictionary
	var full_path: String = "%sstreet_items/%s_near.glb" % [ROOT, piece_id]
	if not ResourceLoader.exists(full_path):
		return {}
	var motion: Dictionary = load_motion(full_path, Transform3D.IDENTITY, clip, false) if not clip.is_empty() else {}
	var still: ArrayMesh = motion["still"] as ArrayMesh if not motion.is_empty() else _load_raw_mesh(full_path)
	if still == null:
		return {}
	var piece: Dictionary = {"still": still, "motion": motion}
	_mesh_cache[key] = piece
	return piece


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
	var merged: ArrayMesh = _merge_nodes(nodes, root, extra_xf)
	root.free()
	return merged


## The animated pieces of a model file: {"still": mesh of what never moves, "parts": [{"mesh", "frames"}], "length": seconds},
## or {} when nothing in it moves. Every frame of every moving piece is worked out here, so drawing them is only a lookup.
## clip: which animation to use ("" takes the first). bake: false keeps the model's own materials (see-through netting, dust).
static func load_motion(full_path: String, extra_xf: Transform3D, clip: String = "", bake: bool = true) -> Dictionary:
	var scene: PackedScene = ResourceLoader.load(full_path) as PackedScene
	if scene == null:
		return {}
	var root: Node = scene.instantiate()
	var players: Array[Node] = root.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		root.free()
		return {}
	var player: AnimationPlayer = players[0] as AnimationPlayer
	var names: PackedStringArray = player.get_animation_list()
	var anim: Animation = null
	for n: String in names:
		# Godot takes "_cycle" and "_loop" off the name of a clip when it reads the file.
		if n != "RESET" and (clip.is_empty() or n == clip or n == clip.trim_suffix("_cycle").trim_suffix("_loop")):
			anim = player.get_animation(n)
			break
	var base_node: Node = player.get_node_or_null(player.root_node)
	if anim == null or base_node == null:
		root.free()
		return {}
	var tracks: Array = [] # [track, node]
	var movers: Dictionary = {} # Node -> true
	for t: int in range(anim.get_track_count()):
		var kind: int = anim.track_get_type(t)
		if kind != Animation.TYPE_POSITION_3D and kind != Animation.TYPE_ROTATION_3D and kind != Animation.TYPE_SCALE_3D:
			continue
		var node: Node3D = base_node.get_node_or_null(NodePath(anim.track_get_path(t).get_concatenated_names())) as Node3D
		if node == null or anim.track_get_key_count(t) == 0:
			continue
		tracks.append([t, node])
		movers[node] = true
	var nodes: Array[MeshInstance3D] = []
	_collect_meshes(root, nodes)
	var still: Array[MeshInstance3D] = []
	var moving: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in nodes:
		var cur: Node = mi
		while cur != null and not movers.has(cur):
			cur = cur.get_parent()
		if cur != null and moving.size() < MAX_MOVING_PIECES:
			moving.append(mi)
		else:
			still.append(mi)
	if moving.is_empty():
		root.free()
		return {}
	var parts: Array = []
	for mi: MeshInstance3D in moving:
		var one: Array[MeshInstance3D] = [mi]
		var mesh: ArrayMesh = _merge_nodes(one, mi, Transform3D.IDENTITY)
		if mesh != null:
			parts.append({"node": mi, "mesh": OwnerBuildingBake.bake(mesh) if bake else mesh, "frames": [] as Array[Transform3D]})
	var length: float = maxf(0.1, anim.length)
	var count: int = clampi(roundi(length * 12.0), 2, 120)
	for f: int in range(count):
		var time: float = length * float(f) / float(count)
		for entry: Array in tracks:
			var t: int = int(entry[0])
			var node: Node3D = entry[1] as Node3D
			match anim.track_get_type(t):
				Animation.TYPE_POSITION_3D:
					node.position = anim.position_track_interpolate(t, time)
				Animation.TYPE_ROTATION_3D:
					node.quaternion = anim.rotation_track_interpolate(t, time)
				Animation.TYPE_SCALE_3D:
					# Never quite zero: a flat piece cannot be turned back into a transform.
					node.scale = anim.scale_track_interpolate(t, time).maxf(0.001)
		for part: Dictionary in parts:
			(part["frames"] as Array[Transform3D]).append(extra_xf * _relative_transform(part["node"] as Node3D, root))
	for part: Dictionary in parts:
		part.erase("node")
	var body: ArrayMesh = _merge_nodes(still, root, extra_xf) if not still.is_empty() else null
	root.free()
	return {"still": (OwnerBuildingBake.bake(body) if bake else body) if body != null else ArrayMesh.new(), "parts": parts, "length": length}


## Joins the meshes of some nodes into one, as seen from root and then moved by extra_xf.
static func _merge_nodes(nodes: Array[MeshInstance3D], root: Node, extra_xf: Transform3D) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	# Files with hundreds of little parts (the suburban houses with their grass and fences) are joined per material,
	# because one mesh holds at most 256 surfaces.
	var total_surfaces: int = 0
	for mi0: MeshInstance3D in nodes:
		if mi0.mesh != null:
			total_surfaces += mi0.mesh.get_surface_count()
	var join: bool = total_surfaces > 120
	var buckets: Dictionary = {} # Material -> Array of surface arrays
	var bucket_order: Array[Material] = []
	for mi: MeshInstance3D in nodes:
		var src: Mesh = mi.mesh
		if src == null:
			continue
		var xf: Transform3D = extra_xf * _relative_transform(mi, root)
		# Flattened helper nodes can have a singular basis; keep finite normals and geometry.
		var norm_basis: Basis = Basis.IDENTITY
		if absf(xf.basis.determinant()) > 0.000001:
			norm_basis = xf.basis.inverse().transposed()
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
	# Reserve the final surface for overflow geometry if the file exceeds the engine limit.
	# Keep all triangles; only overflow materials fall back to the default material.
	var overflow: Array = []
	var max_surfaces: int = RenderingServer.MAX_MESH_SURFACES
	var over_limit: bool = bucket_order.size() > max_surfaces
	for mat_key: Material in bucket_order:
		if over_limit and out.get_surface_count() >= max_surfaces - 1:
			overflow.append_array(buckets[mat_key] as Array)
			continue
		var joined: Array = _join_arrays(buckets[mat_key] as Array)
		var idx: int = out.get_surface_count()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, joined)
		if mat_key != null and out.get_surface_count() > idx:
			out.surface_set_material(idx, mat_key)
	if not overflow.is_empty():
		push_warning("Model exceeds material surface limit; overflow geometry uses the default material.")
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _join_arrays(overflow))
	return out if out.get_surface_count() > 0 else null


## Joins several surfaces that share one material into one (positions, normals, tangents, texture coordinates and indices).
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
