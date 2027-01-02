class_name OwnerBuildingBake
extends RefCounted
## Turns an owner building file (15 to 17 little surfaces, see-through glass, glossy metal) into a model that draws in 3 to 5 calls
## and looks calmer: natural brick, concrete and roof colours, dark glass that reflects a little, windows that glow at night.
## The shapes are never changed. Materials are shared by every building, so the same textures are not stored twice.

## The parts of a model that keep their photo texture: only the biggest ones. Small parts become one flat colour.
const KEEP_TEXTURE_SHARE: float = 0.05
const MAX_TEXTURED: int = 5
## Natural colour: a little less colourful and a little darker than the files.
const MUTE_SATURATION: float = 1.0
const MUTE_VALUE: float = 1.0
const GLASS_COLOUR: Color = Color(0.055, 0.07, 0.085)

static var _textured: Dictionary = {}
static var _average: Dictionary = {}
static var _flat_mat: StandardMaterial3D
static var _glass_mat: StandardMaterial3D
static var _window_mat: ShaderMaterial


## Drop strong facade shader and decoded atlas-image references between bounded validation batches.
## Runtime model materials remain owned by their meshes; this only clears the bake caches.
static func clear_caches() -> void:
	_facades.clear()
	_atlas_images.clear()
	_textured.clear()
	_average.clear()


static func bake(src: ArrayMesh) -> ArrayMesh:
	var total: float = 0.0
	var tris: Array[float] = []
	for s: int in range(src.get_surface_count()):
		var n: float = _area(src.surface_get_arrays(s))
		tris.append(n)
		total += n
	# Pick which textured surfaces stay textured: the biggest ones.
	var textured_ids: Array[int] = []
	var foliage_ids: Array[int] = []
	var order: Array[int] = []
	for s: int in range(src.get_surface_count()):
		var m: BaseMaterial3D = src.surface_get_material(s) as BaseMaterial3D
		if m != null and m.albedo_texture != null and _is_foliage(m):
			foliage_ids.append(s)
		elif m != null and m.albedo_texture != null and not _is_glass(m) and not _is_window(m):
			order.append(s)
	order.sort_custom(func(a: int, b: int) -> bool: return tris[a] > tris[b])
	for s: int in order:
		if textured_ids.size() < MAX_TEXTURED and tris[s] >= total * KEEP_TEXTURE_SHARE:
			textured_ids.append(s)
	var flat: Dictionary = _new_group()
	var glass: Dictionary = _new_group()
	var window: Dictionary = _new_group()
	var out: ArrayMesh = ArrayMesh.new()
	for s: int in range(src.get_surface_count()):
		var arrays: Array = src.surface_get_arrays(s)
		var m: BaseMaterial3D = src.surface_get_material(s) as BaseMaterial3D
		if textured_ids.has(s) or foliage_ids.has(s):
			var idx: int = out.get_surface_count()
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out.surface_set_material(idx, textured_material(m))
		elif m != null and _is_glass(m):
			_append(glass, arrays, GLASS_COLOUR)
		elif m != null and _is_window(m):
			_append(window, arrays, _flat_colour(m, arrays).srgb_to_linear())
		else:
			_append(flat, arrays, _flat_colour(m, arrays))
	_flush(out, flat, flat_material())
	_flush(out, glass, glass_material())
	_flush(out, window, window_material())
	return out


## Embedded textures may have no resource path; distinguish them by their object identity.
static func _texture_key(tex: Texture2D) -> String:
	if tex == null:
		return "-"
	return tex.resource_path if not tex.resource_path.is_empty() else "id:%d" % tex.get_instance_id()


## One shared material per texture, tuned: rough, not metal, not glossy.
static func textured_material(src: BaseMaterial3D) -> StandardMaterial3D:
	var key: String = "%s|%s|%d|%.2f|%d" % [_texture_key(src.albedo_texture), _texture_key(src.normal_texture), int(src.transparency), src.alpha_scissor_threshold, int(src.cull_mode)]
	# Held weakly: when no mesh uses the material any more, it and its pictures are freed.
	if _textured.has(key):
		var alive: StandardMaterial3D = (_textured[key] as WeakRef).get_ref() as StandardMaterial3D
		if alive != null:
			return alive
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = src.albedo_texture
	# Leaf cards keep their cut-out shape (and are seen from both sides).
	m.transparency = src.transparency
	m.alpha_scissor_threshold = src.alpha_scissor_threshold
	m.cull_mode = src.cull_mode
	m.albedo_color = Color(1.0, 1.0, 1.0)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.9
	m.metallic = 0.0
	m.metallic_specular = 0.3
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if src.normal_texture != null:
		m.normal_enabled = true
		m.normal_texture = src.normal_texture
		m.normal_scale = 0.7
	m.resource_name = src.albedo_texture.resource_path.get_file().get_basename()
	_textured[key] = weakref(m)
	return m


## One colour (linear) that stands for a whole far box: the average of its surfaces, weighted by how much of the building each covers.
static func far_average(mesh: Mesh) -> Color:
	var sum: Color = Color(0, 0, 0, 0)
	var total: float = 0.0
	for s: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(s)
		var area: float = maxf(_area(arrays), 0.0001)
		var col: Color = Color(0.5, 0.5, 0.5)
		var vc: Variant = arrays[Mesh.ARRAY_COLOR]
		var m: Material = mesh.surface_get_material(s)
		if vc is PackedColorArray and not (vc as PackedColorArray).is_empty():
			var acc: Color = Color(0, 0, 0, 0)
			for c: Color in (vc as PackedColorArray):
				acc += c
			var n: float = float((vc as PackedColorArray).size())
			col = Color(acc.r / n, acc.g / n, acc.b / n, 1.0)
		elif m is BaseMaterial3D:
			col = _flat_colour(m as BaseMaterial3D, arrays)
		sum += col * area
		total += area
	if total <= 0.0:
		return Color(0.5, 0.5, 0.5, 1.0).srgb_to_linear()
	# Averaging a painted texture washes the colour out; a little more colour brings back what the eye sees from far away.
	var avg: Color = Color(sum.r / total, sum.g / total, sum.b / total, 1.0)
	return Color.from_hsv(avg.h, minf(1.0, avg.s * FAR_SATURATION), minf(1.0, avg.v * FAR_VALUE)).srgb_to_linear()


## The walls and the roof of a far box, each in its own colour (linear): {"wall", "roof"}. The roof is what faces up, the walls what
## faces sideways; every surface counts with its colour and its area. A far building is then drawn with a roof that is not the wall's colour.
static func far_wall_roof(mesh: Mesh) -> Dictionary:
	var wall_sum: Color = Color(0, 0, 0, 0)
	var roof_sum: Color = Color(0, 0, 0, 0)
	var wall_area: float = 0.0
	var roof_area: float = 0.0
	for s: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(s)
		var col: Color = _surface_colour(mesh, s, arrays)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var idx: Variant = arrays[Mesh.ARRAY_INDEX]
		var count: int = (idx as PackedInt32Array).size() if idx is PackedInt32Array else verts.size()
		for t: int in range(0, count - 2, 3):
			var a: int = (idx as PackedInt32Array)[t] if idx is PackedInt32Array else t
			var b: int = (idx as PackedInt32Array)[t + 1] if idx is PackedInt32Array else t + 1
			var c: int = (idx as PackedInt32Array)[t + 2] if idx is PackedInt32Array else t + 2
			var n: Vector3 = (verts[b] - verts[a]).cross(verts[c] - verts[a])
			var area: float = n.length() * 0.5
			if area <= 0.0:
				continue
			var up: float = absf(n.normalized().y)
			if up > 0.7:
				roof_sum += col * area
				roof_area += area
			elif up < 0.5:
				wall_sum += col * area
				wall_area += area
	var walls: Color = _far_tone(wall_sum, wall_area) if wall_area > 0.0 else far_average(mesh)
	var roofs: Color = _far_tone(roof_sum, roof_area) if roof_area > 0.0 else walls
	return {"wall": walls, "roof": roofs}


static func _far_tone(sum: Color, area: float) -> Color:
	var avg: Color = Color(sum.r / area, sum.g / area, sum.b / area, 1.0)
	return Color.from_hsv(avg.h, minf(1.0, avg.s * FAR_SATURATION), minf(1.0, avg.v * FAR_VALUE)).srgb_to_linear()


static func _surface_colour(mesh: Mesh, s: int, arrays: Array) -> Color:
	var col: Color = Color(0.5, 0.5, 0.5)
	var vc: Variant = arrays[Mesh.ARRAY_COLOR]
	var m: Material = mesh.surface_get_material(s)
	if vc is PackedColorArray and not (vc as PackedColorArray).is_empty():
		var acc: Color = Color(0, 0, 0, 0)
		for c: Color in (vc as PackedColorArray):
			acc += c
		var n: float = float((vc as PackedColorArray).size())
		col = Color(acc.r / n, acc.g / n, acc.b / n, 1.0)
	elif m is BaseMaterial3D:
		col = _flat_colour(m as BaseMaterial3D, arrays)
	return col


const FAR_SATURATION: float = 1.25
const FAR_VALUE: float = 1.0
static var _generic_box: ArrayMesh
static var _generic_mat: ShaderMaterial


## The one box that stands for every far building of the "plain" models (houses, homes, shops, industry): a unit footprint, one
## tile high, scaled per building. It is a single surface, so all of them together cost one draw call, not one per model.
static func generic_far_box() -> ArrayMesh:
	if _generic_box != null:
		return _generic_box
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()
	var faces: Array = [
		[Vector3.UP, Vector3(-0.5, 1, -0.5), Vector3(-0.5, 1, 0.5), Vector3(0.5, 1, 0.5), Vector3(0.5, 1, -0.5)],
		[Vector3.BACK, Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5), Vector3(0.5, 1, 0.5), Vector3(-0.5, 1, 0.5)],
		[Vector3.FORWARD, Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, -0.5), Vector3(-0.5, 1, -0.5), Vector3(0.5, 1, -0.5)],
		[Vector3.RIGHT, Vector3(0.5, 0, 0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 1, -0.5), Vector3(0.5, 1, 0.5)],
		[Vector3.LEFT, Vector3(-0.5, 0, -0.5), Vector3(-0.5, 0, 0.5), Vector3(-0.5, 1, 0.5), Vector3(-0.5, 1, -0.5)],
	]
	for f: Array in faces:
		var base: int = v.size()
		for k: int in range(1, 5):
			v.append(f[k] as Vector3)
			n.append(f[0] as Vector3)
			# Walls a little darker than the roof, as a lit box would look.
			c.append(Color.WHITE if (f[0] as Vector3) == Vector3.UP else Color(0.86, 0.86, 0.86))
		idx.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2])) # Godot draws the clockwise side
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = idx
	_generic_box = ArrayMesh.new()
	_generic_box.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_generic_box.surface_set_material(0, generic_far_material())
	return _generic_box


static func generic_far_material() -> ShaderMaterial:
	if _generic_mat == null:
		var shader: Shader = Shader.new()
		shader.code = GENERIC_FAR_SHADER
		_generic_mat = ShaderMaterial.new()
		_generic_mat.shader = shader
		_generic_mat.resource_name = "owner_far_generic"
	return _generic_mat


## Rows of windows on the walls and a darker, rimmed roof, so a far building does not read as a plain coloured box. The windows
## are measured in metres in the world (one floor is 3 m), and fade out where they get too small to draw without shimmering.
const GENERIC_FAR_SHADER: String = """
shader_type spatial;
render_mode specular_disabled;

varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 box_pos;
varying vec3 roof_col;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	box_pos = VERTEX;
	roof_col = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	vec3 colour = COLOR.rgb;
	if (world_normal.y > 0.7) {
		// The roof has its own colour (the model's), with a darker rim.
		float edge = max(abs(box_pos.x), abs(box_pos.z));
		colour = mix(roof_col, vec3(0.10, 0.10, 0.11), edge > 0.43 ? 0.18 : 0.0);
	} else {
		float along = abs(world_normal.x) > abs(world_normal.z) ? world_pos.z : world_pos.x;
		vec2 cell = vec2(along / 2.4, world_pos.y / 3.0);
		vec2 f = fract(cell);
		float window = step(0.22, f.x) * step(f.x, 0.78) * step(0.28, f.y) * step(f.y, 0.78);
		float detail = clamp(1.5 - max(fwidth(cell.x), fwidth(cell.y)) * 2.5, 0.0, 1.0);
		// Where windows are too small to draw, keep their average darkness.
		float dark = mix(0.28, window, detail);
		colour = mix(colour, vec3(0.05, 0.08, 0.12), dark * 0.7);
	}
	ALBEDO = colour;
	ROUGHNESS = 1.0;
}
"""


static func flat_material() -> StandardMaterial3D:
	if _flat_mat == null:
		_flat_mat = StandardMaterial3D.new()
		_flat_mat.vertex_color_use_as_albedo = true
		_flat_mat.vertex_color_is_srgb = true
		_flat_mat.roughness = 1.0
		_flat_mat.metallic = 0.0
		_flat_mat.metallic_specular = 0.0
		_flat_mat.resource_name = "owner_flat"
	return _flat_mat


## Opaque and dark with a soft shine: glass mirrors the sky a little but is never see-through, so it costs no sorting.
static func glass_material() -> StandardMaterial3D:
	if _glass_mat == null:
		_glass_mat = StandardMaterial3D.new()
		_glass_mat.vertex_color_use_as_albedo = true
		_glass_mat.vertex_color_is_srgb = true
		_glass_mat.roughness = 0.14
		_glass_mat.metallic = 0.0
		_glass_mat.metallic_specular = 0.7
		_glass_mat.resource_name = "owner_glass"
	return _glass_mat


static func window_material() -> ShaderMaterial:
	if _window_mat == null:
		_window_mat = ShaderMaterial.new()
		_window_mat.shader = load("res://game/shaders/owner_window.gdshader") as Shader
		_window_mat.resource_name = "owner_window"
	return _window_mat


## The material that a far box uses (one flat texture on a box).
static func far_material(src: BaseMaterial3D) -> StandardMaterial3D:
	return textured_material(src)


static var _facades: Dictionary = {}


## Adds real things on the roof of a model (air units, a plant room, a water tank, solar panels) as one more surface of flat colour,
## so the far boxes and the plain tower models read as busy roofs. Same model, same roof. About 60 triangles.
static func add_roof_props(mesh: ArrayMesh, size: Vector3, seed_id: int) -> void:
	var g: Dictionary = _new_group()
	var w: float = size.x
	var d: float = size.z
	var top: float = size.y
	var unit: float = minf(w, d)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_id
	var count: int = 2 + rng.randi() % 2
	for i: int in range(count):
		var kind: int = rng.randi() % 4
		var sx: float = unit * rng.randf_range(0.12, 0.22)
		var sz: float = unit * rng.randf_range(0.12, 0.22)
		var sy: float = unit * rng.randf_range(0.06, 0.12)
		var col: Color = Color(0.50, 0.50, 0.49)
		if kind == 1:
			sy *= 1.7
			col = Color(0.47, 0.45, 0.41) # plant room
		elif kind == 2:
			sx *= 1.6
			sz *= 1.3
			sy *= 0.35
			col = Color(0.14, 0.20, 0.32) # solar panels
		elif kind == 3:
			sx = sz
			sy *= 2.0
			col = Color(0.50, 0.33, 0.22) # water tank
		var cx: float = rng.randf_range(-w * 0.32, w * 0.32)
		var cz: float = rng.randf_range(-d * 0.32, d * 0.32)
		_add_box(g, Vector3(cx, top + sy * 0.5, cz), Vector3(sx, sy, sz), col)
	_flush(mesh, g, flat_material())


static func _add_box(group: Dictionary, c: Vector3, sz: Vector3, colour: Color) -> void:
	var h: Vector3 = sz * 0.5
	var faces: Array = [
		[Vector3(0, 1, 0), Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
		[Vector3(0, 0, 1), Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
		[Vector3(0, 0, -1), Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
		[Vector3(1, 0, 0), Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)],
		[Vector3(-1, 0, 0), Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
	]
	var gv: PackedVector3Array = group["v"] as PackedVector3Array
	var gn: PackedVector3Array = group["n"] as PackedVector3Array
	var gc: PackedColorArray = group["c"] as PackedColorArray
	var gi: PackedInt32Array = group["i"] as PackedInt32Array
	for f: Array in faces:
		var base: int = gv.size()
		for k: int in range(1, 5):
			gv.append(c + (f[k] as Vector3) * h)
			gn.append(f[0] as Vector3)
			gc.append(colour)
		# Wound so the outside faces the camera whichever way the corners were listed.
		var a: Vector3 = gv[base + 1] - gv[base]
		var b: Vector3 = gv[base + 2] - gv[base]
		if a.cross(b).dot(f[0] as Vector3) > 0.0:
			gi.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
		else:
			gi.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))
	group["v"] = gv
	group["n"] = gn
	group["c"] = gc
	group["i"] = gi


## The wall and roof shader (owner_facade.gdshader) for one texture and one kind of building. mode 0 keeps the baked wall pattern and
## recolours it per building; mode 1 draws the windows of a glass tower itself. Shared by every building that uses the same texture.
static func facade_material(src: BaseMaterial3D, mode: int, base_size: Vector3, glass_hue: float) -> ShaderMaterial:
	var key: String = "%d|%s|%.2f" % [mode, _texture_key(src.albedo_texture), glass_hue]
	if _facades.has(key):
		return _facades[key] as ShaderMaterial
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://game/shaders/owner_facade.gdshader") as Shader
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("planted_tex", load("res://assets/textures/planted_roof_01/color.png"))
	m.set_shader_parameter("shingle_tex", load("res://assets/textures/wood_shingle_01/color.png"))
	m.set_shader_parameter("has_tex", src.albedo_texture != null)
	if src.albedo_texture != null:
		m.set_shader_parameter("albedo_tex", src.albedo_texture)
	m.set_shader_parameter("half_size", Vector2(base_size.x * 0.5, base_size.z * 0.5))
	m.set_shader_parameter("glass_hue", glass_hue)
	m.resource_name = "owner_facade_" + key.get_slice("|", 1).get_file().get_basename()
	_facades[key] = m
	return m


## Gives the wall surfaces of a model the facade shader (their baked texture stays as the pattern for masonry).
static func apply_facade(mesh: ArrayMesh, mode: int, base_size: Vector3, glass_hue: float) -> void:
	for s: int in range(mesh.get_surface_count()):
		var m: BaseMaterial3D = mesh.surface_get_material(s) as BaseMaterial3D
		if m != null and m.albedo_texture != null and not _is_glass(m) and not _is_window(m):
			mesh.surface_set_material(s, facade_material(m, mode, base_size, glass_hue))


## Leaves: a textured surface cut out by its alpha. It stays a real textured part (never turned into dark glass).
static func _is_foliage(m: BaseMaterial3D) -> bool:
	return m.albedo_texture != null and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and not m.resource_name.contains("Glass")


static func _is_glass(m: BaseMaterial3D) -> bool:
	return m.resource_name.contains("Glass") or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED


static func _is_window(m: BaseMaterial3D) -> bool:
	# The panes of the brick rows ("FakeInterior"), of the suburban houses ("Window") and of the new homes ("glass_dark") light up at night.
	var n: String = m.resource_name
	return n.contains("FakeInterior") or n.contains("Window") or n.begins_with("glass_dark")


static func _flat_colour(m: BaseMaterial3D, arrays: Array = []) -> Color:
	var c: Color = Color(0.55, 0.52, 0.48)
	if m != null:
		c = m.albedo_color
		if m.albedo_texture != null:
			c = c * (_atlas_colour(m.albedo_texture, arrays) if m.albedo_texture.resource_path.contains("atlas") and not arrays.is_empty() else _average_colour(m.albedo_texture))
		if m.metallic > 0.3:
			c = c.darkened(0.15)
	return _muted(c)


static func _muted(c: Color) -> Color:
	var out: Color = Color.from_hsv(c.h, c.s * MUTE_SATURATION, c.v * MUTE_VALUE)
	out.a = 1.0
	return out


static var _atlas_images: Dictionary = {}


## A shared atlas holds many things (leaves, bark, flowers): a part takes the colour of the patch it points at, not of the whole sheet.
static func _atlas_colour(tex: Texture2D, arrays: Array) -> Color:
	var uvs: Variant = arrays[Mesh.ARRAY_TEX_UV]
	if not (uvs is PackedVector2Array) or (uvs as PackedVector2Array).is_empty():
		return _average_colour(tex)
	var key: String = _texture_key(tex)
	if not _atlas_images.has(key):
		var img: Image = tex.get_image()
		if img != null and not img.is_empty() and img.is_compressed():
			img.decompress()
		_atlas_images[key] = img
	var image: Image = _atlas_images[key] as Image
	if image == null or image.is_empty():
		return _average_colour(tex)
	var list: PackedVector2Array = uvs as PackedVector2Array
	var step: int = maxi(1, list.size() / 24)
	var sum: Color = Color(0, 0, 0, 0)
	var n: int = 0
	for i: int in range(0, list.size(), step):
		var uv: Vector2 = list[i]
		var px: Vector2i = Vector2i(clampi(int(fposmod(uv.x, 1.0) * image.get_width()), 0, image.get_width() - 1), clampi(int(fposmod(uv.y, 1.0) * image.get_height()), 0, image.get_height() - 1))
		sum += image.get_pixelv(px)
		n += 1
	return Color(sum.r / n, sum.g / n, sum.b / n, 1.0) if n > 0 else _average_colour(tex)


static func _average_colour(tex: Texture2D) -> Color:
	var key: String = _texture_key(tex)
	if _average.has(key):
		return _average[key] as Color
	var avg: Color = Color(0.6, 0.55, 0.5)
	var img: Image = tex.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		img.resize(1, 1, Image.INTERPOLATE_LANCZOS)
		avg = img.get_pixel(0, 0)
	_average[key] = avg
	return avg


## Surface area of a mesh part: what the eye sees, unlike the triangle count (a flat roof is big and has two triangles).
static func _area(arrays: Array) -> float:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var idx: Variant = arrays[Mesh.ARRAY_INDEX]
	var total: float = 0.0
	var count: int = (idx as PackedInt32Array).size() if idx is PackedInt32Array else verts.size()
	for t: int in range(0, count - 2, 3):
		var a: int = (idx as PackedInt32Array)[t] if idx is PackedInt32Array else t
		var b: int = (idx as PackedInt32Array)[t + 1] if idx is PackedInt32Array else t + 1
		var c: int = (idx as PackedInt32Array)[t + 2] if idx is PackedInt32Array else t + 2
		total += (verts[b] - verts[a]).cross(verts[c] - verts[a]).length() * 0.5
	return total


static func _tri_count(arrays: Array) -> int:
	var idx: Variant = arrays[Mesh.ARRAY_INDEX]
	if idx is PackedInt32Array:
		return (idx as PackedInt32Array).size() / 3
	return (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


static func _new_group() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}


static func _append(group: Dictionary, arrays: Array, colour: Color) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array if arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array else PackedVector3Array()
	# Packed arrays are copied when read out of a Dictionary, so they are changed here and put back.
	var gv: PackedVector3Array = group["v"] as PackedVector3Array
	var gn: PackedVector3Array = group["n"] as PackedVector3Array
	var gc: PackedColorArray = group["c"] as PackedColorArray
	var gi: PackedInt32Array = group["i"] as PackedInt32Array
	var base: int = gv.size()
	gv.append_array(verts)
	for i: int in range(verts.size()):
		gn.append(norms[i] if i < norms.size() else Vector3.UP)
		gc.append(colour)
	var idx: Variant = arrays[Mesh.ARRAY_INDEX]
	if idx is PackedInt32Array:
		for i: int in (idx as PackedInt32Array):
			gi.append(base + i)
	else:
		for i: int in range(verts.size()):
			gi.append(base + i)
	group["v"] = gv
	group["n"] = gn
	group["c"] = gc
	group["i"] = gi


static func _flush(out: ArrayMesh, group: Dictionary, mat: Material) -> void:
	if (group["v"] as PackedVector3Array).is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = group["v"]
	arrays[Mesh.ARRAY_NORMAL] = group["n"]
	arrays[Mesh.ARRAY_COLOR] = group["c"]
	arrays[Mesh.ARRAY_INDEX] = group["i"]
	var idx: int = out.get_surface_count()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(idx, mat)
