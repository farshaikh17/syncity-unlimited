class_name ResourceView
extends Node3D
## Colours the ground where coal, oil, ore and fertile land lie, so the player can see where to put a mine or a farm. It shows
## while the World panel's Resources tab is open and while an extractor is the tool in hand.

const COLOURS: Dictionary = {
	"coal": Color(0.05, 0.05, 0.07),
	"oil": Color(0.55, 0.20, 0.70),
	"ore": Color(0.95, 0.50, 0.18),
	"farmland": Color(0.95, 0.85, 0.25),
}
const LIFT: float = 0.18

var world: SimWorld
var forced_on: bool = false
## Returns the id of the building the player is about to place ("" for none).
var tool_service: Callable = Callable()
## Returns the cheat deposit brush kind currently held ("" for none).
var brush_kind: Callable = Callable()
var _mmi: MultiMeshInstance3D
var _dirty: bool = true
var _cooldown: float = 0.0
var _shown: bool = false
var _shown_brush: String = ""
var _connected: ResourceSystem


func setup(p_world: SimWorld) -> void:
	world = p_world
	if _mmi == null:
		_mmi = MultiMeshInstance3D.new()
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var quad: PlaneMesh = PlaneMesh.new()
		quad.size = Vector2(world.terrain.tile_size, world.terrain.tile_size)
		mm.mesh = quad
		_mmi.multimesh = mm
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.no_depth_test = false
		_mmi.material_override = mat
		_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mmi)
	if _connected != null and _connected.changed.is_connected(_on_changed):
		_connected.changed.disconnect(_on_changed)
	_connected = world.deposits
	_connected.changed.connect(_on_changed)
	_dirty = true


func _on_changed(_rect: Rect2i) -> void:
	if _shown:
		_dirty = true


func _wanted() -> bool:
	if forced_on:
		return true
	if brush_kind.is_valid() and not str(brush_kind.call()).is_empty():
		return true
	if tool_service.is_valid():
		var id: String = str(tool_service.call())
		if not id.is_empty() and world.utilities.has_def(id) and str(world.utilities.get_def(id).get("kind", "")) == "extractor":
			return true
	return false


func _process(delta: float) -> void:
	if world == null:
		return
	var active_brush: String = str(brush_kind.call()) if brush_kind.is_valid() else ""
	var want: bool = _wanted()
	if want != _shown or active_brush != _shown_brush:
		_shown = want
		_shown_brush = active_brush
		_dirty = true
	_cooldown -= delta
	if _dirty and _cooldown <= 0.0:
		_cooldown = 0.3
		_dirty = false
		_rebuild()


func _rebuild() -> void:
	var mm: MultiMesh = _mmi.multimesh
	if not _shown:
		mm.instance_count = 0
		return
	var dep: ResourceSystem = world.deposits
	dep.ensure()
	var w: int = world.width
	var ts: float = world.terrain.tile_size
	var half_ts: float = ts * 0.5
	var active_brush: String = str(brush_kind.call()) if brush_kind.is_valid() else ""
	var total: int = 0
	for ki: int in range(ResourceSystem.KINDS.size()):
		var kind_name: String = ResourceSystem.KINDS[ki]
		if not active_brush.is_empty() and kind_name != active_brush:
			continue
		var arr: PackedByteArray = dep.layers.get(kind_name, PackedByteArray()) as PackedByteArray
		for i: int in range(arr.size()):
			if arr[i] > 0:
				total += 1
	mm.instance_count = total
	var n: int = 0
	for ki: int in range(ResourceSystem.KINDS.size()):
		var kind_name: String = ResourceSystem.KINDS[ki]
		if not active_brush.is_empty() and kind_name != active_brush:
			continue
		var arr: PackedByteArray = dep.layers.get(kind_name, PackedByteArray()) as PackedByteArray
		var base_c: Color = COLOURS[kind_name] as Color
		var y_lift: float = LIFT + float(ki) * 0.01
		for i: int in range(arr.size()):
			var amt: int = arr[i]
			if amt == 0:
				continue
			var pos: Vector3 = world.terrain.tile_to_world(i % w, i / w)
			mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, Vector3(pos.x + half_ts, pos.y + y_lift, pos.z + half_ts)))
			base_c.a = 0.38 + 0.42 * float(amt) / 255.0
			mm.set_instance_color(n, base_c)
			n += 1
