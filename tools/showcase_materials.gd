class_name ShowcaseMaterials
extends RefCounted
## Loads the credited art only for the fixed review block. Normal play and Low
## keep their existing materials and do not allocate the review texture arrays.

const SIZE: int = 512
const ROOT: String = "res://assets/textures/"


static func apply(main: Node3D, tile_size: float) -> bool:
	var map: MapView = main.get_node("MapView") as MapView
	if not _bind(map.get_terrain_material(), ["grass_01", "grass_02", "soil_01"], tile_size):
		return false
	var nature: NatureView = main.get_node("NatureView") as NatureView
	var layer: ChunkedMultiMesh = nature.get_node("TreesFull_0") as ChunkedMultiMesh
	if not _bind(layer.material as ShaderMaterial, ["bark_01", "tree_bark_ph_02"], tile_size):
		return false
	var leaf_images: Array[Image] = []
	for folder: String in ["leaf_cutout_01", "leaf_cutout_02"]:
		var leaf: Image = _image(folder, "color_alpha.png")
		if leaf == null:
			return false
		leaf.generate_mipmaps()
		leaf_images.append(leaf)
	var leaves: Texture2DArray = Texture2DArray.new()
	if leaves.create_from_images(leaf_images) != OK:
		return false
	ShowcaseTrees.apply(nature, leaves)
	var buildings: BuildingView = main.get_node("BuildingView") as BuildingView
	if not _bind(buildings.get_facade_material(), [
		"plaster_02", "brick_02", "brick_03", "roof_tiles_02", "roof_tiles_01", "gravel_01", "grass_01",
	], tile_size):
		return false
	var roads: RoadMeshBuilder = main.get_node("RoadMeshBuilder") as RoadMeshBuilder
	if not _bind(roads.get_road_material(), ["asphalt_01", "concrete_02"], tile_size):
		return false
	(main.get_node("CarSampler") as CarSampler).enable_showcase_meshes()
	return true


static func _bind(material: ShaderMaterial, folders: Array[String], tile_size: float) -> bool:
	var colors: Array[Image] = []
	var surfaces: Array[Image] = []
	for folder: String in folders:
		var albedo: Image = _image(folder, "color.jpg")
		var normal: Image = _image(folder, "normal.jpg")
		var roughness: Image = _image(folder, "roughness.jpg")
		if albedo == null or normal == null or roughness == null:
			return false
		albedo.generate_mipmaps()
		colors.append(albedo)
		var packed: PackedByteArray = normal.get_data()
		var rough: PackedByteArray = roughness.get_data()
		# Linear data: the first two OpenGL normal components and roughness.
		for offset: int in range(0, packed.size(), 4):
			packed[offset + 2] = rough[offset]
		var surface: Image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, packed)
		surface.generate_mipmaps()
		surfaces.append(surface)
	var color_array: Texture2DArray = Texture2DArray.new()
	var surface_array: Texture2DArray = Texture2DArray.new()
	if color_array.create_from_images(colors) != OK or surface_array.create_from_images(surfaces) != OK:
		return false
	material.set_shader_parameter("showcase_colors", color_array)
	material.set_shader_parameter("showcase_surfaces", surface_array)
	var start: Vector2 = Vector2(ShowcaseBlock.ORIGIN) * tile_size
	var end: Vector2 = Vector2(ShowcaseBlock.ORIGIN + ShowcaseBlock.SIZE) * tile_size
	material.set_shader_parameter("showcase_bounds", Vector4(start.x, start.y, end.x, end.y))
	material.set_shader_parameter("showcase_enabled", true)
	return true


static func _image(folder: String, file: String) -> Image:
	var path: String = ROOT.path_join(folder).path_join(file)
	var source: Image = Image.load_from_file(path)
	if source == null or source.is_empty():
		push_error("Could not open showcase texture: " + path)
		return null
	source.convert(Image.FORMAT_RGBA8)
	source.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return source
