class_name ResourceView
extends Node3D
## Colours actual deposits while an extractor, Resources tab or cheat brush
## is active. A brush shows its chosen deposit, not unrelated resources.

const COLOURS: Dictionary = {
	"coal": Color(0.05, 0.05, 0.07),
	"oil": Color(0.55, 0.20, 0.70),
	"ore": Color(0.95, 0.50, 0.18),
	"farmland": Color(0.95, 0.85, 0.25),
}
const LIFT: float = 0.18
const CHUNK_SIZE: int = 32
const CHUNKS_PER_FRAME: int = 4

var world: SimWorld
var forced_on: bool = false
## Returns the id of the building the player is about to place ("" for none).
var tool_service: Callable = Callable()
## Returns the deposit brush's kind ("" for none).
var deposit_brush: Callable = Callable()
var _chunks: Dictionary = {}
var _pending: Dictionary = {}
var _urgent: Dictionary = {}
var _quad: PlaneMesh
var _material: StandardMaterial3D
var _shown: bool = false
var _kind: String = ""
var _connected: ResourceSystem


func setup(p_world: SimWorld) -> void:
	if _connected != null and _connected.changed.is_connected(_on_changed):
		_connected.changed.disconnect(_on_changed)
	for chunk: MultiMeshInstance3D in _chunks.values():
		chunk.hide()
		chunk.queue_free()
	_chunks.clear()
	_pending.clear()
	_urgent.clear()
	_shown = false
	_kind = ""
	world = p_world
	_quad = PlaneMesh.new()
	_quad.size = Vector2(world.terrain.tile_size, world.terrain.tile_size)
	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.vertex_color_use_as_albedo = true
	_material.no_depth_test = false
	_connected = world.deposits
	_connected.changed.connect(_on_changed)


func _brush_kind() -> String:
	var kind: String = str(deposit_brush.call()) if deposit_brush.is_valid() else ""
	return kind if ResourceSystem.KINDS.has(kind) else ""


func _wanted() -> bool:
	if forced_on or not _brush_kind().is_empty():
		return true
	if tool_service.is_valid():
		var id: String = str(tool_service.call())
		if not id.is_empty() and world.utilities.has_def(id) and str(world.utilities.get_def(id).get("kind", "")) == "extractor":
			return true
	return false


## Invalidation is local to the changed tiles. Newly painted tiles go ahead
## of the remaining initial map scan, even on a large map.
func _on_changed(rect: Rect2i) -> void:
	if not _shown or world == null:
		return
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, world.width, world.height))
	if not clipped.has_area():
		return
	var first: Vector2i = clipped.position / CHUNK_SIZE
	var last: Vector2i = (clipped.end - Vector2i.ONE) / CHUNK_SIZE
	for y: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var key: Vector2i = Vector2i(x, y)
			_pending.erase(key)
			_urgent[key] = true


func _process(_delta: float) -> void:
	if world == null:
		return
	var want: bool = _wanted()
	var kind: String = _brush_kind()
	if want != _shown or kind != _kind:
		_shown = want
		_kind = kind
		_pending.clear()
		_urgent.clear()
		for chunk: MultiMeshInstance3D in _chunks.values():
			chunk.hide()
		if _shown:
			# The simulation generates deposits on first use only. Keep that
			# authoritative data, and spread the overlay construction over frames.
			world.deposits.ensure()
			for y: int in range(ceili(float(world.height) / CHUNK_SIZE)):
				for x: int in range(ceili(float(world.width) / CHUNK_SIZE)):
					_pending[Vector2i(x, y)] = true
	if not _shown:
		return
	for _i: int in range(CHUNKS_PER_FRAME):
		if _urgent.is_empty() and _pending.is_empty():
			break
		var queue: Dictionary = _urgent if not _urgent.is_empty() else _pending
		var key: Vector2i = queue.keys()[0]
		queue.erase(key)
		_rebuild_chunk(key)


func _rebuild_chunk(key: Vector2i) -> void:
	var rect: Rect2i = Rect2i(key * CHUNK_SIZE, Vector2i(CHUNK_SIZE, CHUNK_SIZE)).intersection(Rect2i(0, 0, world.width, world.height))
	var tiles: PackedVector3Array = PackedVector3Array()
	for ki: int in range(ResourceSystem.KINDS.size()):
		var kind: String = ResourceSystem.KINDS[ki]
		if not _kind.is_empty() and kind != _kind:
			continue
		var arr: PackedByteArray = world.deposits.layers.get(kind, PackedByteArray())
		if arr.is_empty():
			continue
		for y: int in range(rect.position.y, rect.end.y):
			for x: int in range(rect.position.x, rect.end.x):
				var amount: int = arr[y * world.width + x]
				if amount > 0:
					tiles.append(Vector3(x, y, ki * 1000 + amount))
	var chunk: MultiMeshInstance3D = _chunks.get(key)
	if tiles.is_empty():
		if chunk != null:
			chunk.hide()
			chunk.multimesh.instance_count = 0
		return
	if chunk == null:
		chunk = MultiMeshInstance3D.new()
		var mesh: MultiMesh = MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		mesh.mesh = _quad
		chunk.multimesh = mesh
		chunk.material_override = _material
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(chunk)
		_chunks[key] = chunk
	var mm: MultiMesh = chunk.multimesh
	mm.instance_count = tiles.size()
	for n: int in range(tiles.size()):
		var t: Vector3 = tiles[n]
		var ki: int = int(t.z) / 1000
		var amt: int = int(t.z) % 1000
		# tile_to_world already returns the tile centre.
		var pos: Vector3 = world.terrain.tile_to_world(int(t.x), int(t.y))
		pos.y += LIFT + float(ki) * 0.01
		mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, pos))
		var c: Color = COLOURS[ResourceSystem.KINDS[ki]]
		c.a = 0.38 + 0.42 * float(amt) / 255.0
		mm.set_instance_color(n, c)
	chunk.show()
