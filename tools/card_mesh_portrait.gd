extends RefCounted
## Offline mesh thumbnail rasterizer, using the same camera and projection as
## the road card generator on gpt/region-menu. No display server is needed.
const IMAGE_SIZE: Vector2i = Vector2i(512, 304)
const OUTPUT_SIZE: Vector2i = Vector2i(256, 152)
const RIGHT: Vector3 = Vector3(0.9659258, 0.0, -0.2588190)
const UP: Vector3 = Vector3(-0.2241439, 0.5, -0.8365163)
const CAMERA: Vector3 = Vector3(0.1294095, 0.8660254, 0.4829629)


static func portrait(mesh: Mesh) -> Image:
	var vertices: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	for surface: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var paints: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		for i: int in range(indices.size() if not indices.is_empty() else points.size()):
			var index: int = indices[i] if not indices.is_empty() else i
			vertices.append(points[index])
			colors.append(paints[index] if index < paints.size() else Color.WHITE)
	if vertices.is_empty() or vertices.size() % 3 != 0:
		return null
	return render(vertices, colors)


static func render(vertices: PackedVector3Array, colors: PackedColorArray) -> Image:
	var projected: PackedVector3Array = PackedVector3Array()
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for v: Vector3 in vertices:
		var p: Vector3 = Vector3(v.dot(RIGHT), -v.dot(UP), v.dot(CAMERA))
		projected.append(p)
		low = low.min(Vector2(p.x, p.y))
		high = high.max(Vector2(p.x, p.y))
	var span: Vector2 = high - low
	var scale: float = minf((IMAGE_SIZE.x - 30.0) / maxf(1.0, span.x), (IMAGE_SIZE.y - 30.0) / maxf(1.0, span.y))
	var centre: Vector2 = (high + low) * 0.5
	for i: int in range(projected.size()):
		var p: Vector3 = projected[i]
		var pixel: Vector2 = (Vector2(p.x, p.y) - centre) * scale + Vector2(IMAGE_SIZE) * 0.5
		projected[i] = Vector3(pixel.x, pixel.y, p.z)
	var img: Image = Image.create_empty(IMAGE_SIZE.x, IMAGE_SIZE.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var depth: PackedFloat32Array = PackedFloat32Array()
	depth.resize(IMAGE_SIZE.x * IMAGE_SIZE.y)
	depth.fill(-INF)
	for i: int in range(0, projected.size(), 3):
		var a: Vector3 = projected[i]
		var b: Vector3 = projected[i + 1]
		var c: Vector3 = projected[i + 2]
		var pa: Vector2 = Vector2(a.x, a.y)
		var pb: Vector2 = Vector2(b.x, b.y)
		var pc: Vector2 = Vector2(c.x, c.y)
		var area: float = (pb - pa).cross(pc - pa)
		if absf(area) < 0.001:
			continue
		var min_p: Vector2 = pa.min(pb).min(pc).floor().max(Vector2.ZERO)
		var max_p: Vector2 = pa.max(pb).max(pc).ceil().min(Vector2(IMAGE_SIZE - Vector2i.ONE))
		# Alpha in the road mesh is a shader material class, not transparency.
		var rgb: Color = colors[i]
		rgb.a = 1.0
		var normal: Vector3 = (vertices[i + 1] - vertices[i]).cross(vertices[i + 2] - vertices[i]).normalized()
		var shade: float = 0.78 + 0.22 * absf(normal.dot(Vector3(0.35, 0.87, 0.35).normalized()))
		rgb = Color(rgb.r * shade, rgb.g * shade, rgb.b * shade, 1.0)
		for y: int in range(int(min_p.y), int(max_p.y) + 1):
			for x: int in range(int(min_p.x), int(max_p.x) + 1):
				var p: Vector2 = Vector2(x + 0.5, y + 0.5)
				var u: float = (p - pa).cross(pc - pa) / area
				var v: float = (pb - pa).cross(p - pa) / area
				if u < -0.0001 or v < -0.0001 or u + v > 1.0001:
					continue
				var z: float = a.z + (b.z - a.z) * u + (c.z - a.z) * v
				var index: int = y * IMAGE_SIZE.x + x
				if z > depth[index]:
					depth[index] = z
					img.set_pixel(x, y, rgb)
	img.resize(OUTPUT_SIZE.x, OUTPUT_SIZE.y, Image.INTERPOLATE_LANCZOS)
	return img
