class_name BuildingMaterialDetail
extends RefCounted
## Original V3-134 material study: one seamless data texture shared by all
## preview buildings. R=render grain, G=masonry mineral, B=roof aggregate,
## A=glazing variation. This is linear data, not baked lighting or a photo.

const SIZE: int = 256
static var _texture: ImageTexture


static func _field(period: int, seed_value: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var points := PackedFloat32Array()
	points.resize(period * period)
	for i: int in range(points.size()):
		points[i] = rng.randf()
	var out := PackedFloat32Array()
	out.resize(SIZE * SIZE)
	for y: int in range(SIZE):
		var fy: float = float(y * period) / SIZE
		var iy: int = floori(fy)
		var ty: float = smoothstep(0.0, 1.0, fy - iy)
		for x: int in range(SIZE):
			var fx: float = float(x * period) / SIZE
			var ix: int = floori(fx)
			var tx: float = smoothstep(0.0, 1.0, fx - ix)
			var a: float = lerpf(points[iy * period + ix], points[iy * period + (ix + 1) % period], tx)
			var row: int = ((iy + 1) % period) * period
			var b: float = lerpf(points[row + ix], points[row + (ix + 1) % period], tx)
			out[y * SIZE + x] = lerpf(a, b, ty)
	return out


static func make_image() -> Image:
	var coarse: PackedFloat32Array = _field(4, 13401)
	var medium: PackedFloat32Array = _field(16, 13402)
	var fine: PackedFloat32Array = _field(128, 13403)
	var glass: PackedFloat32Array = _field(4, 13404)
	var bytes := PackedByteArray()
	bytes.resize(SIZE * SIZE * 4)
	for i: int in range(SIZE * SIZE):
		var offset: int = i * 4
		bytes[offset] = roundi(255.0 * (coarse[i] * 0.57 + medium[i] * 0.23 + fine[i] * 0.20))
		bytes[offset + 1] = roundi(255.0 * (coarse[i] * 0.61 + medium[i] * 0.25 + fine[i] * 0.14))
		bytes[offset + 2] = roundi(255.0 * (coarse[i] * 0.70 + medium[i] * 0.15 + fine[i] * 0.15))
		bytes[offset + 3] = roundi(255.0 * (glass[i] * 0.80 + medium[i] * 0.20))
	var image: Image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, bytes)
	image.generate_mipmaps()
	return image


static func get_texture() -> ImageTexture:
	if _texture == null:
		var image: Image = make_image()
		# One BC3/BC-compatible texture on platforms supporting S3TC. The tiny
		# uncompressed fallback is < 350 KiB including all mip levels.
		if image.compress(Image.COMPRESS_S3TC) != OK:
			image = make_image()
		_texture = ImageTexture.create_from_image(image)
	return _texture


static func enable_preview(material: ShaderMaterial, enabled: bool) -> void:
	material.set_shader_parameter("realistic_material_preview", enabled)
	if enabled:
		material.set_shader_parameter("material_detail_tex", get_texture())
