class_name WearView
extends Node3D
## Stand-in looks for road wear: a dark patch on a worn stretch, a red cone where there is an accident.

var _world: SimWorld
var _shown: int = 0
var _wait: float = 0.0


func setup(p_world: SimWorld) -> void:
	_world = p_world
	_shown = 0


func _process(delta: float) -> void:
	_wait -= delta
	if _world != null and _wait <= 0.0:
		_wait = 0.5
		refresh()


func refresh() -> void:
	var stamp: int = hash([_world.road_wear.worn.keys(), _world.road_wear.accidents.keys()])
	if stamp == _shown:
		return
	_shown = stamp
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var size: float = _world.terrain.tile_size
	for tile: Vector2i in _world.road_wear.worn:
		var patch := BoxMesh.new()
		patch.size = Vector3(size * 0.5, 0.1, size * 0.5)
		_add(patch, Color("4a3a2a"), tile, 0.3)
	for tile: Vector2i in _world.road_wear.accidents:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 1.6
		cone.height = 3.2
		_add(cone, Color("e0432f"), tile, 2.0)


func _add(mesh: PrimitiveMesh, color: Color, tile: Vector2i, lift: float) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.position = _world.terrain.tile_to_world(tile.x, tile.y) + Vector3(0.0, lift, 0.0)
	add_child(out)
