class_name ShowcaseTrees
extends RefCounted
## Adds cut-out crowns to the existing tree batches in the review fixture.
## Original silhouettes remain available outside the block and in the far LOD.

const ROUND_LEAF: Array[bool] = [false, false, true, false, false, true]
const CARD_UVS: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
const FACES: Array[int] = [0, 1, 2, 0, 2, 3, 2, 1, 0, 3, 2, 0]


static func apply(nature: NatureView, leaves: Texture2DArray) -> void:
	for species: int in range(NatureView.SPECIES_COUNT):
		var layer: ChunkedMultiMesh = nature.get_node("TreesFull_%d" % species) as ChunkedMultiMesh
		layer.set_mesh(_mesh(layer.mesh, 112 if not NatureView.CONE_SPECIES.has(species) else 0, species, ROUND_LEAF[species]))
	var mid: ChunkedMultiMesh = nature.get_node("TreesMidCrown") as ChunkedMultiMesh
	mid.set_mesh(_mesh(mid.mesh, 36, 0, false))
	var cone: ChunkedMultiMesh = nature.get_node("TreesMidCone") as ChunkedMultiMesh
	cone.set_mesh(_mesh(cone.mesh, 0, 3, false))
	(mid.material as ShaderMaterial).set_shader_parameter("showcase_leaves", leaves)


static func _mesh(source: Mesh, cards: int, species: int, round_leaf: bool) -> ArrayMesh:
	var arrays: Array = source.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: int in range(vertices.size() if indices.is_empty() else indices.size()):
		var i: int = corner if indices.is_empty() else indices[corner]
		# Negative UVs label original solid geometry. Y labels a crown to
		# replace inside the fixture; bark always stays in the same batch.
		st.set_uv(Vector2(-1.0, 1.0 if cards > 0 and colors[i].a >= 0.25 else 0.0))
		st.set_color(colors[i])
		st.set_normal(normals[i])
		st.add_vertex(vertices[i])
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 721 + species
	var size: AABB = source.get_aabb()
	var crown: Vector3 = Vector3(size.size.x * 0.48, size.size.y * 0.30, size.size.z * 0.48)
	var center: Vector3 = size.get_center() + Vector3.UP * size.size.y * 0.15
	for i: int in range(cards >> 1):
		var direction: Vector3 = Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var pos: Vector3 = center + direction * crown * pow(rng.randf(), 0.3)
		var width: float = maxf(crown.x, crown.z) * rng.randf_range(0.34, 0.56)
		if cards < 60:
			width *= 1.4
		var angle: float = rng.randf() * TAU
		var shade: Color = TreeModels.SPECIES_COLOR[species].lightened(rng.randf_range(0.0, 0.19))
		var grid: Vector2 = Vector2(3, 2) if round_leaf else Vector2(2, 2)
		var cell: Vector2 = Vector2(rng.randi_range(0, int(grid.x) - 1), rng.randi_range(0, 1))
		for cross: int in range(2):
			var basis: Basis = Basis(Vector3.UP, angle + float(cross) * PI * 0.5) * Basis(Vector3.RIGHT, rng.randf_range(-0.75, 0.75))
			var corners: Array[Vector3] = [Vector3(-width, -width, 0), Vector3(width, -width, 0), Vector3(width, width, 0), Vector3(-width, width, 0)]
			for j: int in range(FACES.size()):
				var corner: int = FACES[j]
				var uv: Vector2 = (CARD_UVS[corner] * 0.98 + Vector2(0.01, 0.01) + cell) / grid
				st.set_uv(uv + Vector2(1.0 if round_leaf else 0.0, 2.0))
				st.set_color(shade)
				st.set_normal(basis.z * (-1.0 if j < 6 else 1.0))
				st.add_vertex(pos + basis * corners[corner])
	return st.commit()
