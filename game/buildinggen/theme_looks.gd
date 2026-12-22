class_name ThemeLooks
extends RefCounted
## Building shapes for the city themes. A shape is chosen from the building's kind (home, shop, office, tall block) and its
## variant number, so one city shows many different buildings. Returns false when a theme has no shape for the style, and the
## classic builders then draw it in the theme's colours.

const HOME_LOW: Array[String] = ["bungalow", "suburban"]
const HOME_MID: Array[String] = ["row_house"]
const SHOP: Array[String] = ["main_street_shop", "convenience_store"]
const OFFICE: Array[String] = ["office_1930s", "office_glass"]


## What kind of building a classic style stands for: "low", "mid", "tall", "shop", "kiosk", "office" or "" (not themed).
static func role(base: String, floors: int) -> String:
	if HOME_LOW.has(base):
		return "low"
	if base == "row_house":
		return "mid"
	if base == "walkup":
		return "mid" if floors <= 6 else "tall"
	if base == "condo_tower":
		return "tall"
	if base == "main_street_shop":
		return "shop"
	if base == "convenience_store":
		return "kiosk"
	if OFFICE.has(base):
		return "office"
	if base == "industrial":
		return "factory"
	if base == "heavy_works":
		return "works"
	return ""


static func build(theme: String, base: String, sts: Array[SurfaceTool], lw: float, ld: float, floors: int, tier: int, variant: int, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> bool:
	var r: String = role(base, floors)
	if r.is_empty():
		return false
	var t: String = CityThemes.base_of(theme)
	if t == "mono":
		return false
	if r == "factory" or r == "works":
		var fctx: Dictionary = {"theme": t, "role": r, "lw": lw, "ld": ld, "floors": floors, "tier": tier, "variant": variant, "rng": rng, "seed": seed_f, "ab": abandoned}
		return ThemeIndustry.build(sts, fctx)
	var ctx: Dictionary = {"theme": t, "role": r, "lw": lw, "ld": ld, "floors": floors, "tier": tier, "variant": variant, "rng": rng, "seed": seed_f, "ab": abandoned}
	match t:
		"indian":
			return ThemeIndian.build(sts, ctx)
		"american":
			return ThemeAmerican.build(sts, ctx)
		"european":
			return ThemeEuropean.build(sts, ctx)
		"glass":
			return ThemeGlass.build(sts, ctx)
		"future":
			return ThemeFuture.build(sts, ctx)
	return false


## A colour from the theme's palette, greyed when the building is abandoned.
static func col(ctx: Dictionary, group: String, fallback: Color = Color(0.7, 0.7, 0.7)) -> Color:
	var c: Color = CityThemes.pick(str(ctx["theme"]), group, ctx["rng"] as RandomNumberGenerator, fallback)
	if bool(ctx["ab"]):
		c = c.lerp(Color(0.28, 0.27, 0.25), 0.52)
	return c
