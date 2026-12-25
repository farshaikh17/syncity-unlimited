class_name TestGlbValidation
extends RefCounted
## Tests the GLB import validator: every .glb in assets/models/ must
## pass size, texture, triangle-count, footprint and import checks.

static func run(assert_fn: Callable) -> void:
	print("--- TestGlbValidation ---")

	# Check the validator script itself loads.
	var script: GDScript = load("res://tools/validate_glb_import.gd") as GDScript
	assert_fn.call(script != null and script.can_instantiate(), "Validator script loads")

	# Check that all .glb files in assets/models/ are valid.
	var dir: DirAccess = DirAccess.open("res://assets/models/")
	assert_fn.call(dir != null, "assets/models/ directory exists")
	if dir == null:
		return

	var files: PackedStringArray = dir.get_files()

	var glb_count: int = 0
	for file_name: String in files:
		if not file_name.ends_with(".glb"):
			continue
		glb_count += 1
		var path: String = "res://assets/models/" + file_name

		# File must exist and be readable.
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		assert_fn.call(file != null, file_name + " is readable")
		if file != null:
			var size_bytes: int = file.get_length()
			var size_mb: float = float(size_bytes) / 1048576.0
			file.close()
			assert_fn.call(size_mb <= 4.5, file_name + " is <= 4.5 MB (%.2f MB)" % size_mb)

		# Must load cleanly in Godot.
		var scene: PackedScene = load(path) as PackedScene
		assert_fn.call(scene != null, file_name + " loads as PackedScene")
		if scene != null:
			var instance: Node = scene.instantiate()
			assert_fn.call(instance != null, file_name + " instantiates")
			if instance != null:
				# Check all textures <= 1024 px.
				var texture_ok: bool = _check_textures(instance)
				assert_fn.call(texture_ok, file_name + " has all textures <= 1024 px")

				# Check triangle counts and footprint using a mutable dict.
				var state: Dictionary = {"close": 0, "mid": 0, "w": 0.0, "d": 0.0}
				_collect_mesh(instance, state)
				assert_fn.call(state["close"] <= 28000, file_name + " close tris <= 28000 (%d)" % state["close"])
				assert_fn.call(state["mid"] <= 2500, file_name + " mid tris <= 2500 (%d)" % state["mid"])
				assert_fn.call(state["w"] <= 8.0 and state["d"] <= 8.0, file_name + " footprint <= 8 m (%.1f x %.1f)" % [state["w"], state["d"]])

				instance.free()

	assert_fn.call(glb_count > 0, "Found at least one .glb file in assets/models/ (%d)" % glb_count)


## Recursively count triangles and bounds from MeshInstance3D nodes.
static func _collect_mesh(node: Node, state: Dictionary) -> void:
	if node is MeshInstance3D:
		var mesh: Mesh = node.mesh
		if mesh != null:
			var aabb: AABB = mesh.get_aabb()
			var size: Vector3 = aabb.size
			state["w"] = maxf(state["w"], size.x)
			state["d"] = maxf(state["d"], size.z)
			var tris: int = _count_triangles(mesh)
			var name: String = node.name.to_lower()
			if name.begins_with("close") or name.begins_with("high"):
				state["close"] += tris
			elif name.begins_with("mid"):
				state["mid"] += tris
			else:
				state["close"] += tris
	if node.get_child_count() > 0:
		for child in node.get_children():
			_collect_mesh(child, state)


static func _count_triangles(mesh: Mesh) -> int:
	var tris: int = 0
	var surface_count: int = mesh.get_surface_count()
	for i: int in range(surface_count):
		var arrays = mesh.surface_get_arrays(i)
		if arrays == null or arrays.size() < 9:
			continue
		var indices = arrays[8]
		if indices != null and indices.size() > 0:
			tris += indices.size() / 3
		else:
			var vertices = arrays[0]
			if vertices != null:
				tris += vertices.size() / 3
	return tris


## Check all textures are <= 1024 px.
static func _check_textures(node: Node) -> bool:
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
						if w > 1024 or h > 1024:
							return false
					var normal: Texture2D = material.normal_texture
					if normal != null:
						var w: int = normal.get_width()
						var h: int = normal.get_height()
						if w > 1024 or h > 1024:
							return false
					var roughness: Texture2D = material.roughness_texture
					if roughness != null:
						var w: int = roughness.get_width()
						var h: int = roughness.get_height()
						if w > 1024 or h > 1024:
							return false
	if node.get_child_count() > 0:
		for child in node.get_children():
			if not _check_textures(child):
				return false
	return true
