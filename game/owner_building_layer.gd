class_name OwnerBuildingLayer
extends Node3D
## Draws every owner building in groups (MultiMesh), one group per model and detail level, not one per street.
## Each building is drawn at one of three levels, picked from its distance to the camera:
##   near (little detail), mid, and far (a textured box of 12 triangles).
## Closest buildings get the detail first, up to a triangle budget per level, so the picture stays inside the draw limits
## in a city of any size. Only the buildings near the camera are touched when the camera moves, so it is cheap to keep up to date.

const CELL_M: float = 48.0
const SHADOW_RANGE_END: float = 600.0
const SHADOW_SHRINK_XZ: float = 0.94
const SHADOW_SHRINK_Y: float = 0.92
## A building keeps its detail level until it is this much past the limit, so it does not swap back and forth (flicker)
## while the camera hovers around that distance, and a newcomer does not take its place for being a hair closer.
const KEEP: float = 1.12

## Set by BuildingView from the quality preset (1 = Medium and up, less on Low).
var quality_factor: float = 1.0

var _parts_by_chunk: Dictionary = {} # Vector2i -> Array[Dictionary]
var _slots: Dictionary = {} # model id -> slot Dictionary
var _grid: Dictionary = {} # Vector2i -> Array[Vector2i(slot_index, part_index)]
var _slot_list: Array[Dictionary] = []
## Far boxes and shadows of the plain models, all in one group each (see OwnerBuildingBake.generic_far_box).
var _gfar: MultiMeshInstance3D
var _gshadow: MultiMeshInstance3D
var _dirty: bool = false
var _last_cam: Vector3 = Vector3(1e9, 1e9, 1e9)
var _last_fwd: Vector3 = Vector3.ZERO
var _force: bool = true
## Near and middle meshes are loaded when a building first comes close, and at most max_detail_models models hold them at once:
## video memory stays bounded however many different models the city uses. The rest wait as far boxes.
var _refresh_no: int = 0
var _held: Dictionary = {}
var _pending: Dictionary = {} # model id -> the two files being read in the background
var _active_detail_path: String = ""
var stats: Dictionary = {"near": 0, "mid": 0, "far": 0, "near_tris": 0, "mid_tris": 0}


## Replaces the parts of one chunk. A part is {"id": model, "xf": Transform3D, "col": Color}.
func set_chunk_parts(chunk: Vector2i, parts: Array) -> void:
	if parts.is_empty() and not _parts_by_chunk.has(chunk):
		return
	if parts.is_empty():
		_parts_by_chunk.erase(chunk)
	else:
		_parts_by_chunk[chunk] = parts
	_dirty = true


## How many buildings (not parts) are in the layer.
func building_count() -> int:
	var seen: Dictionary = {}
	for chunk_v: Variant in _parts_by_chunk.keys():
		for p_v: Variant in (_parts_by_chunk[chunk_v] as Array):
			seen[int((p_v as Dictionary).get("bid", -1))] = true
	return seen.size()


func clear_all() -> void:
	_parts_by_chunk.clear()
	_dirty = true
	commit()


## Rebuilds the groups of models whose parts changed. Called once after a batch of chunks changed.
func commit() -> void:
	if not _dirty:
		return
	_dirty = false
	var by_model: Dictionary = {}
	for chunk_v: Variant in _parts_by_chunk.keys():
		for p_v: Variant in (_parts_by_chunk[chunk_v] as Array):
			var p: Dictionary = p_v as Dictionary
			var id: String = str(p["id"])
			if not by_model.has(id):
				by_model[id] = []
			(by_model[id] as Array).append(p)
	for id_v: Variant in _slots.keys():
		if not by_model.has(id_v):
			_free_slot(_slots[id_v] as Dictionary)
			_slots.erase(id_v)
	for id_v: Variant in by_model.keys():
		var id: String = str(id_v)
		var pack: Dictionary = OwnerModels.building_info(id)
		if pack.is_empty():
			continue
		var slot: Dictionary = _slots.get(id, {}) as Dictionary
		if slot.is_empty():
			slot = _make_slot(id, pack)
			_slots[id] = slot
		_fill_slot(slot, by_model[id] as Array)
	_slot_list.clear()
	for s_v: Variant in _slots.values():
		_slot_list.append(s_v as Dictionary)
	_grid.clear()
	for si: int in range(_slot_list.size()):
		var parts: Array = _slot_list[si]["parts"] as Array
		for pi: int in range(parts.size()):
			var o: Vector3 = (parts[pi] as Dictionary)["xf"].origin as Vector3
			var cell: Vector2i = Vector2i(floori(o.x / CELL_M), floori(o.z / CELL_M))
			if not _grid.has(cell):
				_grid[cell] = []
			(_grid[cell] as Array).append(Vector2i(si, pi))
	_fill_generic()
	_force = true


func _make_slot(id: String, pack: Dictionary) -> Dictionary:
	var slot: Dictionary = {"id": id, "pack": pack, "parts": []}
	slot["generic"] = bool(pack.get("generic_far", false))
	if not bool(slot["generic"]):
		slot["far"] = _make_mmi("OwnerFar_" + id, pack["far"] as Mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		slot["shadow"] = _make_mmi("OwnerShadow_" + id, _shadow_mesh(pack), GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		(slot["shadow"] as MultiMeshInstance3D).visibility_range_end = SHADOW_RANGE_END
	slot["used"] = 0
	return slot


## Loads the near and middle meshes of one group, now.
func _load_detail(slot: Dictionary) -> void:
	var id: String = str(slot["id"])
	var detail: Dictionary = OwnerModels.building_detail(id)
	if detail.is_empty():
		push_warning("Building model drawn as a box only: %s: its near or middle file does not load" % id)
		slot["broken"] = true
		return
	var heaviest: int = int((OwnerBuildingTable.data().get("catalogue", {}) as Dictionary).get("max_near_triangles", 60000))
	if int(detail["near_tris"]) > heaviest:
		push_warning("%s: the near file has %d triangles, too heavy to draw; the middle one is used" % [id, int(detail["near_tris"])])
		detail["near"] = detail["mid"]
		detail["near_tris"] = detail["mid_tris"]
	slot["detail"] = detail
	slot["mid"] = _make_mmi("OwnerMid_" + id, detail["mid"] as Mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var near_mesh: Mesh = detail["near"] as Mesh
	if detail.has("motion"):
		var motion: Dictionary = detail["motion"] as Dictionary
		var moving: MovingParts = MovingParts.new()
		moving.setup(motion, "OwnerMoving_" + id, true)
		moving.reach_m = float(OwnerBuildingTable.lod().get("near_m", 48.0)) * KEEP
		add_child(moving)
		for piece: MultiMeshInstance3D in moving.meshes():
			piece.extra_cull_margin = 16384.0
		moving.visible = false
		slot["moving"] = moving
		near_mesh = motion["still"] as Mesh
	slot["near"] = _make_mmi("OwnerNear_" + id, near_mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	for key: String in ["mid", "near"]:
		var mmi: MultiMeshInstance3D = slot[key] as MultiMeshInstance3D
		mmi.multimesh.instance_count = (slot["parts"] as Array).size()
		mmi.multimesh.visible_instance_count = 0
		mmi.visible = false


func _drop_detail(slot: Dictionary) -> void:
	if slot.has("moving"):
		(slot["moving"] as MovingParts).queue_free()
		slot.erase("moving")
	for key: String in ["mid", "near"]:
		if slot.has(key):
			(slot[key] as MultiMeshInstance3D).queue_free()
			slot.erase(key)
	slot.erase("detail")
	slot["near_list"] = PackedInt32Array()
	slot["mid_list"] = PackedInt32Array()


## In a running game the files are read on another thread, and one model a frame is then made ready, so the camera does not stall.
func _want_detail(slot: Dictionary) -> void:
	var id: String = str(slot["id"])
	if slot.has("detail") or slot.has("broken") or _pending.has(id):
		return
	if not is_inside_tree():
		_load_detail(slot)
		return
	# One file at a time: Godot 4.8 can freeze for good when several threaded loads run at once
	# (godotengine/godot#125989, #126500), so the next file is asked for only when the last one is in.
	if not _pending.is_empty():
		return
	var files: Dictionary = OwnerModels.building_files(id)
	if files.is_empty():
		slot["broken"] = true
		return
	var paths: Array[String] = [str(files["near"])]
	if files["mid"] != files["near"]:
		paths.append(str(files["mid"]))
	if ResourceLoader.load_threaded_request(paths[0]) != OK:
		slot["broken"] = true
		return
	_active_detail_path = paths[0]
	_pending[id] = paths


func _fail_detail(id: Variant) -> void:
	_pending.erase(id)
	_held.clear()
	_active_detail_path = ""
	if _slots.has(id):
		(_slots[id] as Dictionary)["broken"] = true
		_force = true


func _finish_one_load() -> void:
	for id_v: Variant in _pending.keys():
		var paths: Array[String] = _pending[id_v] as Array[String]
		for path: String in paths:
			if _held.has(path):
				continue
			if _active_detail_path != path:
				if ResourceLoader.load_threaded_request(path) != OK:
					_fail_detail(id_v)
					return
				_active_detail_path = path
			var status: int = ResourceLoader.load_threaded_get_status(path)
			if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return
			if status != ResourceLoader.THREAD_LOAD_LOADED:
				_fail_detail(id_v)
				return
			var loaded: Resource = ResourceLoader.load_threaded_get(path)
			if loaded == null:
				_fail_detail(id_v)
				return
			_held[path] = loaded
			_active_detail_path = ""
		# Held until the meshes are made, so the files are not read a second time.
		_pending.erase(id_v)
		if _slots.has(id_v):
			_load_detail(_slots[id_v] as Dictionary)
			_force = true
		_held.clear()
		return


## How many models hold their near and middle meshes now.
func detail_count() -> int:
	var n: int = 0
	for slot: Dictionary in _slot_list:
		n += int(slot.has("detail"))
	return n


func _max_detail_models() -> int:
	return int((OwnerBuildingTable.data().get("catalogue", {}) as Dictionary).get("max_detail_models", 200))


## Lets go of the models drawn longest ago, never one that is wanted now.
func _trim_detail(wanted: Dictionary) -> void:
	var spare: Array[Dictionary] = []
	var held: int = 0
	for si: int in range(_slot_list.size()):
		if _slot_list[si].has("detail"):
			held += 1
			if not wanted.has(si):
				spare.append(_slot_list[si])
	var over: int = held - _max_detail_models()
	if over <= 0:
		return
	spare.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["used"]) < int(b["used"]))
	for i: int in range(mini(over, spare.size())):
		_drop_detail(spare[i])


## The shared far boxes and shadows of the plain models: every building of every such model is one instance of the same unit box,
## stretched to the model's size and coloured with the model's average colour.
func _fill_generic() -> void:
	if _gfar == null:
		_gfar = _make_mmi("OwnerFarPlain", OwnerBuildingBake.generic_far_box(), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		_gshadow = _make_mmi("OwnerShadowPlain", OwnerBuildingBake.generic_far_box(), GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		_gshadow.visibility_range_end = SHADOW_RANGE_END
		# Each far building also carries its roof colour (the box's colour is its walls).
		_gfar.multimesh.use_custom_data = true
	var total: int = 0
	for slot: Dictionary in _slot_list:
		if bool(slot["generic"]):
			slot["goffset"] = total
			total += (slot["parts"] as Array).size()
	var far_mm: MultiMesh = _gfar.multimesh
	var sh_mm: MultiMesh = _gshadow.multimesh
	far_mm.instance_count = total
	sh_mm.instance_count = total
	for slot: Dictionary in _slot_list:
		if not bool(slot["generic"]):
			continue
		var pack: Dictionary = slot["pack"] as Dictionary
		var size: Vector3 = pack["base_size"] as Vector3
		var base_col: Color = pack["far_colour"] as Color
		var off: int = int(slot["goffset"])
		var parts: Array = slot["parts"] as Array
		for i: int in range(parts.size()):
			var p: Dictionary = parts[i] as Dictionary
			var xf: Transform3D = (p["xf"] as Transform3D).scaled_local(size)
			var col: Color = (p["col"] as Color) * base_col
			far_mm.set_instance_transform(off + i, xf)
			far_mm.set_instance_color(off + i, col)
			var roof: Color = pack["roof_colour"] as Color
			var shade: float = (p["col"] as Color).v
			far_mm.set_instance_custom_data(off + i, Color(roof.r * shade, roof.g * shade, roof.b * shade, 1.0))
			sh_mm.set_instance_transform(off + i, xf.scaled_local(Vector3(SHADOW_SHRINK_XZ, SHADOW_SHRINK_Y, SHADOW_SHRINK_XZ)))
			sh_mm.set_instance_color(off + i, col)


## The shadow only needs the outline, not the materials: every surface of the far box joined into one, so each model costs one
## shadow draw instead of three or four. Made once per model and kept in its pack.
func _shadow_mesh(pack: Dictionary) -> Mesh:
	if pack.has("shadow"):
		return pack["shadow"] as Mesh
	var far: Mesh = pack["far"] as Mesh
	var st: SurfaceTool = SurfaceTool.new()
	for surface: int in range(far.get_surface_count()):
		var mat: Material = far.surface_get_material(surface)
		# Leaf cards and other cut-outs keep their own surface so the shadow keeps their shape.
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			pack["shadow"] = far
			return far
		st.append_from(far, surface, Transform3D.IDENTITY)
	var joined: ArrayMesh = st.commit()
	if joined.get_surface_count() != 1:
		pack["shadow"] = far
		return far
	joined.surface_set_material(0, null)
	pack["shadow"] = joined
	return joined


func _make_mmi(n: String, mesh: Mesh, shadows: int) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = 0
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.cast_shadow = shadows as GeometryInstance3D.ShadowCastingSetting
	# The whole layer moves with the camera's choice; a generous box stops the groups being culled by their own tiny bounds.
	mmi.extra_cull_margin = 16384.0
	add_child(mmi)
	return mmi


func _fill_slot(slot: Dictionary, parts: Array) -> void:
	slot["parts"] = parts
	slot["hidden_set"] = {}
	slot["near_list"] = PackedInt32Array()
	slot["mid_list"] = PackedInt32Array()
	if slot.has("moving"):
		(slot["moving"] as MovingParts).set_buildings([] as Array[Transform3D])
	for key: String in ["far", "shadow"]:
		if bool(slot["generic"]):
			break
		var mm: MultiMesh = (slot[key] as MultiMeshInstance3D).multimesh
		mm.instance_count = parts.size()
		for i: int in range(parts.size()):
			var p: Dictionary = parts[i] as Dictionary
			var xf: Transform3D = p["xf"] as Transform3D
			if key == "shadow":
				# The shadow box sits just inside the real walls and roof, so the building does not shade itself.
				xf = xf.scaled_local(Vector3(SHADOW_SHRINK_XZ, SHADOW_SHRINK_Y, SHADOW_SHRINK_XZ))
			mm.set_instance_transform(i, xf)
			mm.set_instance_color(i, p["col"] as Color)
	for key: String in ["mid", "near"]:
		if not slot.has(key):
			continue
		var mm: MultiMesh = (slot[key] as MultiMeshInstance3D).multimesh
		mm.instance_count = parts.size()
		mm.visible_instance_count = 0
		(slot[key] as MultiMeshInstance3D).visible = false


func _free_slot(slot: Dictionary) -> void:
	if slot.has("moving"):
		(slot["moving"] as MovingParts).queue_free()
	for key: String in ["far", "shadow", "mid", "near"]:
		if slot.has(key):
			(slot[key] as MultiMeshInstance3D).queue_free()


func _process(_delta: float) -> void:
	if _dirty:
		commit()
	_finish_one_load()
	if _slot_list.is_empty():
		return
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var pos: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	var move: float = float(OwnerBuildingTable.lod().get("refresh_move_m", 3.0))
	if not _force and pos.distance_to(_last_cam) < move and fwd.dot(_last_fwd) > 0.99:
		return
	refresh(pos, fwd)


## Chooses the detail level of every building near the camera and writes it into the groups.
func refresh(cam_pos: Vector3, cam_fwd: Vector3) -> void:
	_force = false
	_last_cam = cam_pos
	_last_fwd = cam_fwd
	var l: Dictionary = OwnerBuildingTable.lod()
	var mid_m: float = float(l.get("mid_m", 120.0)) * quality_factor
	var near_m: float = float(l.get("near_m", 48.0)) * quality_factor
	var near_budget: float = float(l.get("near_tri_budget", 150000)) * quality_factor
	var mid_budget: float = float(l.get("mid_tri_budget", 300000)) * quality_factor
	# Candidates: every building inside the mid radius, in front of the camera (or very close).
	var found: Array[Vector4] = [] # (sorting distance, slot, part, real distance)
	var cx: int = floori(cam_pos.x / CELL_M)
	var cz: int = floori(cam_pos.z / CELL_M)
	# The city camera looks through a narrow lens from far away (see ViewScale): distances count as if it had the normal lens.
	var lens: float = maxf(ViewScale.factor, 0.05)
	var r: int = int(ceil(mid_m * KEEP * lens / CELL_M)) + 1
	# What was drawn in detail last time.
	var was_near: Array[Dictionary] = []
	var was_mid: Array[Dictionary] = []
	for slot_before: Dictionary in _slot_list:
		var n_set: Dictionary = {}
		for pi: int in slot_before["near_list"] as PackedInt32Array:
			n_set[pi] = true
		var m_set: Dictionary = {}
		for pi: int in slot_before["mid_list"] as PackedInt32Array:
			m_set[pi] = true
		was_near.append(n_set)
		was_mid.append(m_set)
	for dz: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			var cell_v: Variant = _grid.get(Vector2i(cx + dx, cz + dz))
			if cell_v == null:
				continue
			for ref_v: Variant in (cell_v as Array):
				var ref: Vector2i = ref_v as Vector2i
				var o: Vector3 = ((_slot_list[ref.x]["parts"] as Array)[ref.y] as Dictionary)["xf"].origin as Vector3
				var to: Vector3 = o + Vector3.UP * 6.0 - cam_pos
				var d: float = to.length() / lens
				var kept: bool = was_near[ref.x].has(ref.y) or was_mid[ref.x].has(ref.y)
				if d >= (mid_m * KEEP if kept else mid_m):
					continue
				if d > 14.0 and to.normalized().dot(cam_fwd) < (0.05 if kept else 0.15):
					continue
				# Sorted by this: buildings already in detail count as a little closer than they are.
				var favour: float = KEEP * KEEP if was_near[ref.x].has(ref.y) else (KEEP if kept else 1.0)
				found.append(Vector4(d / favour, float(ref.x), float(ref.y), d))
	found.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.x < b.x)
	var near_lists: Array[PackedInt32Array] = []
	var mid_lists: Array[PackedInt32Array] = []
	for i: int in range(_slot_list.size()):
		near_lists.append(PackedInt32Array())
		mid_lists.append(PackedInt32Array())
	var near_tris: float = 0.0
	var mid_tris: float = 0.0
	var n_near: int = 0
	var n_mid: int = 0
	_refresh_no += 1
	var wanted: Dictionary = {} # slot index -> true: the models nearest the camera, at most max_detail_models
	var most: int = _max_detail_models()
	for f: Vector4 in found:
		var si: int = int(f.y)
		if not wanted.has(si):
			if wanted.size() >= most:
				continue
			wanted[si] = true
			_slot_list[si]["used"] = _refresh_no
			_want_detail(_slot_list[si])
		if not _slot_list[si].has("detail"):
			continue
		var pack: Dictionary = _slot_list[si]["detail"] as Dictionary
		var nt: float = float(pack.get("near_tris", 6000))
		var mt: float = float(pack.get("mid_tris", 3400))
		var part: int = int(f.z)
		var kept_near: bool = was_near[si].has(part)
		if f.w < (near_m * KEEP if kept_near else near_m) and near_tris + nt <= near_budget:
			near_lists[si].append(int(f.z))
			near_tris += nt
			n_near += 1
		elif mid_tris + mt <= mid_budget:
			mid_lists[si].append(int(f.z))
			mid_tris += mt
			n_mid += 1
	var total: int = 0
	for si: int in range(_slot_list.size()):
		var slot: Dictionary = _slot_list[si]
		total += (slot["parts"] as Array).size()
		if slot.has("detail"):
			_apply_slot(slot, near_lists[si], mid_lists[si])
	_trim_detail(wanted)
	stats = {"near": n_near, "mid": n_mid, "far": total - n_near - n_mid, "near_tris": int(near_tris), "mid_tris": int(mid_tris)}


func _apply_slot(slot: Dictionary, near_list: PackedInt32Array, mid_list: PackedInt32Array) -> void:
	if slot.has("moving") and (slot["near_list"] as PackedInt32Array) != near_list:
		var xforms: Array[Transform3D] = []
		var colors: PackedColorArray = PackedColorArray()
		for pi: int in near_list:
			var part: Dictionary = (slot["parts"] as Array)[pi] as Dictionary
			xforms.append(part["xf"] as Transform3D)
			colors.append(part["col"] as Color)
		(slot["moving"] as MovingParts).set_buildings(xforms, colors)
	var parts: Array = slot["parts"] as Array
	var generic: bool = bool(slot["generic"])
	var goff: int = int(slot.get("goffset", 0))
	var far_mm: MultiMesh = _gfar.multimesh if generic else (slot["far"] as MultiMeshInstance3D).multimesh
	var now_hidden: Dictionary = {}
	for k: String in ["near", "mid"]:
		var list: PackedInt32Array = near_list if k == "near" else mid_list
		var prev: PackedInt32Array = slot[k + "_list"] as PackedInt32Array
		if prev != list:
			var mm: MultiMesh = (slot[k] as MultiMeshInstance3D).multimesh
			mm.visible_instance_count = list.size()
			# A group with no building in it is switched off: the renderer would still issue its draw calls, one per surface.
			(slot[k] as MultiMeshInstance3D).visible = not list.is_empty()
			for j: int in range(list.size()):
				var p: Dictionary = parts[list[j]] as Dictionary
				mm.set_instance_transform(j, p["xf"] as Transform3D)
				mm.set_instance_color(j, p["col"] as Color)
			slot[k + "_list"] = list
		for pi: int in list:
			now_hidden[pi] = true
	# Far boxes of buildings drawn in detail are shrunk to nothing (so nothing is drawn twice) and restored when they leave.
	var prev_hidden: Dictionary = slot["hidden_set"] as Dictionary
	for pi_v: Variant in prev_hidden.keys():
		if not now_hidden.has(pi_v):
			var pr: Dictionary = parts[int(pi_v)] as Dictionary
			far_mm.set_instance_transform(goff + int(pi_v), _far_xf(pr, slot))
	for pi_v: Variant in now_hidden.keys():
		if not prev_hidden.has(pi_v):
			var pn: Dictionary = parts[int(pi_v)] as Dictionary
			far_mm.set_instance_transform(goff + int(pi_v), Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), (pn["xf"] as Transform3D).origin))
	slot["hidden_set"] = now_hidden


## Where a far box stands: the building's own place, and for the shared box also the model's size.
func _far_xf(part: Dictionary, slot: Dictionary) -> Transform3D:
	var xf: Transform3D = part["xf"] as Transform3D
	if bool(slot["generic"]):
		return xf.scaled_local((slot["pack"] as Dictionary)["base_size"] as Vector3)
	return xf
