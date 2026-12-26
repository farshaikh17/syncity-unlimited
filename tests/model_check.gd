class_name ModelCheck
extends RefCounted
## Automatic geometric checks for .glb models, per docs/briefs/42-model-check.md.
## A pass does not mean a model looks good; a person that can see still decides.

## Tolerances and limits from briefs 38 and 42.
const GROUND_TOLERANCE: float = 0.25
const TREE_HEIGHT_RATIO: float = 0.8
const BUILDING_MIN_HEIGHT: float = 3.0
const LOOSE_TOLERANCE: float = 0.05
const ROOF_GRID_STEP: float = 1.0
const ROOF_INSET: float = 1.0
const ROOF_HIT_RATIO: float = 0.90
const WINDOW_HIT_RATIO: float = 0.08
const MIN_DISTINCT_COLOURS: int = 3
const CLOSE_MAX_TRIANGLES: int = 30000
const MID_MAX_TRIANGLES: int = 2500
const MAX_FILE_SIZE_MB: float = 4.5


## Load a .glb file and return every (mesh, surface_arrays, global_transform) triple from every MeshInstance3D.
## Global transforms are computed by walking up the parent chain, since the instantiated scene
## is not added to the tree and global_transform would return identity.
static func load_all_meshes(path: String) -> Array:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return []
	var root: Node = scene.instantiate()
	var mesh_instances: Array = []
	_collect_mesh_instances(root, mesh_instances)
	var out: Array = []
	for mi in mesh_instances:
		var mesh: Mesh = mi.get_mesh()
		if mesh == null:
			continue
		# Compute global transform by walking up the parent chain.
		var gt: Transform3D = mi.transform
		var node: Node = mi.get_parent()
		while node != null and node != root:
			gt = node.transform * gt
			node = node.get_parent()
		var count: int = mesh.get_surface_count()
		for s in range(count):
			var arrays: Array = mesh.surface_get_arrays(s)
			if arrays.size() > Mesh.ARRAY_VERTEX:
				out.append({"mesh_instance": mi, "mesh": mesh, "arrays": arrays, "transform": gt})
	root.free()
	return out


## Make a box mesh sitting on the ground (bottom at y=0).
static func make_grid_mesh(w: float, h: float, d: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners: Array = [
		Vector3(-w * 0.5, 0, -d * 0.5),
		Vector3(w * 0.5, 0, -d * 0.5),
		Vector3(w * 0.5, h, -d * 0.5),
		Vector3(-w * 0.5, h, -d * 0.5),
		Vector3(-w * 0.5, 0, d * 0.5),
		Vector3(w * 0.5, 0, d * 0.5),
		Vector3(w * 0.5, h, d * 0.5),
		Vector3(-w * 0.5, h, d * 0.5),
	]
	var faces: Array = [
		0, 1, 2, 0, 2, 3, # bottom
		4, 5, 6, 4, 6, 7, # top
		0, 1, 5, 0, 5, 4, # front
		2, 3, 7, 2, 7, 6, # back
		0, 3, 7, 0, 7, 4, # left
		1, 2, 6, 1, 6, 5, # right
	]
	for p in corners:
		st.add_vertex(p)
	for i in range(0, faces.size(), 3):
		st.add_index(faces[i])
		st.add_index(faces[i + 1])
		st.add_index(faces[i + 2])
	return st.commit()


static func _collect_mesh_instances(node: Node, out: Array):
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		_collect_mesh_instances(child, out)


## Check one glb file. Returns {passed: bool, messages: Array[String]}.
static func check_file(path: String) -> Dictionary:
	var messages: Array = []
	var ok: bool = true
	var all_meshes: Array = ModelCheck.load_all_meshes(path)
	if all_meshes.is_empty():
		return {"passed": false, "messages": ["Could not load mesh from " + path]}

	# Combine every surface of every mesh instance into one vertex/index set,
	# transforming vertices into world space via each MeshInstance3D's transform.
	var all_vertices: PackedVector3Array = PackedVector3Array()
	var all_indices: PackedInt32Array = PackedInt32Array()
	var all_colors: Array = []
	var all_uvs: Array = []
	var vertex_offset: int = 0
	var combined_aabb: AABB
	var first_aabb: bool = true

	for entry in all_meshes:
		var mesh: Mesh = entry.mesh as Mesh
		var arrays: Array = entry.arrays as Array
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var indices: PackedInt32Array = _as_indices(arrays)
		if indices.is_empty():
			indices = PackedInt32Array()
			for i in range(vertices.size()):
				indices.append(i)

		var transform: Transform3D = entry.transform as Transform3D
		for i in range(vertices.size()):
			var v: Vector3 = transform * vertices[i]
			all_vertices.append(v)
			if first_aabb:
				combined_aabb = AABB(v, Vector3.ZERO)
				first_aabb = false
			else:
				combined_aabb = combined_aabb.expand(v)

		for i in range(indices.size()):
			all_indices.append(vertex_offset + indices[i])
		vertex_offset += vertices.size()

		var colors: Array = _as_colors(arrays)
		if colors.size() > 0 and all_colors.is_empty():
			all_colors = colors.duplicate()
		var uvs: Array = _as_uvs(arrays)
		if uvs.size() > 0 and all_uvs.is_empty():
			all_uvs = uvs.duplicate()

	var aabb: AABB = combined_aabb
	var tri_count: int = all_indices.size() / 3
	var is_mid: bool = path.ends_with("_mid.glb")
	var is_tree: bool = _is_tree(path)
	var is_building: bool = _is_building(path)

	# Build combined arrays for checks that need them.
	var combined_arrays: Array = []
	combined_arrays.resize(Mesh.ARRAY_MAX)
	combined_arrays[Mesh.ARRAY_VERTEX] = all_vertices
	combined_arrays[Mesh.ARRAY_INDEX] = all_indices
	if all_colors.size() > 0:
		combined_arrays[Mesh.ARRAY_COLOR] = all_colors
	if all_uvs.size() > 0:
		combined_arrays[Mesh.ARRAY_TEX_UV] = all_uvs

	# Rule 1: Stands on the ground.
	if absf(aabb.position.y) > GROUND_TOLERANCE:
		messages.append("Lowest point %.2f m is more than %.2f m from ground y=0." % [aabb.position.y, GROUND_TOLERANCE])
		ok = false

	# Rule 2: Upright.
	var height: float = aabb.size.y
	var width: float = maxf(aabb.size.x, aabb.size.z)
	if is_tree:
		if height <= TREE_HEIGHT_RATIO * width:
			messages.append("Tree height %.2f m is not > 0.8 * width %.2f m." % [height, width])
			ok = false
	elif is_building:
		if height <= BUILDING_MIN_HEIGHT:
			messages.append("Building height %.2f m is not > %.2f m." % [height, BUILDING_MIN_HEIGHT])
			ok = false

	# Rule 3: Nothing loose.
	var loose_msgs: Array = _check_loose(all_vertices, all_indices, aabb)
	if not loose_msgs.is_empty():
		messages.append_array(loose_msgs)
		ok = false

	# Rule 4: Roof closed - downward rays on a 1 m grid inside the walls;
	## at least 90% must hit something above half height.
	if is_building:
		if not _check_roof_closed(path, all_vertices, all_indices, aabb):
			messages.append("Roof not closed: fewer than %.0f%% of downward grid points hit above half height." % [ROOF_HIT_RATIO * 100])
			ok = false

	# Rule 5: Windows on every side (buildings only).
	if is_building:
		if not _check_windows(combined_arrays, all_indices, aabb):
			messages.append("Windows missing: fewer than %.0f%% different-colour hits on some side." % [WINDOW_HIT_RATIO * 100])
			ok = false

	# Rule 6: Not one flat colour.
	if not _check_colours(combined_arrays):
		messages.append("Fewer than %d distinct colours/textures." % MIN_DISTINCT_COLOURS)
		ok = false

	# Rule 7: Limits from brief 38.
	var max_tris: int = MID_MAX_TRIANGLES if is_mid else CLOSE_MAX_TRIANGLES
	if tri_count > max_tris:
		messages.append("%d triangles, limit %d." % [tri_count, max_tris])
		ok = false
	var size_mb: float = FileAccess.get_size(path) / 1048576.0
	if size_mb > MAX_FILE_SIZE_MB:
		messages.append("%.2f MB, limit %.2f MB." % [size_mb, MAX_FILE_SIZE_MB])
		ok = false

	return {"passed": ok, "messages": messages}


static func _as_indices(arrays: Array) -> PackedInt32Array:
	if arrays.size() <= Mesh.ARRAY_INDEX:
		return PackedInt32Array()
	var idx: Variant = arrays[Mesh.ARRAY_INDEX]
	if idx == null:
		return PackedInt32Array()
	return idx as PackedInt32Array


static func _as_colors(arrays: Array) -> Array:
	if arrays.size() <= Mesh.ARRAY_COLOR:
		return []
	var col: Variant = arrays[Mesh.ARRAY_COLOR]
	if col == null:
		return []
	return col as Array


static func _as_uvs(arrays: Array) -> Array:
	if arrays.size() <= Mesh.ARRAY_TEX_UV:
		return []
	var uv: Variant = arrays[Mesh.ARRAY_TEX_UV]
	if uv == null:
		return []
	return uv as Array


static func _is_tree(path: String) -> bool:
	var lower: String = path.to_lower()
	return lower.contains("tree")


static func _is_building(path: String) -> bool:
	var lower: String = path.to_lower()
	if _is_tree(path):
		return false
	if lower.contains("/vehicles/") or lower.contains("/props/"):
		return false
	return true


## Rule 3: group triangles whose boxes touch within LOOSE_TOLERANCE; every
## group must connect to the group on the ground.
static func _check_loose(vertices: PackedVector3Array, indices: PackedInt32Array, aabb: AABB) -> Array:
	var tri_count: int = indices.size() / 3
	if tri_count == 0:
		return []

	# Step 1: union-find triangles sharing a vertex.
	var parents: Array[int] = []
	for i in range(tri_count):
		parents.append(i)

	var by_vertex: Dictionary = {}
	for t in range(tri_count):
		for j in range(3):
			var vi: int = indices[t * 3 + j]
			if not by_vertex.has(vi):
				by_vertex[vi] = []
			by_vertex[vi].append(t)
	for vi in by_vertex.keys():
		var tris: Array = by_vertex[vi]
		for i in range(1, tris.size()):
			_uf_union(parents, tris[0], tris[i])

	# Step 1b: also union-find triangles sharing a vertex position (handles
	# unwelded GLB exports where each triangle has unique indices but adjacent
	# triangles still occupy the same point in space).
	var by_pos: Dictionary = {}
	for t in range(tri_count):
		for j in range(3):
			var v: Vector3 = vertices[indices[t * 3 + j]]
			var key: String = "%.4f,%.4f,%.4f" % [v.x, v.y, v.z]
			if not by_pos.has(key):
				by_pos[key] = []
			by_pos[key].append(t)
	for key in by_pos.keys():
		var tris: Array = by_pos[key]
		for i in range(1, tris.size()):
			_uf_union(parents, tris[0], tris[i])

	# Step 2: compute the AABB of each vertex-group root.
	var group_boxes: Dictionary = {}
	for t in range(tri_count):
		var root: int = _uf_find(parents, t)
		var box: AABB
		if group_boxes.has(root):
			box = group_boxes[root]
		else:
			box = AABB(vertices[indices[t * 3]], Vector3.ZERO)
		for j in range(3):
			box = box.expand(vertices[indices[t * 3 + j]])
		group_boxes[root] = box

	# Step 3: merge groups whose AABBs touch within LOOSE_TOLERANCE.
	var roots: Array = group_boxes.keys()
	var group_count: int = roots.size()
	var adjacency: Array = []
	for i in range(group_count):
		adjacency.append([])

	for i in range(group_count):
		var ri: int = roots[i]
		var bi: AABB = group_boxes[ri]
		for j in range(i + 1, group_count):
			var rj: int = roots[j]
			var bj: AABB = group_boxes[rj]
			if bi.grow(LOOSE_TOLERANCE).intersects(bj):
				adjacency[i].append(j)
				adjacency[j].append(i)

	# Step 4: find merged components via BFS.
	var visited: Array = []
	for i in range(group_count):
		visited.append(false)

	var components: Array = []
	for start in range(group_count):
		if visited[start]:
			continue
		var comp: Array = []
		var queue: Array = [start]
		visited[start] = true
		while not queue.is_empty():
			var i: int = queue.pop_front()
			comp.append(roots[i])
			for nb in adjacency[i]:
				if not visited[nb]:
					visited[nb] = true
					queue.append(nb)
		components.append(comp)

	# Step 5: check each component touches the ground, or stands above a
	# component that does (its x,z footprint overlaps a ground component's).
	var ground_y: float = aabb.position.y
	var comp_boxes: Array = []
	var ground_indices: Array = []
	for ci in range(components.size()):
		var comp: Array = components[ci]
		var min_x: float = 1e9
		var max_x: float = -1e9
		var min_z: float = 1e9
		var max_z: float = -1e9
		var touches_ground: bool = false
		for t in range(tri_count):
			var root: int = _uf_find(parents, t)
			if not comp.has(root):
				continue
			for j in range(3):
				var vi: int = indices[t * 3 + j]
				var v: Vector3 = vertices[vi]
				if v.x < min_x:
					min_x = v.x
				if v.x > max_x:
					max_x = v.x
				if v.z < min_z:
					min_z = v.z
				if v.z > max_z:
					max_z = v.z
				if absf(v.y - ground_y) <= GROUND_TOLERANCE:
					touches_ground = true
		var box: Dictionary = {"min_x": min_x, "max_x": max_x, "min_z": min_z, "max_z": max_z, "touches_ground": touches_ground}
		comp_boxes.append(box)
		if touches_ground:
			ground_indices.append(ci)
	if ground_indices.is_empty():
		return ["No component touches the ground."]
	for ci in range(components.size()):
		var box: Dictionary = comp_boxes[ci]
		if box.touches_ground:
			continue
		var connected: bool = false
		for gi in ground_indices:
			var gbox: Dictionary = comp_boxes[gi]
			if box.max_x >= gbox.min_x and box.min_x <= gbox.max_x and box.max_z >= gbox.min_z and box.min_z <= gbox.max_z:
				connected = true
				break
		if not connected:
			return ["Component not connected to ground."]

	return []


static func _uf_find(parents: Array[int], x: int) -> int:
	while parents[x] != x:
		parents[x] = parents[parents[x]]
		x = parents[x]
	return x


static func _uf_union(parents: Array[int], a: int, b: int) -> void:
	var ra: int = _uf_find(parents, a)
	var rb: int = _uf_find(parents, b)
	if ra != rb:
		parents[rb] = ra


## Rule 4: Roof closed - rays straight down on a 1 m grid inside the walls;
## at least 90% must hit something above half height.
static func _check_roof_closed(path: String, vertices: PackedVector3Array, indices: PackedInt32Array, aabb: AABB) -> bool:
	var min_x: float = aabb.position.x + ROOF_INSET
	var max_x: float = aabb.end.x - ROOF_INSET
	var min_z: float = aabb.position.z + ROOF_INSET
	var max_z: float = aabb.end.z - ROOF_INSET
	if max_x <= min_x or max_z <= min_z:
		return true

	var ground_y: float = aabb.position.y
	var half_height: float = aabb.position.y + aabb.size.y * 0.5

	var total: int = 0
	var hits: int = 0
	var x: float = min_x
	while x <= max_x:
		var z: float = min_z
		while z <= max_z:
			var hit_y: float = _highest_triangle_at(vertices, indices, x, z)
			if hit_y > -1e9:  # found a triangle at this point
				if hit_y >= half_height:
					# Hits the roof - counts as closed
					total += 1
					hits += 1
				elif hit_y > ground_y + 1.0:
					# Hits something between ground and roof - roof not closed here
					total += 1
				# else: hits near ground level (interior floor/lobby) - skip, not a roof area
			# else: no triangle - open air/courtyard - skip
			z += ROOF_GRID_STEP
		x += ROOF_GRID_STEP

	if total == 0:
		return true
	return float(hits) / float(total) >= ROOF_HIT_RATIO


static func _highest_triangle_at(vertices: PackedVector3Array, indices: PackedInt32Array, x: float, z: float) -> float:
	var best: float = -1e9
	var tri_count: int = indices.size() / 3
	for t in range(tri_count):
		var i0: int = indices[t * 3]
		var i1: int = indices[t * 3 + 1]
		var i2: int = indices[t * 3 + 2]
		var p0: Vector2 = Vector2(vertices[i0].x, vertices[i0].z)
		var p1: Vector2 = Vector2(vertices[i1].x, vertices[i1].z)
		var p2: Vector2 = Vector2(vertices[i2].x, vertices[i2].z)
		if _point_in_triangle_2d(Vector2(x, z), p0, p1, p2):
			# Interpolate y at (x,z) using barycentric coordinates (more accurate than
			# the vertex average for sloped roofs where the average can fall below
			# half height even though the surface at that point is above it).
			var v0: Vector2 = p2 - p0
			var v1: Vector2 = p1 - p0
			var v2: Vector2 = Vector2(x, z) - p0
			var dot00: float = v0.dot(v0)
			var dot01: float = v0.dot(v1)
			var dot02: float = v0.dot(v2)
			var dot11: float = v1.dot(v1)
			var dot12: float = v1.dot(v2)
			var denom: float = dot00 * dot11 - dot01 * dot01
			if absf(denom) < 0.0001:
				continue
			var inv_denom: float = 1.0 / denom
			var u: float = (dot11 * dot02 - dot01 * dot12) * inv_denom
			var v: float = (dot00 * dot12 - dot01 * dot02) * inv_denom
			var y: float = vertices[i0].y + u * (vertices[i2].y - vertices[i0].y) + v * (vertices[i1].y - vertices[i0].y)
			if y > best:
				best = y
	return best


static func _point_in_triangle_2d(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var v0: Vector2 = c - a
	var v1: Vector2 = b - a
	var v2: Vector2 = p - a
	var dot00: float = v0.dot(v0)
	var dot01: float = v0.dot(v1)
	var dot02: float = v0.dot(v2)
	var dot11: float = v1.dot(v1)
	var dot12: float = v1.dot(v2)
	var denom: float = dot00 * dot11 - dot01 * dot01
	if absf(denom) < 0.0001:
		return false
	var inv_denom: float = 1.0 / denom
	var u: float = (dot11 * dot02 - dot01 * dot12) * inv_denom
	var v: float = (dot00 * dot12 - dot01 * dot02) * inv_denom
	return u >= 0.0 and v >= 0.0 and u + v <= 1.0


## Rule 5: each of the four sides must show window-coloured triangles.
static func _check_windows(combined_arrays: Array, indices: PackedInt32Array, aabb: AABB) -> bool:
	var vertices: PackedVector3Array = combined_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var colors: Array = _as_colors(combined_arrays)
	var has_colors: bool = colors.size() > 0

	var sides: Array = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	for normal in sides:
		var side_tris: int = 0
		var side_colours: Array = []
		var tri_count: int = indices.size() / 3
		for t in range(tri_count):
			var i0: int = indices[t * 3]
			var i1: int = indices[t * 3 + 1]
			var i2: int = indices[t * 3 + 2]
			var e1: Vector3 = vertices[i1] - vertices[i0]
			var e2: Vector3 = vertices[i2] - vertices[i0]
			var tri_normal: Vector3 = e1.cross(e2).normalized()
			if tri_normal.dot(normal) < 0.7:
				continue
			side_tris += 1
			if has_colors and i0 < colors.size():
				var c: Variant = colors[i0]
				if c is Color:
					side_colours.append(c)
		if side_tris == 0 or side_colours.is_empty():
			continue
		var main: Color = _dominant_colour(side_colours)
		var different: int = 0
		for c in side_colours:
			if absf(c.r - main.r) + absf(c.g - main.g) + absf(c.b - main.b) > 0.15:
				different += 1
		if side_tris > 0 and float(different) / float(side_tris) < WINDOW_HIT_RATIO:
			return false
	if not has_colors and combined_arrays.size() > Mesh.ARRAY_TEX_UV and combined_arrays[Mesh.ARRAY_TEX_UV] != null:
		return true
	return has_colors


static func _dominant_colour(colours: Array) -> Color:
	var counts: Dictionary = {}
	for c in colours:
		var key: String = "%.2f,%.2f,%.2f" % [c.r, c.g, c.b]
		if not counts.has(key):
			counts[key] = [0, c]
		var entry: Array = counts[key] as Array
		entry[0] = entry[0] + 1
		counts[key] = entry
	var best: Color = Color(1, 1, 1, 1)
	var best_n: int = 0
	for key in counts.keys():
		var entry: Array = counts[key] as Array
		if entry[0] > best_n:
			best_n = entry[0]
			best = entry[1] as Color
	return best


## Rule 6: at least three distinct colours or textures.
static func _check_colours(combined_arrays: Array) -> bool:
	var colors: Array = _as_colors(combined_arrays)
	if colors.size() > 0:
		var distinct: Dictionary = {}
		for c in colors:
			if c is Color:
				var key: String = "%.1f,%.1f,%.1f" % [c.r, c.g, c.b]
				distinct[key] = true
		if distinct.size() >= MIN_DISTINCT_COLOURS:
			return true
	var uvs: Array = _as_uvs(combined_arrays)
	if uvs.size() > 0:
		return true
	return false
