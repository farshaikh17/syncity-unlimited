class_name RouteOverlay
extends Node3D
## Draws a glowing ribbon along a list of road tiles, for example the way a home's people drive to work.

const LIFT: float = 0.9
const HALF_WIDTH: float = 1.1

var terrain: TerrainMap
var _mesh_instance: MeshInstance3D
var _material: StandardMaterial3D
var tile_count: int = 0


func setup(p_terrain: TerrainMap) -> void:
	terrain = p_terrain
	if _mesh_instance == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.albedo_color = Color(1.0, 0.82, 0.25, 0.9)
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material.no_depth_test = true
		_material.render_priority = 5
		_mesh_instance = MeshInstance3D.new()
		_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mesh_instance)
	show_route([])


func show_route(tiles: Array) -> void:
	tile_count = tiles.size()
	if _mesh_instance == null:
		return
	if tiles.size() < 2 or terrain == null:
		_mesh_instance.mesh = null
		return
	var points: PackedVector3Array = PackedVector3Array()
	for t_v: Variant in tiles:
		var t: Vector2i = t_v as Vector2i
		var p: Vector3 = terrain.tile_to_world(t.x, t.y)
		points.append(Vector3(p.x, p.y + LIFT, p.z))
	var verts: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for i: int in range(points.size()):
		var a: Vector3 = points[maxi(i - 1, 0)]
		var b: Vector3 = points[mini(i + 1, points.size() - 1)]
		var dir: Vector3 = (b - a)
		dir.y = 0.0
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x).normalized() * HALF_WIDTH if dir.length() > 0.001 else Vector3(HALF_WIDTH, 0.0, 0.0)
		verts.append(points[i] + side)
		verts.append(points[i] - side)
		if i > 0:
			var k: int = i * 2
			indices.append_array(PackedInt32Array([k - 2, k - 1, k, k - 1, k + 1, k]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _material)
	_mesh_instance.mesh = mesh
