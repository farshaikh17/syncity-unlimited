class_name BlenderApartment
extends RefCounted
## Imported apartment meshes and the shared, vertex-coloured material.

const STYLES: Array[String] = ["buff", "red", "white", "brown"]
const MODEL_DIR: String = "res://assets/models/blender/"
static var _mesh_cache: Dictionary = {}


static func load_mesh(path: String) -> ArrayMesh:
	if _mesh_cache.has(path):
		return _mesh_cache[path] as ArrayMesh
	if ResourceLoader.exists(path, "PackedScene"):
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			return null
		var root: Node = scene.instantiate()
		var instance: MeshInstance3D = root as MeshInstance3D
		if instance == null:
			var children: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
			if not children.is_empty():
				instance = children[0] as MeshInstance3D
		var imported: ArrayMesh = instance.mesh as ArrayMesh if instance != null else null
		root.free()
		if imported != null:
			_mesh_cache[path] = imported
		return imported
	if not FileAccess.file_exists(path):
		return null
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if document.append_from_file(path, state) != OK or state.meshes.is_empty():
		push_error("Cannot read " + path)
		return null
	var source: ImporterMesh = state.meshes[0].mesh
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.get_surface_arrays(0))
	_mesh_cache[path] = mesh
	return mesh


static func model_pair(style: String, family: String = "apartment") -> Dictionary:
	if style.is_empty():
		return {}
	var prefix: String = MODEL_DIR + family + "_" + style
	var close: ArrayMesh = load_mesh(prefix + ".glb")
	var mid: ArrayMesh = load_mesh(prefix + "_mid.glb")
	return {"close": close, "mid": mid} if close != null and mid != null else {}


static func material(use_maps: bool = true) -> ShaderMaterial:
	var result: ShaderMaterial = ShaderMaterial.new()
	result.shader = load("res://game/shaders/blender_apartment.gdshader") as Shader
	result.set_shader_parameter("use_maps", false)
	if not use_maps:
		return result
	var colors: Array[Image] = []
	var data: Array[Image] = []
	var average: Vector4 = Vector4.ZERO
	# Order: brick, plaster, concrete, gravel.
	for index: int in range(4):
		var folder: String = "res://assets/textures/" + ["brick_02", "plaster_01", "concrete_02", "gravel_01"][index]
		var albedo: Image = _read_map(folder + "/color.jpg")
		var normal: Image = _read_map(folder + "/normal.jpg")
		var roughness: Image = _read_map(folder + "/roughness.jpg")
		if albedo == null or normal == null or roughness == null:
			return result
		var rough: PackedByteArray = roughness.get_data()
		var sum: float = 0.0
		for y: int in range(0, 512, 8):
			for x: int in range(0, 512, 8):
				sum += albedo.get_pixel(x, y).srgb_to_linear().get_luminance()
		average[index] = sum / 4096.0
		albedo.generate_mipmaps()
		colors.append(albedo)
		var packed: PackedByteArray = normal.get_data()
		for i: int in range(0, packed.size(), 4):
			packed[i + 2] = rough[i]
		var detail: Image = Image.create_from_data(512, 512, false, Image.FORMAT_RGBA8, packed)
		detail.generate_mipmaps()
		data.append(detail)
	var albedo_array: Texture2DArray = Texture2DArray.new()
	var detail_array: Texture2DArray = Texture2DArray.new()
	if albedo_array.create_from_images(colors) != OK or detail_array.create_from_images(data) != OK:
		return result
	result.set_shader_parameter("surface_color", albedo_array)
	result.set_shader_parameter("surface_detail", detail_array)
	result.set_shader_parameter("map_average", average)
	result.set_shader_parameter("use_maps", true)
	return result


static func _read_map(path: String) -> Image:
	var texture: Texture2D = load(path) as Texture2D
	var image: Image = texture.get_image() if texture != null else null
	if image == null or image.is_empty() or (image.is_compressed() and image.decompress() != OK):
		return null
	image.convert(Image.FORMAT_RGBA8)
	image.clear_mipmaps()
	image.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	return image
