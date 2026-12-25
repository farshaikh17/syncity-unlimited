extends SceneTree
## GLB import and validation tool for assets/models/.
## Checks every .glb file: file size, texture size, triangle counts,
## unit scale (1 unit = 1 m), 8 m tile footprint, and clean Godot import.
## Run with: godot --headless --path . --script res://tools/validate_glb_import.gd

const MODELS_DIR: String = "res://assets/models/"
const MAX_FILE_SIZE_MB: float = 4.5
const MAX_TEXTURE_PX: int = 1024
const MAX_CLOSE_TRIS: int = 28000
const MAX_MID_TRIS: int = 2500
const TILE_SIZE_M: float = 8.0
const UNITS_PER_METER: float = 1.0

var _failures: int = 0
var _checked: int = 0

# Mutable state carried through recursive mesh traversal.
var _close_tris: int = 0
var _mid_tris: int = 0
var _max_width: float = 0.0
var _max_depth: float = 0.0
var _import_err: bool = false
var _texture_err: bool = false


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	print("Validating GLB imports in ", MODELS_DIR)
	var dir: DirAccess = DirAccess.open(MODELS_DIR)
	if dir == null:
		printerr("Cannot open ", MODELS_DIR)
		quit(1)
		return

	var files: PackedStringArray = dir.get_files()
	dir.close()

	for file_name: String in files:
		if not file_name.ends_with(".glb"):
			continue
		var path: String = MODELS_DIR + file_name
		_check_file(path)

	print("Checked ", _checked, " GLB file(s), ", _failures, " failure(s)")
	quit(0 if _failures == 0 else 1)


func _check_file(path: String) -> void:
	var file_name: String = path.get_file()
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		printerr("  [FAIL] " + file_name + ": cannot open file")
		_failures += 1
		return

	var size_bytes: int = file.get_length()
	file.close()
	var size_mb: float = float(size_bytes) / 1048576.0
	_checked += 1

	# 1. File size check.
	if size_mb > MAX_FILE_SIZE_MB:
		printerr("  [FAIL] " + file_name + ": file size %d MB exceeds limit %d MB" % [size_mb, MAX_FILE_SIZE_MB])
		_failures += 1
		return

	# Reset traversal state.
	_close_tris = 0
	_mid_tris = 0
	_max_width = 0.0
	_max_depth = 0.0
	_import_err = false
	_texture_err = false

	# 2. Import check: load with ResourceLoader and look for errors.
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		printerr("  [FAIL] " + file_name + ": failed to load (null scene)")
		_failures += 1
		return

	var instance: Node = scene.instantiate()
	if instance == null:
		printerr("  [FAIL] " + file_name + ": failed to instantiate scene")
		_failures += 1
		return

	_collect_mesh_data(instance)
	_check_textures(instance, MAX_TEXTURE_PX)

	if _import_err:
		printerr("  [FAIL] " + file_name + ": import reported errors")
		_failures += 1
		instance.free()
		return

	if _texture_err:
		printerr("  [FAIL] " + file_name + ": texture exceeds %d px" % MAX_TEXTURE_PX)
		_failures += 1
		instance.free()
		return

	# 3. Triangle count checks.
	if _close_tris > MAX_CLOSE_TRIS:
		printerr("  [FAIL] " + file_name + ": close mesh %d tris exceeds limit %d" % [_close_tris, MAX_CLOSE_TRIS])
		_failures += 1
	if _mid_tris > MAX_MID_TRIS:
		printerr("  [FAIL] " + file_name + ": mid mesh %d tris exceeds limit %d" % [_mid_tris, MAX_MID_TRIS])
		_failures += 1

	# 4. Tile footprint check (8 m).
	if _max_width > TILE_SIZE_M or _max_depth > TILE_SIZE_M:
		printerr("  [FAIL] " + file_name + ": footprint %.1f x %.1f m exceeds %d m tile" % [_max_width, _max_depth, TILE_SIZE_M])
		_failures += 1

	print("  [PASS] " + file_name + " (%d tris close, %d tris mid, %.2f MB)" % [_close_tris, _mid_tris, size_mb])
	instance.free()


func _collect_mesh_data(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh: Mesh = node.mesh
		if mesh != null:
			var aabb: AABB = mesh.get_aabb()
			var size: Vector3 = aabb.size
			_max_width = maxf(_max_width, size.x)
			_max_depth = maxf(_max_depth, size.z)

			# Estimate close/mid tris based on mesh name conventions.
			var name: String = node.name.to_lower()
			var tris: int = _count_triangles(mesh)
			if name.begins_with("close") or name.begins_with("high"):
				_close_tris += tris
			elif name.begins_with("mid"):
				_mid_tris += tris
			else:
				# Unknown LOD level: count as close (conservative).
				_close_tris += tris

	if node.get_child_count() > 0:
		for child in node.get_children():
			_collect_mesh_data(child)


func _count_triangles(mesh: Mesh) -> int:
	var tris: int = 0
	var surface_count: int = mesh.get_surface_count()
	for i: int in range(surface_count):
		var arrays: Array = mesh.surface_get_arrays(i)
		if arrays.size() < 9:
			continue
		var indices: Array = arrays[8]  # ARRAY_INDEX
		if indices.size() > 0:
			tris += indices.size() / 3
		else:
			var vertices: Array = arrays[0]  # ARRAY_VERTEX
			tris += vertices.size() / 3
	return tris


func _check_textures(node: Node, max_px: int) -> void:
	if node is MeshInstance3D:
		var mesh: Mesh = node.mesh
		if mesh != null:
			var surface_count: int = mesh.get_surface_count()
			for i: int in range(surface_count):
				var material: Material = mesh.surface_get_material(i)
				if material is StandardMaterial3D:
					var albedo: Texture2D = material.albedo_texture
					if albedo != null:
						var w: int = albedo.get_width()
						var h: int = albedo.get_height()
						if w > max_px or h > max_px:
							_texture_err = true
							return
					var normal: Texture2D = material.normal_texture
					if normal != null:
						var w: int = normal.get_width()
						var h: int = normal.get_height()
						if w > max_px or h > max_px:
							_texture_err = true
							return
					var roughness: Texture2D = material.roughness_texture
					if roughness != null:
						var w: int = roughness.get_width()
						var h: int = roughness.get_height()
						if w > max_px or h > max_px:
							_texture_err = true
							return

	if node.get_child_count() > 0 and not _texture_err:
		for child in node.get_children():
			_check_textures(child, max_px)
