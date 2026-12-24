class_name ShaderNoise
extends RefCounted
## One small tiling value-noise texture shared by every ground, road, water, wall and sky shader.
## Shaders used to compute noise from scratch for every pixel, which integrated GPUs cannot afford.
## R = noise value at a cell, G = the cell to its right, B = the cell below it, so a single fetch gives height and slope.

const SIZE: int = 256

static var _texture: ImageTexture


static func get_texture() -> ImageTexture:
	if _texture != null:
		return _texture
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 90210
	var values: PackedByteArray = PackedByteArray()
	values.resize(SIZE * SIZE)
	for i: int in range(values.size()):
		values[i] = rng.randi() & 0xFF
	var data: PackedByteArray = PackedByteArray()
	data.resize(SIZE * SIZE * 3)
	for y: int in range(SIZE):
		var row: int = y * SIZE
		var next_row: int = ((y + 1) % SIZE) * SIZE
		for x: int in range(SIZE):
			var o: int = (row + x) * 3
			data[o] = values[row + x]
			data[o + 1] = values[row + (x + 1) % SIZE]
			data[o + 2] = values[next_row + x]
	var img: Image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGB8, data)
	img.generate_mipmaps()
	_texture = ImageTexture.create_from_image(img)
	return _texture


static func make_material(shader_path: String) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(shader_path) as Shader
	mat.set_shader_parameter("noise_tex", get_texture())
	if shader_path in ["res://game/shaders/foliage.gdshader", "res://game/shaders/building_facade.gdshader"]:
		mat.set_shader_parameter("tree_sprigs", preload("res://assets/textures/tree_sprigs/sprigs.png"))
	return mat
