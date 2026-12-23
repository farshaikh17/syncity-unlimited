class_name SlumView
extends Node3D
## Slum huts (V3-212) and the homes that replace them, in the city's look. One MultiMesh for each model in use.

var _world: SimWorld
var _material: Material
var _layers: Dictionary = {} # model key -> MultiMeshInstance3D
var _look: String = ""
var _dirty: bool = false


func setup(p_world: SimWorld, p_material: Material = null) -> void:
	_world = p_world
	_material = p_material
	_world.month_passed.connect(func(_m: int, _t: int) -> void: _dirty = true)
	_world.road_tiles_changed.connect(func(_tiles: Array[Vector2i]) -> void: _dirty = true)
	_world.zones_changed.connect(func(_rect: Rect2i) -> void: _dirty = true)
	_world.services_changed.connect(func() -> void: _dirty = true)
	_world.utilities_changed.connect(func() -> void: _dirty = true)
	_world.rules_changed.connect(func() -> void: _dirty = true)
	_dirty = true


func _process(_delta: float) -> void:
	if _world != null and (_dirty or (not _layers.is_empty() and SlumModels.style(_world.wide.city_theme) != _look)):
		_dirty = false
		rebuild()


## Three huts to a home's tile, or two proper homes once it has been improved.
func rebuild() -> void:
	_look = SlumModels.style(_world.wide.city_theme)
	var spots: Dictionary = {} # [improved, variant] -> Array[Transform3D]
	var size: float = _world.terrain.tile_size
	for tile: Vector2i in _world.slums.homes.keys() + _world.slums.improved.keys():
		if not SlumSystem.is_open(_world, tile):
			continue
		var centre: Vector3 = _world.terrain.tile_to_world(tile.x, tile.y)
		var done: bool = _world.slums.improved.has(tile)
		for n: int in range(2 if done else 3):
			var h: int = absi((tile.x * 73856093) ^ (tile.y * 19349663) ^ (n * 83492791))
			var at: Vector3 = centre + Vector3(float(n - 1) * size * 0.29 + float(h % 7 - 3) * 0.08, 0.0, float(h / 7 % 9 - 4) * size * 0.05)
			# Huts stand every which way; improved homes are square to the street.
			var turn: Basis = Basis(Vector3.UP, float(h % 11 - 5) * 0.12 + (PI if h % 3 == 0 else 0.0))
			if done:
				at = centre + Vector3((float(n) - 0.5) * size * 0.48, 0.0, 0.0)
				turn = Basis.IDENTITY
			var key: Array = [done, (h / 13) % (SlumModels.HOMES if done else SlumModels.HUTS)]
			if not spots.has(key):
				spots[key] = [] as Array[Transform3D]
			(spots[key] as Array[Transform3D]).append(Transform3D(turn, at))
	for node_v: Variant in _layers.values():
		(node_v as MultiMeshInstance3D).multimesh.instance_count = 0
	for key_v: Variant in spots.keys():
		var key: Array = key_v as Array
		var list: Array[Transform3D] = spots[key_v] as Array[Transform3D]
		var multi: MultiMesh = _layer("%s|%s|%d" % [_look, key[0], key[1]], SlumModels.mesh(_look, bool(key[0]), int(key[1]))).multimesh
		multi.instance_count = list.size()
		for i: int in range(list.size()):
			multi.set_instance_transform(i, list[i])


## How many huts and homes are standing.
func drawn() -> int:
	var total: int = 0
	for node_v: Variant in _layers.values():
		total += (node_v as MultiMeshInstance3D).multimesh.instance_count
	return total


func _layer(key: String, mesh: ArrayMesh) -> MultiMeshInstance3D:
	if not _layers.has(key):
		var multi: MultiMesh = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
		node.multimesh = multi
		node.material_override = _material
		add_child(node)
		_layers[key] = node
	return _layers[key] as MultiMeshInstance3D
