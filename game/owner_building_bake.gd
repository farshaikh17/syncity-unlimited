class_name OwnerBuildingBake
extends RefCounted
## Turns an owner building file (15 to 17 little surfaces, see-through glass, glossy metal) into a model that draws in 3 to 5 calls
## and looks calmer: natural brick, concrete and roof colours, dark glass that reflects a little, windows that glow at night.
## The shapes are never changed. Materials are shared by every building, so the same textures are not stored twice.

## The parts of a model that keep their photo texture: only the biggest ones. Small parts become one flat colour.
const KEEP_TEXTURE_SHARE: float = 0.12
const MAX_TEXTURED: int = 2
## Natural colour: a little less colourful and a little darker than the files.
const MUTE_SATURATION: float = 0.82
const MUTE_VALUE: float = 0.93
const GLASS_COLOUR: Color = Color(0.055, 0.07, 0.085)

static var _textured: Dictionary = {}
static var _average: Dictionary = {}
static var _flat_mat: StandardMaterial3D
static var _glass_mat: StandardMaterial3D
static var _window_mat: ShaderMaterial


static func bake(src: ArrayMesh) -> ArrayMesh:
	var total: int = 0
	var tris: Array[int] = []
	for s: int in range(src.get_surface_count()):
		var n: int = _tri_count(src.surface_get_arrays(s))
		tris.append(n)
		total += n
	# Pick which textured surfaces stay textured: the biggest ones.
	var textured_ids: Array[int] = []
	var order: Array[int] = []
	for s: int in range(src.get_surface_count()):
		var m: BaseMaterial3D = src.surface_get_material(s) as BaseMaterial3D
		if m != null and m.albedo_texture != null and not _is_glass(m) and not _is_window(m):
			order.append(s)
	order.sort_custom(func(a: int, b: int) -> bool: return tris[a] > tris[b])
	for s: int in order:
		if textured_ids.size() < MAX_TEXTURED and float(tris[s]) >= float(total) * KEEP_TEXTURE_SHARE:
			textured_ids.append(s)
	var flat: Dictionary = _new_group()
	var glass: Dictionary = _new_group()
	var window: Dictionary = _new_group()
	var out: ArrayMesh = ArrayMesh.new()
	for s: int in range(src.get_surface_count()):
		var arrays: Array = src.surface_get_arrays(s)
		var m: BaseMaterial3D = src.surface_get_material(s) as BaseMaterial3D
		if textured_ids.has(s):
			var idx: int = out.get_surface_count()
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out.surface_set_material(idx, textured_material(m))
		elif m != null and _is_glass(m):
			_append(glass, arrays, GLASS_COLOUR)
		elif m != null and _is_window(m):
			_append(window, arrays, Color.WHITE)
		else:
			_append(flat, arrays, _flat_colour(m))
	_flush(out, flat, flat_material())
	_flush(out, glass, glass_material())
	_flush(out, window, window_material())
	return out


## One shared material per texture, tuned: rough, not metal, not glossy.
static func textured_material(src: BaseMaterial3D) -> StandardMaterial3D:
	var key: String = src.albedo_texture.resource_path
	if _textured.has(key):
		return _textured[key] as StandardMaterial3D
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = src.albedo_texture
	m.albedo_color = Color(0.93, 0.915, 0.9)
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.metallic = 0.0
	m.metallic_specular = 0.3
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if src.normal_texture != null:
		m.normal_enabled = true
		m.normal_texture = src.normal_texture
		m.normal_scale = 0.7
	m.resource_name = key.get_file().get_basename()
	_textured[key] = m
	return m


static func flat_material() -> StandardMaterial3D:
	if _flat_mat == null:
		_flat_mat = StandardMaterial3D.new()
		_flat_mat.vertex_color_use_as_albedo = true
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


## The wall and roof shader (owner_facade.gdshader) for one texture and one kind of building. mode 0 keeps the baked wall pattern and
## recolours it per building; mode 1 draws the windows of a glass tower itself. Shared by every building that uses the same texture.
static func facade_material(src: BaseMaterial3D, mode: int, base_size: Vector3, glass_hue: float) -> ShaderMaterial:
	var key: String = "%d|%s|%.2f" % [mode, src.albedo_texture.resource_path if src.albedo_texture != null else "-", glass_hue]
	if _facades.has(key):
		return _facades[key] as ShaderMaterial
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://game/shaders/owner_facade.gdshader") as Shader
	m.set_shader_parameter("mode", mode)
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


static func _is_glass(m: BaseMaterial3D) -> bool:
	return m.resource_name.contains("Glass") or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED


static func _is_window(m: BaseMaterial3D) -> bool:
	return m.resource_name.contains("FakeInterior")


static func _flat_colour(m: BaseMaterial3D) -> Color:
	var c: Color = Color(0.55, 0.52, 0.48)
	if m != null:
		c = m.albedo_color
		if m.albedo_texture != null:
			c = c * _average_colour(m.albedo_texture)
		if m.metallic > 0.3:
			c = c.darkened(0.15)
	return _muted(c)


static func _muted(c: Color) -> Color:
	var out: Color = Color.from_hsv(c.h, c.s * MUTE_SATURATION, c.v * MUTE_VALUE)
	out.a = 1.0
	return out


static func _average_colour(tex: Texture2D) -> Color:
	var key: String = tex.resource_path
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
