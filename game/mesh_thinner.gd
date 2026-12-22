class_name MeshThinner
extends RefCounted
## Makes a cheaper copy of a model for far views by leaving out its small separate pieces (railings, vents, plants, benches).
## What stays is untouched, so the outline and the colours of the model do not change.


## Leaves out every separate piece whose longest side is shorter than min_size, and rods thinner than a tenth of it.
static func thinned(source: ArrayMesh, min_size: float) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	for s: int in range(source.get_surface_count()):
		_thin_surface(source, s, min_size, out)
	return out if out.get_surface_count() > 0 else source


static func triangle_count(mesh: Mesh) -> int:
	var total: int = 0
	for s: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(s)
		var ids: Variant = arrays[Mesh.ARRAY_INDEX]
		total += ((ids as PackedInt32Array).size() if ids != null and not (ids as PackedInt32Array).is_empty() else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return total


static func _thin_surface(source: ArrayMesh, s: int, min_size: float, out: ArrayMesh) -> void:
	var arrays: Array = source.surface_get_arrays(s)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var order: PackedInt32Array = PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		order = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	if order.is_empty():
		order.resize(verts.size())
		for i: int in range(order.size()):
			order[i] = i
	# Triangles that share a corner belong to the same piece.
	var parent: PackedInt32Array = PackedInt32Array()
	parent.resize(order.size() / 3)
	var owner_of: Dictionary = {} # rounded corner -> triangle
	for t: int in range(parent.size()):
		parent[t] = t
		for k: int in range(3):
			var at: Vector3i = Vector3i((verts[order[t * 3 + k]] * 1000.0).round())
			if owner_of.has(at):
				parent[_root(parent, t)] = _root(parent, int(owner_of[at]))
			else:
				owner_of[at] = t
	var bounds: Dictionary = {} # piece -> AABB
	for t: int in range(parent.size()):
		var piece: int = _root(parent, t)
		for k: int in range(3):
			var p: Vector3 = verts[order[t * 3 + k]]
			bounds[piece] = (bounds[piece] as AABB).expand(p) if bounds.has(piece) else AABB(p, Vector3.ZERO)
	var kept: PackedInt32Array = PackedInt32Array()
	for t: int in range(parent.size()):
		var size: Vector3 = (bounds[_root(parent, t)] as AABB).size
		var sides: Array[float] = [size.x, size.y, size.z]
		sides.sort()
		if sides[2] >= min_size and sides[1] >= min_size * 0.1:
			for k: int in range(3):
				kept.append(order[t * 3 + k])
	if kept.is_empty():
		return
	arrays[Mesh.ARRAY_INDEX] = kept
	out.add_surface_from_arrays(source.surface_get_primitive_type(s), arrays)


static func _root(parent: PackedInt32Array, t: int) -> int:
	while parent[t] != t:
		t = parent[t]
	return t
