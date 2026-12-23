class_name TollView
extends Node3D
## Stand-in looks for highway tolls: a bar over the road on two posts, yellow for a booth and green for an automatic toll.

var _world: SimWorld
var _shown: int = 0
var _wait: float = 0.0


func setup(p_world: SimWorld) -> void:
	_world = p_world
	_shown = 0
	refresh()


func _process(delta: float) -> void:
	_wait -= delta
	if _world != null and _wait <= 0.0:
		_wait = 0.3
		refresh()


func refresh() -> void:
	var rg: RoadGraph = _world.road_graph
	var stamp: int = rg.extras.toll.hash()
	if stamp == _shown:
		return
	_shown = stamp
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var size: float = _world.terrain.tile_size
	for tile_v: Variant in rg.extras.toll:
		var tile: Vector2i = tile_v as Vector2i
		var gate := Node3D.new()
		gate.position = _world.terrain.tile_to_world(tile.x, tile.y)
		if rg.has_road(tile + Vector2i(0, 1)) and not rg.has_road(tile + Vector2i(1, 0)):
			gate.rotation.y = PI / 2.0 # the road runs north to south, so the bar lies east to west
		var color := Color("e8b83a") if str(rg.extras.toll[tile]) == Tolls.BOOTH else Color("4cbf73")
		for side: float in [-0.5, 0.5]:
			gate.add_child(_box(Vector3(0.6, 5.0, 0.6), Vector3(0.0, 2.5, side * size), Color("8a9096")))
		gate.add_child(_box(Vector3(1.4, 1.4, size + 0.6), Vector3(0.0, 5.4, 0.0), color))
		add_child(gate)


static func _box(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.position = at
	return out
