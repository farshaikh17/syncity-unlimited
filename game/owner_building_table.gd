class_name OwnerBuildingTable
extends RefCounted
## Which owner building model a plot gets, how it is fitted into the plot, and which detail level it is drawn at.
## All of it reads data/owner_buildings.json, so new kinds of building are new rows, not new code.

const PATH: String = "res://data/owner_buildings.json"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f: FileAccess = FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_data = parsed as Dictionary
	return _data


static func models() -> Array:
	return data().get("models", []) as Array


static func lod() -> Dictionary:
	return data().get("lod", {}) as Dictionary


static func fit_cfg() -> Dictionary:
	return data().get("fit", {}) as Dictionary


## True when this city look uses the brick buildings (other looks keep their own models).
static func theme_allowed(theme: String) -> bool:
	return (data().get("themes", []) as Array).has(theme)


## JSON numbers are floats, so Array.has(1) would say no.
static func _has_int(arr: Array, v: int) -> bool:
	for x: Variant in arr:
		if int(x) == v:
			return true
	return false


## The ids of all rows that fit this building, before any dice are rolled. Tests use it to check wealth and density are independent.
static func candidates(zone: int, density: int, tier: int, kind: String, corner: bool, height_m: float = -1.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row_v: Variant in models():
		var row: Dictionary = row_v as Dictionary
		if bool(row.get("rare", false)) or bool(row.get("corner", false)) != corner:
			continue
		if not _has_int(row.get("zone", []) as Array, zone):
			continue
		var d: Array = row.get("density", [1, 3]) as Array
		var t: Array = row.get("tier", [1, 3]) as Array
		if density < int(d[0]) or density > int(d[1]) or tier < int(t[0]) or tier > int(t[1]):
			continue
		var kinds: Array = row.get("kinds", []) as Array
		if not kinds.is_empty() and not kinds.has(kind):
			continue
		# Optional "height": [lowest, highest] in metres, so a 28 m tower is not picked for a 48 m plot and the other way round.
		if height_m >= 0.0 and row.has("height"):
			var hr: Array = row["height"] as Array
			if height_m < float(hr[0]) or height_m > float(hr[1]):
				continue
		out.append(row)
	return out


## The model for a building, or "" when it keeps its old model. Same building, same answer, always.
static func pick(zone: int, density: int, tier: int, kind: String, corner: bool, building_id: int, salt: int = 0, height_m: float = -1.0) -> String:
	var rows: Array[Dictionary] = candidates(zone, density, tier, kind, corner, height_m)
	if rows.is_empty() and height_m >= 0.0:
		rows = candidates(zone, density, tier, kind, corner)
	if rows.is_empty() and corner:
		rows = candidates(zone, density, tier, kind, false, height_m)
	if rows.is_empty():
		return ""
	var total: float = 0.0
	for r: Dictionary in rows:
		total += float(r.get("weight", 1))
	var roll: float = fposmod(float(building_id * 7919 + salt * 104729) * 0.61803398875, 1.0) * total
	for r: Dictionary in rows:
		roll -= float(r.get("weight", 1))
		if roll <= 0.0:
			return str(r["id"])
	return str(rows[rows.size() - 1]["id"])


## How many buildings stand side by side on a plot of this width (metres). Dense towers take the whole plot.
static func slots_for(width_m: float, density: int, kind: String) -> int:
	if density >= 3 or kind == "offices" or kind == "flats":
		return 1
	return maxi(1, int(floor(width_m / float(fit_cfg().get("slot_m", 8.0)) + 0.15)))


## Fits a model of base_size (its far box) into a slot of slot_w x plot_d metres. Returns the uniform scale, the height scale, and the
## footprint in metres. The footprint is never bigger than the slot, so neighbours cannot overlap and nothing leaves its plot.
static func fit(slot_w: float, plot_d: float, base: Vector3, target_height: float) -> Dictionary:
	var cfg: Dictionary = fit_cfg()
	var s: float = minf(slot_w * float(cfg.get("width_fill", 0.96)) / maxf(0.1, base.x), plot_d * float(cfg.get("depth_fill", 0.92)) / maxf(0.1, base.z))
	s = clampf(s, 0.0, float(cfg.get("max_scale", 1.6)))
	var stretch: float = clampf(target_height / maxf(0.1, base.y * s), float(cfg.get("min_height_stretch", 0.85)), float(cfg.get("max_height_stretch", 1.3)))
	return {"scale": s, "height_scale": s * stretch, "footprint": Vector2(base.x * s, base.z * s), "fits": s >= float(cfg.get("min_scale", 0.6))}


## Detail level at a distance, ignoring budgets: "near", "mid" or "far".
static func tier_for_distance(d: float, quality_factor: float = 1.0) -> String:
	var l: Dictionary = lod()
	if d < float(l.get("near_m", 48.0)) * quality_factor:
		return "near"
	if d < float(l.get("mid_m", 120.0)) * quality_factor:
		return "mid"
	return "far"
