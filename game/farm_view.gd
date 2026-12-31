class_name FarmView
extends Node3D
## Renders living farm fields in grouped MultiMeshes (with simpler far-away LOD) and a
## slow-moving MultiMesh tractor during working months. Pause stops the tractor and
## game speed scales its movement. Does not alter farm building models.

const FIELD_RANGE_END: float = 900.0
const CROP_DETAIL_RANGE_END: float = 260.0
const TRACTOR_RANGE_END: float = 220.0
const TRACTOR_SPEED_MPS: float = 1.6

var sim_world: SimWorld
var animation_speed: float = 1.0

var field_base: ChunkedMultiMesh
var crop_rows: ChunkedMultiMesh
var tractor_mm: MultiMeshInstance3D

var _current_stage: int = -1
var _working_month: bool = false
var _farms: Array[Dictionary] = []
var _tractor_states: Array[Dictionary] = []
var _meshes_ready: bool = false
var _field_mesh: ArrayMesh
var _crop_mesh: ArrayMesh
var _tractor_mesh: ArrayMesh
var _owner_tractor: ArrayMesh
var _field_mat: StandardMaterial3D
var _tractor_mat: StandardMaterial3D


func setup(p_world: SimWorld) -> void:
	_disconnect_world()
	sim_world = p_world
	_ensure_nodes()
	if sim_world != null:
		sim_world.month_passed.connect(_on_month_passed)
		sim_world.building_added.connect(_on_farms_changed_id)
		sim_world.building_removed.connect(_on_farms_changed_id)
		sim_world.building_state_changed.connect(_on_farms_changed_id)
		sim_world.utilities_changed.connect(_on_farms_changed)
	rebuild()


func _disconnect_world() -> void:
	if sim_world == null:
		return
	if sim_world.month_passed.is_connected(_on_month_passed):
		sim_world.month_passed.disconnect(_on_month_passed)
	if sim_world.building_added.is_connected(_on_farms_changed_id):
		sim_world.building_added.disconnect(_on_farms_changed_id)
	if sim_world.building_removed.is_connected(_on_farms_changed_id):
		sim_world.building_removed.disconnect(_on_farms_changed_id)
	if sim_world.building_state_changed.is_connected(_on_farms_changed_id):
		sim_world.building_state_changed.disconnect(_on_farms_changed_id)
	if sim_world.utilities_changed.is_connected(_on_farms_changed):
		sim_world.utilities_changed.disconnect(_on_farms_changed)


func _on_month_passed(_month: int, _tick: int) -> void:
	rebuild()


func _on_farms_changed_id(_id: int) -> void:
	rebuild()


func _on_farms_changed() -> void:
	rebuild()


func _process(delta: float) -> void:
	advance(delta)


## Advances tractor movement according to animation_speed (0.0 when paused, 1x/2x/4x when running).
func advance(delta: float) -> void:
	if sim_world == null or tractor_mm == null:
		return
	var mm: MultiMesh = tractor_mm.multimesh
	if mm == null:
		return
	if not _working_month or _tractor_states.is_empty():
		mm.visible_instance_count = 0
		return
	var step: float = maxf(0.0, delta * animation_speed)
	mm.visible_instance_count = _tractor_states.size()
	for i: int in range(_tractor_states.size()):
		var st: Dictionary = _tractor_states[i]
		if step > 0.0:
			var span: float = maxf(2.0, float(st["span"]))
			var prog: float = float(st["progress"]) + (TRACTOR_SPEED_MPS * step) / span * float(st["dir"])
			var row_idx: int = int(st["row"])
			var row_count: int = maxi(1, int(st["rows"]))
			if prog >= 1.0:
				prog = 1.0
				st["dir"] = -1.0
				row_idx = (row_idx + 1) % row_count
				st["row"] = row_idx
			elif prog <= 0.0:
				prog = 0.0
				st["dir"] = 1.0
				row_idx = (row_idx + 1) % row_count
				st["row"] = row_idx
			st["progress"] = prog
		var xf: Transform3D = _tractor_transform(st)
		st["pos"] = xf.origin
		mm.set_instance_transform(i, xf)


func get_current_stage() -> int:
	return _current_stage


func get_tractor_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if not _working_month or _tractor_states.is_empty():
		return out
	for st: Dictionary in _tractor_states:
		out.append(st.get("pos", Vector3.ZERO) as Vector3)
	return out


func get_farms_count() -> int:
	return _farms.size()


func get_farm_crop(index: int) -> String:
	if index < 0 or index >= _farms.size():
		return CropSeasons.DEFAULT_CROP
	return str(_farms[index].get("crop", CropSeasons.DEFAULT_CROP))



func rebuild() -> void:
	if sim_world == null:
		set_process(false)
		return
	_ensure_nodes()
	_farms = LivingFarms.collect_farms(sim_world)
	_current_stage = LivingFarms.stage_for_world(sim_world)
	_working_month = LivingFarms.is_working_month(sim_world.month_count)

	var base_xforms: Array[Transform3D] = []
	var base_colors: PackedColorArray = PackedColorArray()
	var crop_xforms: Array[Transform3D] = []
	var crop_colors: PackedColorArray = PackedColorArray()
	var ts: float = sim_world.terrain.tile_size
	var cl: String = LivingFarms.climate_for_world(sim_world)
	var prev_by_id: Dictionary = {}
	for st: Dictionary in _tractor_states:
		prev_by_id[str(st["id"])] = st
	var next_tractors: Array[Dictionary] = []

	for f: Dictionary in _farms:
		var orig: Vector2i = f["origin"] as Vector2i
		var sz: Vector2i = f["size"] as Vector2i
		var fid: String = str(f["id"])
		var crop: String = str(f.get("crop", CropSeasons.DEFAULT_CROP))
		var crop_st: Dictionary = CropSeasons.get_state(crop, sim_world.month_count, cl)
		var farm_stage: int = LivingFarms.stage_for_crop(crop, sim_world.month_count, cl)
		var stage_base_col: Color = _base_color_for_stage(farm_stage)
		var stage_crop_col: Color = crop_st.get("color", _crop_color_for_stage(farm_stage)) as Color
		var crop_h: float = float(crop_st.get("height", _crop_height_for_stage(farm_stage)))
		var min_y: float = INF
		var max_y: float = -INF
		for dy: int in range(sz.y):
			for dx: int in range(sz.x):
				var tx: int = orig.x + dx
				var ty: int = orig.y + dy
				var h: float = sim_world.terrain.get_tile_height(tx, ty)
				min_y = minf(min_y, h)
				max_y = maxf(max_y, h)
				var pos: Vector3 = sim_world.terrain.tile_to_world(tx, ty)
				var shade: float = 0.94 + 0.12 * float((tx * 31 + ty * 17) & 7) / 7.0
				var bcol: Color = Color(
					clampf(stage_base_col.r * shade, 0.0, 1.0),
					clampf(stage_base_col.g * shade, 0.0, 1.0),
					clampf(stage_base_col.b * shade, 0.0, 1.0),
					1.0
				)
				var base_xf: Transform3D = Transform3D(
					Basis.from_scale(Vector3(ts * 0.94, 1.0, ts * 0.94)),
					Vector3(pos.x, h + 0.04, pos.z)
				)
				base_xforms.append(base_xf)
				base_colors.append(bcol)

				if crop_h > 0.01:
					var ccol: Color = Color(
						clampf(stage_crop_col.r * shade, 0.0, 1.0),
						clampf(stage_crop_col.g * shade, 0.0, 1.0),
						clampf(stage_crop_col.b * shade, 0.0, 1.0),
						1.0
					)
					var crop_xf: Transform3D = Transform3D(
						Basis.from_scale(Vector3(ts * 0.88, crop_h, ts * 0.88)),
						Vector3(pos.x, h + 0.06, pos.z)
					)
					crop_xforms.append(crop_xf)
					crop_colors.append(ccol)

		var p0: Vector3 = sim_world.terrain.tile_to_world(orig.x, orig.y)
		var p1: Vector3 = sim_world.terrain.tile_to_world(orig.x + sz.x - 1, orig.y + sz.y - 1)
		var center: Vector3 = (p0 + p1) * 0.5
		var span: float = maxf(ts * 0.65, float(sz.x) * ts - 2.4)
		var z_span: float = maxf(ts * 0.5, float(sz.y) * ts - 2.4)
		var rows: int = maxi(2, sz.y * 2)
		var y_avg: float = (min_y + max_y) * 0.5 if min_y < INF else 0.0
		var st: Dictionary
		if prev_by_id.has(fid):
			st = (prev_by_id[fid] as Dictionary).duplicate()
			st["center"] = center
			st["span"] = span
			st["z_span"] = z_span
			st["rows"] = rows
			st["y"] = y_avg
		else:
			st = {
				"id": fid,
				"center": center,
				"span": span,
				"z_span": z_span,
				"rows": rows,
				"row": 0,
				"progress": 0.15,
				"dir": 1.0,
				"y": y_avg,
			}
		next_tractors.append(st)

	field_base.set_instances(base_xforms, base_colors)
	crop_rows.set_instances(crop_xforms, crop_colors)
	_tractor_states = next_tractors
	# Only working tractors need per-frame processing. Empty maps and winter fields
	# otherwise submit the same visible_instance_count = 0 to RenderingServer each frame.
	set_process(_working_month and not _tractor_states.is_empty())

	var mm: MultiMesh = tractor_mm.multimesh
	mm.instance_count = _tractor_states.size()
	if _working_month and not _tractor_states.is_empty():
		mm.visible_instance_count = _tractor_states.size()
		for i: int in range(_tractor_states.size()):
			var xf: Transform3D = _tractor_transform(_tractor_states[i])
			_tractor_states[i]["pos"] = xf.origin
			mm.set_instance_transform(i, xf)
	else:
		mm.visible_instance_count = 0


func _tractor_transform(st: Dictionary) -> Transform3D:
	var center: Vector3 = st["center"] as Vector3
	var span: float = float(st["span"])
	var z_span: float = float(st["z_span"])
	var rows: int = maxi(1, int(st["rows"]))
	var row: int = clampi(int(st["row"]), 0, rows - 1)
	var prog: float = clampf(float(st["progress"]), 0.0, 1.0)
	var dir: float = float(st["dir"])
	var x: float = center.x + (prog - 0.5) * span
	var z_frac: float = 0.0 if rows <= 1 else (float(row) / float(rows - 1) - 0.5)
	var z: float = center.z + z_frac * z_span
	var y: float = float(st["y"])
	if sim_world != null:
		var t: Vector2i = sim_world.terrain.world_to_tile(Vector3(x, y, z))
		y = sim_world.terrain.get_tile_height(t.x, t.y)
	var yaw: float = 0.0 if dir >= 0.0 else PI
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y + 0.08, z))


static func _base_color_for_stage(stage: int) -> Color:
	match stage:
		LivingFarms.Stage.SOWN:
			return Color(0.36, 0.28, 0.19)
		LivingFarms.Stage.GREEN:
			return Color(0.30, 0.52, 0.22)
		LivingFarms.Stage.RIPE:
			return Color(0.76, 0.64, 0.26)
		LivingFarms.Stage.HARVESTED:
			return Color(0.60, 0.52, 0.34)
		_:
			return Color(0.38, 0.30, 0.23)


static func _crop_color_for_stage(stage: int) -> Color:
	match stage:
		LivingFarms.Stage.SOWN:
			return Color(0.32, 0.40, 0.21)
		LivingFarms.Stage.GREEN:
			return Color(0.24, 0.58, 0.20)
		LivingFarms.Stage.RIPE:
			return Color(0.86, 0.72, 0.24)
		LivingFarms.Stage.HARVESTED:
			return Color(0.66, 0.58, 0.36)
		_:
			return Color(0.33, 0.26, 0.19)


static func _crop_height_for_stage(stage: int) -> float:
	match stage:
		LivingFarms.Stage.SOWN:
			return 0.22
		LivingFarms.Stage.GREEN:
			return 0.65
		LivingFarms.Stage.RIPE:
			return 0.85
		LivingFarms.Stage.HARVESTED:
			return 0.20
		_:
			return 0.12


func _ensure_nodes() -> void:
	if not _meshes_ready:
		_field_mat = StandardMaterial3D.new()
		_field_mat.vertex_color_use_as_albedo = true
		_field_mat.roughness = 0.92
		_field_mat.metallic = 0.0

		_tractor_mat = StandardMaterial3D.new()
		_tractor_mat.vertex_color_use_as_albedo = true
		_tractor_mat.roughness = 0.55
		_tractor_mat.metallic = 0.15

		_field_mesh = _build_field_mesh()
		_crop_mesh = _build_crop_rows_mesh()
		_tractor_mesh = _build_tractor_mesh()
		# The approved tractor model replaces the box tractor when it is there. It faces +Z, the old one faced +X.
		_owner_tractor = OwnerModels.vehicle_mesh("vehicles/x7_farm_tractor_red_near.glb", 3.4, PI * 0.5)
		_meshes_ready = true

	if field_base == null:
		field_base = ChunkedMultiMesh.create(
			"FarmFields", _field_mesh, _field_mat, 0.0, FIELD_RANGE_END, false, true
		)
		add_child(field_base)
	if crop_rows == null:
		crop_rows = ChunkedMultiMesh.create(
			"FarmCropRows", _crop_mesh, _field_mat, 0.0, CROP_DETAIL_RANGE_END, false, true
		)
		add_child(crop_rows)
	if tractor_mm == null:
		tractor_mm = MultiMeshInstance3D.new()
		tractor_mm.name = "FarmTractors"
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _owner_tractor if _owner_tractor != null else _tractor_mesh
		tractor_mm.multimesh = mm
		tractor_mm.material_override = null if _owner_tractor != null else _tractor_mat
		tractor_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tractor_mm.visibility_range_end = TRACTOR_RANGE_END
		add_child(tractor_mm)


static func _build_field_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(0.0, 0.03, 0.0), Vector3(1.0, 0.06, 1.0), Color.WHITE)
	st.generate_normals()
	return st.commit()


static func _build_crop_rows_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(4):
		var z: float = -0.36 + float(i) * 0.24
		_add_box(st, Vector3(0.0, 0.25, z), Vector3(0.96, 0.5, 0.11), Color.WHITE)
	st.generate_normals()
	return st.commit()


static func _build_tractor_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body_col: Color = Color(0.76, 0.18, 0.14)
	var cab_col: Color = Color(0.24, 0.34, 0.42)
	var wheel_col: Color = Color(0.14, 0.14, 0.15)
	_add_box(st, Vector3(0.1, 0.72, 0.0), Vector3(1.7, 0.62, 0.92), body_col)
	_add_box(st, Vector3(-0.35, 1.32, 0.0), Vector3(0.85, 0.65, 0.86), cab_col)
	_add_box(st, Vector3(-0.45, 0.50, -0.58), Vector3(0.76, 0.76, 0.26), wheel_col)
	_add_box(st, Vector3(-0.45, 0.50, 0.58), Vector3(0.76, 0.76, 0.26), wheel_col)
	_add_box(st, Vector3(0.68, 0.36, -0.52), Vector3(0.50, 0.50, 0.20), wheel_col)
	_add_box(st, Vector3(0.68, 0.36, 0.52), Vector3(0.50, 0.50, 0.20), wheel_col)
	st.generate_normals()
	return st.commit()


static func _add_box(st: SurfaceTool, center: Vector3, size: Vector3, col: Color) -> void:
	var h: Vector3 = size * 0.5
	var p: Array[Vector3] = [
		center + Vector3(-h.x, -h.y, -h.z),
		center + Vector3(h.x, -h.y, -h.z),
		center + Vector3(h.x, -h.y, h.z),
		center + Vector3(-h.x, -h.y, h.z),
		center + Vector3(-h.x, h.y, -h.z),
		center + Vector3(h.x, h.y, -h.z),
		center + Vector3(h.x, h.y, h.z),
		center + Vector3(-h.x, h.y, h.z),
	]
	var quads: Array = [
		[4, 5, 6, 7],
		[0, 3, 2, 1],
		[0, 1, 5, 4],
		[2, 3, 7, 6],
		[1, 2, 6, 5],
		[3, 0, 4, 7],
	]
	st.set_color(col)
	for q_v: Variant in quads:
		var q: Array = q_v as Array
		st.add_vertex(p[int(q[0])])
		st.add_vertex(p[int(q[1])])
		st.add_vertex(p[int(q[2])])
		st.add_vertex(p[int(q[0])])
		st.add_vertex(p[int(q[2])])
		st.add_vertex(p[int(q[3])])
