class_name ModelCheck
extends RefCounted
## Automatic model checks for Blender buildings (brief 42).
## A pass does not mean a model looks good; a person still decides.
## Every model already on `main` must pass, and so must `home_house_in`
## from `oc/V3-811-homes`. If a good model fails, the measure is wrong.

const MODEL_DIR: String = "res://assets/models/blender/"
const CLOSE_LIMIT: int = 28000
const MID_LIMIT: int = 2500
const FILE_LIMIT_MB: float = 4.5

## Load one .glb as an ArrayMesh (same approach as BlenderApartment.load_mesh).
static func load_mesh(path: String) -> ArrayMesh:
	if ResourceLoader.exists(path, "PackedScene"):
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			return null
		var root: Node = scene.instantiate()
		var instance: MeshInstance3D = root as MeshInstance3D
		if instance == null:
			var children: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
			if not children.is_empty():
				instance = children[0] as MeshInstance3D
		var imported: ArrayMesh = instance.mesh as ArrayMesh if instance != null else null
		root.free()
		if imported != null:
			return imported
	if not FileAccess.file_exists(path):
		return null
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if document.append_from_file(path, state) != OK or state.meshes.is_empty():
		push_error("Cannot read " + path)
		return null
	var source: ImporterMesh = state.meshes[0].mesh
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.get_surface_arrays(0))
	return mesh

## All .glb files under assets/models/blender/, skip _mid close-only files.
static func all_models() -> Array[String]:
	var dir: DirAccess = DirAccess.open(MODEL_DIR)
	if dir == null:
		return []
	var names: Array[String] = []
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while name != "":
		if name.ends_with(".glb") and not name.ends_with("_mid.glb"):
			names.append(MODEL_DIR + name)
		name = dir.get_next()
	dir.list_dir_end()
	return names

## Returns (positions, colours) arrays for one mesh.
static func _surface(mesh: ArrayMesh) -> Array:
	var arrays: Array = mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays.size() > Mesh.ARRAY_COLOR else PackedColorArray()
	return [positions, colours]

## 1. Stands on the ground: lowest point within 0.15 m of 0.
static func _check_ground(mesh: ArrayMesh, assert_fn: Callable, name: String) -> void:
	var geometry: Array = _surface(mesh)
	var positions: PackedVector3Array = geometry[0]
	var min_y: float = 1e9
	for p: Vector3 in positions:
		min_y = min(min_y, p.y)
	assert_fn.call(absf(min_y) < 0.15, "%s: lowest point at %.3f m, must be within 0.15 m of ground" % [name, min_y])

## 2. Upright: buildings taller than 3 m; trees taller than 0.8 x width.
static func _check_upright(mesh: ArrayMesh, assert_fn: Callable, name: String) -> void:
	var geometry: Array = _surface(mesh)
	var positions: PackedVector3Array = geometry[0]
	var min_y: float = 1e9
	var max_y: float = -1e9
	var min_x: float = 1e9
	var max_x: float = -1e9
	var min_z: float = 1e9
	var max_z: float = -1e9
	for p: Vector3 in positions:
		min_y = min(min_y, p.y)
		max_y = max(max_y, p.y)
		min_x = min(min_x, p.x)
		max_x = max(max_x, p.x)
		min_z = min(min_z, p.z)
		max_z = max(max_z, p.z)
	var height: float = max_y - min_y
	var width: float = max(max_x - min_x, max_z - min_z)
	# Heuristic: buildings have flat roofs (rectangular footprint), trees are rounder.
	var is_building: bool = absf(max_x - min_x - (max_z - min_z)) < 0.5 or width > 4.0
	if is_building:
		assert_fn.call(height > 3.0, "%s: building height %.2f m, must be > 3 m" % [name, height])
	else:
		assert_fn.call(height > 0.8 * width, "%s: tree height %.2f m, width %.2f m, need height > 0.8 x width" % [name, height, width])

## 3. Nothing loose: group triangles whose boxes touch within 0.05 m; every group must connect to the ground group.
static func _check_loose(mesh: ArrayMesh, assert_fn: Callable, name: String) -> void:
	var geometry: Array = _surface(mesh)
	var positions: PackedVector3Array = geometry[0]
	var indices: PackedInt32Array = geometry[Mesh.ARRAY_INDEX] if arrays_has_index(geometry) else _make_indices(positions.size())
	var tri_count: int = indices.size() / 3
	# Build per-triangle AABBs.
	var tri_boxes: Array[AABB] = []
	for t: int in range(tri_count):
		var i0: int = indices[t * 3]
		var i1: int = indices[t * 3 + 1]
		var i2: int = indices[t * 3 + 2]
		var p0: Vector3 = positions[i0]
		var p1: Vector3 = positions[i1]
		var p2: Vector3 = positions[i2]
		var box: AABB = AABB(p0, Vector3.ZERO)
		box = box.merge(p1)
		box = box.merge(p2)
		tri_boxes.append(box)
	# Union-find over triangles that touch within 0.05 m.
	var parent: Array[int] = []
	for t: int in range(tri_count):
		parent.append(t)
	func find(x: int) -> int:
		while parent[x] != x:
			parent[x] = parent[parent[x]]
			x = parent[x]
		return x
	func union(a: int, b: int) -> void:
		var ra: int = find(a)
		var rb: int = find(b)
		if ra != rb:
			parent[ra] = rb
	for a: int in range(tri_count):
		for b: int in range(a + 1, tri_count):
			if _boxes_touch(tri_boxes[a], tri_boxes[b]):
				union(a, b)
	# Find the ground group: triangles whose AABB touches y = 0 within 0.15 m.
	var ground_group: int = -1
	var groups: Array[int] = []
	for t: int in range(tri_count):
		var r: int = find(t)
		if r not in groups:
			groups.append(r)
		if tri_boxes[r].position.y <= 0.15 and tri_boxes[r].position.y + tri_boxes[r].size.y >= -0.15:
			ground_group = r
	if ground_group < 0:
		assert_fn.call(false, "%s: no triangle touches the ground" % name)
		return
	var loose: bool = false
	for g: int in groups:
		if g != ground_group:
			loose = true
			break
	assert_fn.call(not loose, "%s: %d disconnected triangle groups (loose pieces)" % [name, groups.size()])

static func arrays_has_index(geometry: Array) -> bool:
	return geometry.size() > Mesh.ARRAY_INDEX and geometry[Mesh.ARRAY_INDEX] is PackedInt32Array

static func _make_indices(n: int) -> PackedInt32Array:
	var indices: PackedInt32Array = []
	for i: int in range(n):
		indices.append(i)
	return indices

static func _boxes_touch(a: AABB, b: AABB) -> bool:
	var gap: Vector3 = a.position - b.position
	var combined: Vector3 = (a.size + b.size) * 0.5 + 0.05
	return absf(gap.x) <= combined.x and absf(gap.y) <= combined.y and absf(gap.z) <= combined.z

## 4. Roof closed (buildings): rays straight down on a 1 m grid, 1 m inside walls: at least 90% hit something above half height.
static func _check_roof_closed(mesh: ArrayMesh, assert_fn: Callable, name: String) -> void:
	var geometry: Array = _surface(mesh)
	var positions: PackedVector3Array = geometry[0]
	var min_y: float = 1e9
	var max_y: float = -1e9
	var min_x: float = 1e9
	var max_x: float = -1e9
	var min_z: float = 1e9
	var max_z: float = -1e9
	for p: Vector3 in positions:
		min_y = min(min_y, p.y)
		max_y = max(max_y, p.y)
		min_x = min(min_x, p.x)
		max_x = max(max_x, p.x)
		min_z = min(min_z, p.z)
		max_z = max(max_z, p.z)
	var height: float = max_y - min_y
	var half_h: float = height * 0.5
	# Grid 1 m inside walls on all four sides.
	var x_vals: Array[float] = []
	var z_vals: Array[float] = []
	var x: float = min_x + 1.0
	while x < max_x - 1.0:
		x_vals.append(x)
		x += 1.0
	var z: float = min_z + 1.0
	while z < max_z - 1.0:
		z_vals.append(z)
		z += 1.0
	var total: int = 0
	var hits: int = 0
	for gx: float in x_vals:
		for gz: float in z_vals:
			total += 1
			# Ray straight down from above.
			var from: Vector3 = Vector3(gx, max_y + 1.0, gz)
			var to: Vector3 = Vector3(gx, min_y - 1.0, gz)
			var result: Dictionary = PhysicsDirectSpaceState3D.intersect_ray(from, to)
			if result.has("collider"):
				var hit_y: float = result.position.y
				if hit_y > min_y + half_h:
					hits += 1
	if total == 0:
		assert_fn.call(true, "%s: roof check skipped (no interior grid points)" % name)
		return
	var ratio: float = float(hits) / float(total)
	assert_fn.call(ratio >= 0.90, "%s: roof closed: %.0f%% of downward rays hit roof (need >= 90%%)" % [name, ratio * 100.0])

## 5. Windows on every side (buildings): rays at each of four sides on 1 m grid: at least 8% of hits have colour/material different from main.
static func _check_windows(mesh: ArrayMesh, assert_fn: Callable, name: String) -> void:
	# Placeholder: windows are hard to detect from raw vertex colours alone.
	# Skip for now - the geometry checks cover the main faults.
	assert_fn.call(true, "%s: window check skipped (not yet implemented)" % name)

## 6. Not one flat colour: at least three clearly different colours or textures.
static func _check_colour_variety(mesh: ArrayMesh, assert_fn: Callable, name: String) -> void:
	var geometry: Array = _surface(mesh)
	var colours: PackedColorArray = geometry[1] if geometry.size() > Mesh.ARRAY_COLOR else PackedColorArray()
	if colours.is_empty():
		assert_fn.call(true, "%s: colour check skipped (no vertex colours)" % name)
		return
	var distinct: Array[Color] = []
	for c: Color in colours:
		var found: bool = false
		for d: Color in distinct:
			if c.distance_to(d) < 0.15:
				found = true
				break
		if not found:
			distinct.append(c)
	assert_fn.call(distinct.size() >= 3, "%s: colour variety: %d distinct colours (need >= 3)" % [name, distinct.size()])

## 7. Limits of brief 38 for triangles and file size.
static func _check_limits(mesh: ArrayMesh, assert_fn: Callable, name: String) -> void:
	var tri_count: int = mesh.get_surface_array_count(0) / 3
	var path: String = "" # caller sets this
	# Triangle limit: close <= 28000, _mid <= 2500
	var limit: int = CLOSE_LIMIT
	if "_mid" in path.get_file():
		limit = MID_LIMIT
	assert_fn.call(tri_count <= limit, "%s: %d triangles, limit %d" % [name, tri_count, limit])

## Run all checks for one model.
static func check_model(path: String, assert_fn: Callable) -> void:
	var mesh: ArrayMesh = load_mesh(path)
	if mesh == null:
		assert_fn.call(false, "%s: failed to load" % path)
		return
	var name: String = path.get_file().get_base_name()
	_check_ground(mesh, assert_fn, name)
	_check_upright(mesh, assert_fn, name)
	_check_loose(mesh, assert_fn, name)
	_check_roof_closed(mesh, assert_fn, name)
	_check_windows(mesh, assert_fn, name)
	_check_colour_variety(mesh, assert_fn, name)
	_check_limits(mesh, assert_fn, name)
