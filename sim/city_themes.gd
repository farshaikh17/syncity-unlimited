class_name CityThemes
extends RefCounted
## What the city looks like: Indian, American, European, glass, futuristic or one colour. A theme only changes how buildings are
## drawn; it never changes who lives or works in them. The whole city has one theme (or a mix) and any district can have its own.
## A building remembers its look as b["theme"], for example "european" or "mono#e8e2d6". No theme means the classic look.

const DEFAULT_PATH: String = "res://data/themes.json"
const MIXED: String = "mixed"
const CLASSIC: String = "default"
const ORDER: Array[String] = ["indian", "american", "european", "east_asian", "middle_eastern", "latin_american", "african", "glass", "future", "mono"]

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = null
		var file: FileAccess = FileAccess.open(DEFAULT_PATH, FileAccess.READ)
		if file != null:
			parsed = JSON.parse_string(file.get_as_text())
		var by_id: Dictionary = {}
		var mono: String = "#e8e2d6"
		if typeof(parsed) == TYPE_DICTIONARY:
			for t_v: Variant in ((parsed as Dictionary).get("themes", []) as Array):
				by_id[str((t_v as Dictionary)["id"])] = t_v
			mono = str((parsed as Dictionary).get("mono_default", mono))
		for id_v: Variant in ModLoader.themes().keys():
			by_id[str(id_v)] = ModLoader.themes()[id_v]
		_data = {"themes": by_id, "mono_default": mono}
	return _data


static func defs() -> Dictionary:
	return data()["themes"] as Dictionary


static func mono_default() -> String:
	return str(data()["mono_default"])


static func is_theme(id: String) -> bool:
	return defs().has(id.get_slice("#", 0))


static func theme_name(id: String) -> String:
	if id == CLASSIC:
		return "Classic mix"
	if id == MIXED:
		return "Mixed"
	var base: String = id.get_slice("#", 0)
	return str((defs()[base] as Dictionary)["name"]) if defs().has(base) else id.capitalize()


static func theme_text(id: String) -> String:
	if id == CLASSIC:
		return "The first look of the game: a mix of town and city styles."
	if id == MIXED:
		return "Several looks side by side, by the shares you pick."
	return str((defs()[id] as Dictionary).get("text", "")) if defs().has(id) else ""


## The theme part of a theme key ("mono#e8e2d6" gives "mono").
static func base_of(key: String) -> String:
	return key.get_slice("#", 0)


static func colour_of(key: String) -> String:
	return key.get_slice("#", 1) if key.contains("#") else mono_default()


## A colour from one of a theme's palettes; fallback when the theme has none.
static func pick(theme: String, group: String, rng: RandomNumberGenerator, fallback: Color = Color(0.7, 0.7, 0.7)) -> Color:
	var def: Dictionary = defs().get(base_of(theme), {}) as Dictionary
	var arr: Array = (def.get("palettes", {}) as Dictionary).get(group, []) as Array
	if arr.is_empty():
		return fallback
	return Color(str(arr[rng.randi_range(0, arr.size() - 1)]))


## Palettes the older building styles use, for a theme that wants them painted differently. Empty for the classic look.
static func palette_overrides(theme: String) -> Dictionary:
	var base: String = base_of(theme)
	if base == "mono":
		return _mono_palettes(Color(colour_of(theme)))
	return (defs().get(base, {}) as Dictionary).get("palettes", {}) as Dictionary


static func _mono_palettes(c: Color) -> Dictionary:
	var out: Dictionary = {}
	var main: Array = [c.to_html(false), c.darkened(0.04).to_html(false), c.lightened(0.04).to_html(false)]
	var dark: Array = [c.darkened(0.22).to_html(false), c.darkened(0.28).to_html(false)]
	for g: String in ["brick", "render", "siding", "stone", "awning", "wall", "accent", "trim"]:
		out[g] = main
	for g: String in ["roof_pitch", "roof_flat", "roof"]:
		out[g] = dark
	out["glass"] = [c.darkened(0.08).to_html(false)]
	return out


## The look one building gets, or "" for the classic look. District looks win over the city's.
static func resolve(city_theme: String, mono_colour: String, mix: Dictionary, district_style: String, building_id: int) -> String:
	var t: String = district_style if is_theme(district_style) else city_theme
	if t == MIXED:
		t = _pick_from_mix(mix, building_id)
	if t == CLASSIC or t == "" or not is_theme(t):
		return ""
	if t == "mono":
		return "mono#" + (mono_colour if not mono_colour.is_empty() else mono_default()).trim_prefix("#")
	return t


static func _pick_from_mix(mix: Dictionary, building_id: int) -> String:
	var total: float = 0.0
	for k: Variant in mix.keys():
		total += maxf(0.0, float(mix[k]))
	if total <= 0.0:
		return CLASSIC
	var roll: float = float(absi(hash(building_id * 7919 + 13)) % 10000) / 10000.0 * total
	var ids: Array = mix.keys()
	ids.sort()
	for k: Variant in ids:
		roll -= maxf(0.0, float(mix[k]))
		if roll <= 0.0:
			return str(k)
	return str(ids[ids.size() - 1])
