class_name OwnerBuildingTable
extends RefCounted
## Which owner building model a plot gets, how it is fitted into the plot, and which detail level it is drawn at.
## The models come from the folders (ModelCatalogue): a new model is new files, not new code or a new line in a list.
## Settings come from data/owner_buildings.json.

const PATH: String = "res://data/owner_buildings.json"

static var _data: Dictionary = {}
static var _catalogue: Dictionary = {}
static var _rows: Array = []
static var _by_slot: Dictionary = {} # Vector4i(zone, density, tier, corner) -> rows, so thousands of models stay quick
static var _broken: Dictionary = {} # id -> true: its files are there but do not load
static var _city_seed: int = 0


static func data() -> Dictionary:
	if _data.is_empty():
		var f: FileAccess = FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_data = parsed as Dictionary
	return _data


## What the model folders hold: {"rows", "folders", "problems"}. Looked through once.
static func catalogue() -> Dictionary:
	if _catalogue.is_empty():
		_catalogue = ModelCatalogue.scan()
		for problem: String in _catalogue["problems"] as Array:
			push_warning("Building model left out: " + problem)
	return _catalogue


## Some approved models are samples for another feature, not finished zone
## buildings. Keep their paths in the catalogue so dedicated features can load
## them, but never spend a city's zone-model budget on them.
static func is_zone_model(id: String) -> bool:
	if id.begins_with("construction_") or id.begins_with("damaged_") or id.begins_with("night_") or id.ends_with("_growth") or id.contains("_growth_steps_") or id.contains("_pieces") or id.ends_with("_kit"):
		return false
	# Safar's 28 December late verdict explicitly replaced these versions.
	return id not in ["brick_cottage_v2", "bakery_and_cafe_v2", "small_office_v2", "warehouse_v2", "wheat_field_v2", "winery_v2"]


## The rows in use: every finished zone model, or a city's share when there are very many.
static func models() -> Array:
	if _rows.is_empty():
		var rows: Array = (catalogue()["rows"] as Array).filter(func(row: Dictionary) -> bool: return is_zone_model(str(row["id"])))
		var limit: int = int((data().get("catalogue", {}) as Dictionary).get("max_models_in_a_city", 90))
		var active: Dictionary = ModelCatalogue.active_ids(rows, limit, _city_seed)
		for row: Dictionary in rows:
			if active.has(row["id"]) and not _broken.has(row["id"]):
				_rows.append(row)
	return _rows


## Different cities get a different share of a very large catalogue. No difference while everything fits.
static func set_city_seed(seed_value: int) -> void:
	if seed_value != _city_seed:
		_city_seed = seed_value
		_forget()


## Puts another catalogue in place of the folders' one ({} goes back to the folders). For tests and tools.
static func use_catalogue(catalogue_in: Dictionary) -> void:
	_catalogue = catalogue_in
	_broken.clear()
	_forget()


## A model whose files do not load is never picked again; its plots get another one.
static func reject(id: String, why: String) -> void:
	_broken[id] = true
	push_warning("Building model left out: %s: %s" % [id, why])
	_forget()


static func _forget() -> void:
	_rows = []
	_by_slot.clear()


static func _slot_rows(zone: int, density: int, tier: int, corner: bool) -> Array:
	var key: Vector4i = Vector4i(zone, density, tier, int(corner))
	if not _by_slot.has(key):
		var out: Array = []
		for row: Dictionary in models():
			if bool(row.get("rare", false)) or bool(row["corner"]) != corner or not _has_int(row["zone"] as Array, zone):
				continue
			var d: Array = row["density"] as Array
			var t: Array = row["tier"] as Array
			if density >= int(d[0]) and density <= int(d[1]) and tier >= int(t[0]) and tier <= int(t[1]):
				out.append(row)
		_by_slot[key] = out
	return _by_slot[key] as Array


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
static func candidates(zone: int, density: int, tier: int, kind: String, corner: bool, height_m: float = -1.0, plot_tiles: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in _slot_rows(zone, density, tier, corner):
		var kinds: Array = row.get("kinds", []) as Array
		if not kinds.is_empty() and not kinds.has(kind):
			continue
		# Optional "height": [lowest, highest] in metres, so a 28 m tower is not picked for a 48 m plot and the other way round.
		if height_m >= 0.0 and row.has("height"):
			var hr: Array = row["height"] as Array
			if height_m < float(hr[0]) or height_m > float(hr[1]):
				continue
		# Optional "size": [smallest, largest] plot side in tiles the model is meant for.
		if plot_tiles > 0 and row.has("size"):
			var sr: Array = row["size"] as Array
			if plot_tiles < int(sr[0]) or plot_tiles > int(sr[1]):
				continue
		out.append(row)
	return out


## The model for a building, or "" when it keeps its old model. Same building, same answer, always.
static func pick(zone: int, density: int, tier: int, kind: String, corner: bool, building_id: int, salt: int = 0, height_m: float = -1.0, plot_tiles: int = 0) -> String:
	var rows: Array[Dictionary] = candidates(zone, density, tier, kind, corner, height_m, plot_tiles)
	if rows.is_empty() and plot_tiles > 0:
		rows = candidates(zone, density, tier, kind, corner, height_m)
	if rows.is_empty() and height_m >= 0.0:
		rows = candidates(zone, density, tier, kind, corner)
	if rows.is_empty() and corner:
		rows = candidates(zone, density, tier, kind, false, height_m, plot_tiles)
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


## Like pick, but the model is loaded: one whose files are broken is dropped and the plot gets another.
static func pick_loadable(zone: int, density: int, tier: int, kind: String, corner: bool, building_id: int, salt: int = 0, height_m: float = -1.0, plot_tiles: int = 0) -> String:
	while true:
		var id: String = pick(zone, density, tier, kind, corner, building_id, salt, height_m, plot_tiles)
		if id.is_empty():
			return id
		var pack: Dictionary = OwnerModels.street_building(id)
		var problem: String = "does not load (broken or empty GLB)" if pack.is_empty() else pack_problem(pack)
		if problem.is_empty():
			return id
		reject(id, problem)
	return ""


## "" when a loaded model can be used, else why not. The limits are far above any proper game model.
static func pack_problem(pack: Dictionary) -> String:
	var limits: Dictionary = data().get("catalogue", {}) as Dictionary
	if int(pack.get("near_tris", 0)) > int(limits.get("max_near_triangles", 60000)):
		return "the near file has %d triangles, too heavy to draw" % int(pack["near_tris"])
	if OwnerModels.triangle_count(pack["far"] as Mesh) > int(limits.get("max_far_triangles", 2000)):
		return "the far file has %d triangles; it has to be a simple box, it is drawn for every building" % OwnerModels.triangle_count(pack["far"] as Mesh)
	var size: Vector3 = pack["base_size"] as Vector3
	if minf(size.x, size.z) < 1.0 or size.y < 1.0 or maxf(size.x, size.z) > 200.0 or size.y > 500.0:
		return "it is %.1f x %.1f x %.1f m: export it in metres" % [size.x, size.y, size.z]
	return ""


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
