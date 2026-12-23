class_name SlumView
extends Node3D
## Stand-in models for slum homes (V3-212) until Graphics makes real ones (V3-124): small houses of patched walls under tin
## roofs, turned every which way.

const WALLS: Array[Color] = [Color("a8744f"), Color("8d8a7e"), Color("b9a27c"), Color("6f8a92"), Color("a35d4a")]
const ROOFS: Array[Color] = [Color("7d8488"), Color("8a6a55"), Color("5f7d8c")]

var _world: SimWorld
var _walls: MultiMeshInstance3D
var _roofs: MultiMeshInstance3D
var _dirty: bool = false


func setup(p_world: SimWorld) -> void:
	_world = p_world
	if _walls == null:
		_walls = _layer(Vector3(1.0, 1.0, 1.0))
		_roofs = _layer(Vector3(1.15, 0.18, 1.15))
	_world.month_passed.connect(func(_m: int, _t: int) -> void: _dirty = true)
	_world.road_tiles_changed.connect(func(_tiles: Array[Vector2i]) -> void: _dirty = true)
	_world.zones_changed.connect(func(_rect: Rect2i) -> void: _dirty = true)
	_world.services_changed.connect(func() -> void: _dirty = true)
	_world.utilities_changed.connect(func() -> void: _dirty = true)
	_dirty = true


func _process(_delta: float) -> void:
	if _dirty and _world != null:
		_dirty = false
		rebuild()


## Three huts to a home's tile.
func rebuild() -> void:
	var spots: Array[Transform3D] = []
	var picks: PackedInt32Array = PackedInt32Array()
	var size: float = _world.terrain.tile_size
	for tile: Vector2i in _world.slums.homes.keys():
		if not SlumSystem.is_open(_world, tile):
			continue
		var centre: Vector3 = _world.terrain.tile_to_world(tile.x, tile.y)
		for n: int in range(3):
			var h: int = absi((tile.x * 73856093) ^ (tile.y * 19349663) ^ (n * 83492791))
			var at: Vector3 = centre + Vector3(float(n - 1) * size * 0.28 + float(h % 7 - 3) * 0.12, 0.0, float(h / 7 % 9 - 4) * size * 0.06)
			var turn: Basis = Basis(Vector3.UP, float(h % 31) * 0.21)
			var box: Vector3 = Vector3(size * 0.24, 2.0 + float(h % 5) * 0.25, size * 0.3)
			spots.append(Transform3D(turn.scaled_local(box), at))
			picks.append(h)
	_walls.multimesh.instance_count = spots.size()
	_roofs.multimesh.instance_count = spots.size()
	for i: int in range(spots.size()):
		var t: Transform3D = spots[i]
		var tall: float = t.basis.y.length()
		_walls.multimesh.set_instance_transform(i, Transform3D(t.basis, t.origin + Vector3.UP * tall * 0.5))
		_walls.multimesh.set_instance_color(i, WALLS[picks[i] % WALLS.size()])
		_roofs.multimesh.set_instance_transform(i, Transform3D(t.basis, t.origin + Vector3.UP * (tall + tall * 0.09)))
		_roofs.multimesh.set_instance_color(i, ROOFS[picks[i] / 5 % ROOFS.size()])


func _layer(scale_by: Vector3) -> MultiMeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = scale_by
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	mesh.material = material
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = multi
	add_child(node)
	return node
