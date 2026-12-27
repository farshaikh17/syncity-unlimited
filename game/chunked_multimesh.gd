class_name ChunkedMultiMesh
extends Node3D
## Splits one kind of prop into square cells, each its own MultiMesh.
## One map-wide MultiMesh is always drawn in full and measures its LOD distance from the middle of the map.
## Cells can be skipped when off screen, and switch detail level by their own distance from the camera.

const CELL_M: float = 128.0

var mesh: Mesh
var material: Material
var use_colors: bool = false
var cast_shadows: bool = false
## Never seen itself: a simple stand-in that only throws the shadow of a detailed prop.
var shadow_only: bool = false
## Side of one square. Things drawn from far away use bigger squares, because each square is one draw call.
var cell_m: float = CELL_M
var range_begin: float = 0.0
var range_end: float = 0.0

var _cells: Dictionary = {} # Vector2i -> MultiMeshInstance3D
var _instance_total: int = 0


static func create(p_name: String, p_mesh: Mesh, p_mat: Material, p_begin: float, p_end: float, p_shadows: bool, p_colors: bool = false) -> ChunkedMultiMesh:
	var c: ChunkedMultiMesh = ChunkedMultiMesh.new()
	c.name = p_name
	c.mesh = p_mesh
	c.material = p_mat
	c.range_begin = p_begin
	c.range_end = p_end
	c.cast_shadows = p_shadows
	c.use_colors = p_colors
	return c


static func cell_of(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / CELL_M), floori(pos.z / CELL_M))


func get_instance_total() -> int:
	return _instance_total


func get_cell_count() -> int:
	return _cells.size()


## Replaces everything. Cells whose content is gone are freed.
func set_instances(xforms: Array[Transform3D], colors: PackedColorArray = PackedColorArray()) -> void:
	var by_cell: Dictionary = {}
	for i: int in range(xforms.size()):
		var cell: Vector2i = cell_of(xforms[i].origin)
		if not by_cell.has(cell):
			by_cell[cell] = PackedInt32Array()
		var ids: PackedInt32Array = by_cell[cell]
		ids.append(i)
		by_cell[cell] = ids
	for cell_v: Variant in _cells.keys():
		if not by_cell.has(cell_v):
			set_cell(cell_v as Vector2i, [])
	for cell_v: Variant in by_cell.keys():
		var cell_x: Array[Transform3D] = []
		var cell_c: PackedColorArray = PackedColorArray()
		for i: int in (by_cell[cell_v] as PackedInt32Array):
			cell_x.append(xforms[i])
			if use_colors:
				cell_c.append(colors[i])
		set_cell(cell_v as Vector2i, cell_x, cell_c)


func set_cell(cell: Vector2i, xforms: Array[Transform3D], colors: PackedColorArray = PackedColorArray()) -> void:
	var mmi: MultiMeshInstance3D = _cells.get(cell) as MultiMeshInstance3D
	if mmi != null:
		_instance_total -= mmi.multimesh.instance_count
	if xforms.is_empty():
		if mmi != null:
			_cells.erase(cell)
			mmi.queue_free()
		return
	if mmi == null:
		mmi = _make_cell()
		_cells[cell] = mmi
	var y_min: float = INF
	var y_max: float = -INF
	var mm: MultiMesh = mmi.multimesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		if use_colors:
			mm.set_instance_color(i, colors[i])
		y_min = minf(y_min, xforms[i].origin.y)
		y_max = maxf(y_max, xforms[i].origin.y)
	# Every detail level of a cell shares these bounds, so they all switch at exactly the same distance.
	mmi.custom_aabb = AABB(
		Vector3(float(cell.x) * cell_m - 6.0, y_min - 2.0, float(cell.y) * cell_m - 6.0),
		Vector3(cell_m + 12.0, y_max - y_min + 16.0, cell_m + 12.0)
	)
	_instance_total += xforms.size()


## One cell draws another shape and material than the rest (a crowded cell keeps the cheap shape).
func set_cell_look(cell: Vector2i, p_mesh: Mesh, p_mat: Material) -> void:
	var mmi: MultiMeshInstance3D = _cells.get(cell) as MultiMeshInstance3D
	if mmi != null:
		mmi.multimesh.mesh = p_mesh
		mmi.material_override = p_mat


## Gives every prop of this kind another shape, where it stands.
func set_mesh(p_mesh: Mesh) -> void:
	mesh = p_mesh
	for mmi_v: Variant in _cells.values():
		(mmi_v as MultiMeshInstance3D).multimesh.mesh = p_mesh


func set_range(p_begin: float, p_end: float) -> void:
	range_begin = p_begin
	range_end = p_end
	for mmi_v: Variant in _cells.values():
		var mmi: MultiMeshInstance3D = mmi_v as MultiMeshInstance3D
		ViewScale.set_range(mmi, p_begin, p_end)


func set_shadows(on: bool) -> void:
	cast_shadows = on
	for mmi_v: Variant in _cells.values():
		(mmi_v as MultiMeshInstance3D).cast_shadow = _shadow_setting()


func _shadow_setting() -> GeometryInstance3D.ShadowCastingSetting:
	if shadow_only and cast_shadows:
		return GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _make_cell() -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_colors
	mm.mesh = mesh
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	ViewScale.set_range(mmi, range_begin, range_end)
	mmi.cast_shadow = _shadow_setting()
	add_child(mmi)
	return mmi
