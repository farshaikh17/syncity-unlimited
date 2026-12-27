extends Node3D

## Daylight showcase scene for all approved owner 3D models in assets/models/owner/.
## Press 1-6 to jump between overview and individual category rows.

@onready var camera: Camera3D = $Camera3D

var _row_bounds: Dictionary = {}
var _total_bounds: AABB = AABB()
var _has_total_bounds: bool = false
var _camera_shots: Array[Dictionary] = []

const ROW_SPECS := [
	{
		"id": "street_items",
		"title": "Street Items (11)",
		"dir": "res://assets/models/owner/street_items",
		"prefix": "",
		"z": 0.0,
		"gap": 1.6,
		"min_slot": 1.6,
		"label_scale": 0.75,
	},
	{
		"id": "vehicles",
		"title": "Vehicles & Traffic (12)",
		"dir": "res://assets/models/owner/vehicles",
		"prefix": "",
		"z": -10.5,
		"gap": 2.2,
		"min_slot": 2.0,
		"label_scale": 0.9,
	},
	{
		"id": "trees",
		"title": "Trees & Bushes (12)",
		"dir": "res://assets/models/owner/trees",
		"prefix": "",
		"z": -26.0,
		"gap": 3.0,
		"min_slot": 3.5,
		"label_scale": 1.15,
	},
	{
		"id": "street_buildings_corners",
		"title": "Street Buildings - Corners (9 LODs)",
		"dir": "res://assets/models/owner/street_buildings",
		"prefix": "Street_Corner_",
		"z": -50.0,
		"gap": 4.0,
		"min_slot": 8.0,
		"label_scale": 1.5,
	},
	{
		"id": "street_buildings_rows",
		"title": "Street Buildings - Rowhouses (15 LODs)",
		"dir": "res://assets/models/owner/street_buildings",
		"prefix": "Street_Row_",
		"z": -80.0,
		"gap": 3.5,
		"min_slot": 7.5,
		"label_scale": 1.5,
	},
]


func _ready() -> void:
	_build_rows()
	_prepare_camera_shots()
	if _camera_shots.size() > 0:
		_apply_shot(_camera_shots[0])

	var screenshot_dir := _get_screenshot_dir_arg()
	if screenshot_dir != "":
		call_deferred("_capture_all_screenshots", screenshot_dir)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var idx := -1
		match event.keycode:
			KEY_1: idx = 0
			KEY_2: idx = 1
			KEY_3: idx = 2
			KEY_4: idx = 3
			KEY_5: idx = 4
			KEY_6: idx = 5
		if idx >= 0 and idx < _camera_shots.size():
			_apply_shot(_camera_shots[idx])


func _build_rows() -> void:
	var rows_root := Node3D.new()
	rows_root.name = "ModelRows"
	add_child(rows_root)

	for spec in ROW_SPECS:
		var files := _list_glbs(spec["dir"], spec["prefix"])
		var row_node := Node3D.new()
		row_node.name = "Row_" + String(spec["id"])
		rows_root.add_child(row_node)

		var entries: Array[Dictionary] = []
		var total_width := 0.0
		var gap: float = float(spec["gap"])
		var min_slot: float = float(spec["min_slot"])

		for file_path in files:
			var packed := ResourceLoader.load(file_path)
			if packed == null or not (packed is PackedScene):
				push_warning("Failed to load model: " + file_path)
				continue
			var inst: Node3D = packed.instantiate()
			var holder := Node3D.new()
			holder.name = file_path.get_file().get_basename()
			holder.add_child(inst)
			row_node.add_child(holder)

			var aabb := _compute_hierarchy_aabb(inst, Transform3D.IDENTITY)
			if aabb.size.length() < 0.001:
				aabb = AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 1.0, 1.0))

			# Ground-align and center horizontally inside holder
			var center_x := aabb.position.x + aabb.size.x * 0.5
			var center_z := aabb.position.z + aabb.size.z * 0.5
			inst.position = Vector3(-center_x, -aabb.position.y, -center_z)

			var slot_w: float = max(aabb.size.x, min_slot)
			entries.append({
				"holder": holder,
				"name": holder.name,
				"slot_w": slot_w,
				"size": aabb.size,
			})
			total_width += slot_w

		if entries.size() > 1:
			total_width += gap * float(entries.size() - 1)

		var cursor_x := -total_width * 0.5
		var row_z: float = float(spec["z"])
		var row_aabb := AABB()
		var has_row_aabb := false

		for entry in entries:
			var slot_w: float = entry["slot_w"]
			var sz: Vector3 = entry["size"]
			var holder: Node3D = entry["holder"]
			var cx := cursor_x + slot_w * 0.5
			holder.position = Vector3(cx, 0.0, row_z)

			var item_aabb := AABB(
				Vector3(cx - sz.x * 0.5, 0.0, row_z - sz.z * 0.5),
				sz
			)
			if not has_row_aabb:
				row_aabb = item_aabb
				has_row_aabb = true
			else:
				row_aabb = row_aabb.merge(item_aabb)

			# Small ground label in front of each model
			var lbl := Label3D.new()
			lbl.text = String(entry["name"])
			lbl.pixel_size = 0.006 * float(spec["label_scale"])
			lbl.font_size = 36
			lbl.modulate = Color(0.12, 0.14, 0.18, 1.0)
			lbl.outline_modulate = Color(1.0, 1.0, 1.0, 0.92)
			lbl.outline_size = 8
			lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			lbl.rotation_degrees = Vector3(-78.0, 0.0, 0.0)
			lbl.position = Vector3(cx, 0.06, row_z + sz.z * 0.5 + 0.55 * float(spec["label_scale"]))
			row_node.add_child(lbl)

			cursor_x += slot_w + gap

		if has_row_aabb:
			_row_bounds[String(spec["id"])] = row_aabb
			if not _has_total_bounds:
				_total_bounds = row_aabb
				_has_total_bounds = true
			else:
				_total_bounds = _total_bounds.merge(row_aabb)

			# Row title banner on the left
			var banner := Label3D.new()
			banner.text = String(spec["title"])
			banner.pixel_size = 0.012 * float(spec["label_scale"])
			banner.font_size = 48
			banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			banner.modulate = Color(0.08, 0.16, 0.28, 1.0)
			banner.outline_modulate = Color(1.0, 1.0, 1.0, 0.95)
			banner.outline_size = 10
			banner.rotation_degrees = Vector3(-68.0, 0.0, 0.0)
			banner.position = Vector3(row_aabb.position.x - 2.2 * float(spec["label_scale"]), 0.1, row_z)
			row_node.add_child(banner)


func _prepare_camera_shots() -> void:
	_camera_shots.clear()
	if _has_total_bounds:
		var c: Vector3 = _total_bounds.get_center()
		var span_x: float = _total_bounds.size.x
		var span_z: float = _total_bounds.size.z
		var dist: float = maxf(span_x * 0.62, span_z * 0.95)
		_camera_shots.append({
			"file": "01_overview.png",
			"pos": Vector3(c.x, dist * 0.62, _total_bounds.end.z + dist * 0.52),
			"target": Vector3(c.x, 2.5, c.z - 2.0),
		})

	var idx: int = 2
	for spec in ROW_SPECS:
		var id: String = String(spec["id"])
		if not _row_bounds.has(id):
			continue
		var b: AABB = _row_bounds[id]
		var c: Vector3 = b.get_center()
		var half_w: float = b.size.x * 0.5 + 2.5
		var fov_rad: float = deg_to_rad(camera.fov)
		var aspect: float = 16.0 / 9.0
		var half_hfov: float = atan(tan(fov_rad * 0.5) * aspect)
		var dist_w: float = half_w / tan(half_hfov)
		var dist_h: float = (b.size.y * 0.65 + 1.5) / tan(fov_rad * 0.5)
		var dist: float = maxf(dist_w, dist_h) * 1.12
		var cam_h: float = maxf(b.size.y * 0.72, dist * 0.26)
		_camera_shots.append({
			"file": "%02d_%s.png" % [idx, id],
			"pos": Vector3(c.x, cam_h, b.end.z + dist * 0.96),
			"target": Vector3(c.x, b.size.y * 0.36, c.z),
		})
		idx += 1


func _apply_shot(shot: Dictionary) -> void:
	camera.position = shot["pos"]
	camera.look_at(shot["target"], Vector3.UP)


func _capture_all_screenshots(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	for _i in range(4):
		await get_tree().process_frame

	for shot in _camera_shots:
		_apply_shot(shot)
		for _f in range(3):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		var out_path := out_dir.path_join(String(shot["file"]))
		var err := img.save_png(out_path)
		if err == OK:
			print("CAPTURED: " + out_path)
		else:
			push_error("Failed to save screenshot: " + out_path)

	get_tree().quit(0)


func _get_screenshot_dir_arg() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot-dir="):
			return arg.substr("--screenshot-dir=".length())
	return ""


func _list_glbs(dir_path: String, prefix: String) -> Array[String]:
	var result: Array[String] = []
	var da := DirAccess.open(dir_path)
	if da == null:
		push_warning("Cannot open model directory: " + dir_path)
		return result
	da.list_dir_begin()
	var fname := da.get_next()
	while fname != "":
		if not da.current_is_dir() and fname.to_lower().ends_with(".glb"):
			if prefix == "" or fname.begins_with(prefix):
				result.append(dir_path.path_join(fname))
		fname = da.get_next()
	da.list_dir_end()
	result.sort()
	return result


func _compute_hierarchy_aabb(node: Node, parent_xform: Transform3D) -> AABB:
	var xform := parent_xform
	if node is Node3D:
		xform = parent_xform * (node as Node3D).transform

	var combined := AABB()
	var has_any := false

	if node is VisualInstance3D and not (node is Label3D):
		var local_aabb := (node as VisualInstance3D).get_aabb()
		if local_aabb.size.length() > 0.0001:
			combined = _transform_aabb(local_aabb, xform)
			has_any = true

	for child in node.get_children():
		var child_aabb := _compute_hierarchy_aabb(child, xform)
		if child_aabb.size.length() > 0.0001:
			if not has_any:
				combined = child_aabb
				has_any = true
			else:
				combined = combined.merge(child_aabb)

	return combined


func _transform_aabb(aabb: AABB, xform: Transform3D) -> AABB:
	var p := aabb.position
	var s := aabb.size
	var corners := [
		Vector3(p.x, p.y, p.z),
		Vector3(p.x + s.x, p.y, p.z),
		Vector3(p.x, p.y + s.y, p.z),
		Vector3(p.x, p.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z),
		Vector3(p.x + s.x, p.y, p.z + s.z),
		Vector3(p.x, p.y + s.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z + s.z),
	]
	var min_v: Vector3 = xform * corners[0]
	var max_v: Vector3 = min_v
	for i in range(1, corners.size()):
		var v: Vector3 = xform * corners[i]
		min_v = Vector3(min(min_v.x, v.x), min(min_v.y, v.y), min(min_v.z, v.z))
		max_v = Vector3(max(max_v.x, v.x), max(max_v.y, v.y), max(max_v.z, v.z))
	return AABB(min_v, max_v - min_v)
