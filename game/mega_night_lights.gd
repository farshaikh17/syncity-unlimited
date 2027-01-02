class_name MegaNightLights
extends RefCounted
## Night lights of the giant projects: the glass of Gemini's stage models glows at night, so a finished tower is a lit column
## and a half-built one shows its lit floors. The day and night controller sets the level each frame it changes.

static var materials: Array[BaseMaterial3D] = []
static var level: float = 0.0
static var _done: Dictionary = {} # model id -> true
## Warm white with a little blue left in, so the panes keep their colour.
const GLOW: Color = Color(1.0, 0.92, 0.75)
const ENERGY: float = 0.9


## Gives every glass surface of the model (near, middle and far) a glow that follows the night. Glass is a surface whose texture is bluish.
static func light_up(model_id: String, pack: Dictionary) -> int:
	if _done.has(model_id) or pack.is_empty():
		return 0
	_done[model_id] = true
	var lit: int = 0
	for lv: String in ["near", "mid", "far"]:
		var mesh: ArrayMesh = pack.get(lv) as ArrayMesh
		if mesh == null:
			continue
		for i: int in range(mesh.get_surface_count()):
			var mat: BaseMaterial3D = mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null or mat.albedo_texture == null or not is_glass(mat.albedo_texture):
				continue
			var glow: BaseMaterial3D = mat.duplicate() as BaseMaterial3D
			glow.emission_enabled = true
			glow.emission = GLOW
			glow.emission_texture = glow.albedo_texture
			glow.emission_energy_multiplier = level * ENERGY
			mesh.surface_set_material(i, glow)
			materials.append(glow)
			lit += 1
	return lit


## A texture whose average colour is clearly blue or cyan.
static func is_glass(tex: Texture2D) -> bool:
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return false
	if img.is_compressed():
		if img.decompress() != OK:
			return false
	img.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	var c: Color = img.get_pixel(0, 0)
	return c.b > 0.35 and c.b > c.r * 1.2 and c.b >= c.g * 0.9


## 0 in daylight, 1 in the dead of night.
static func set_night(night_w: float) -> void:
	level = night_w
	for m: BaseMaterial3D in materials:
		m.emission_energy_multiplier = night_w * ENERGY
