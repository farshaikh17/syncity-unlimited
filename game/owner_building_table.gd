class_name OwnerBuildingTable
extends RefCounted
## Which owner building model a plot gets, how it is fitted into the plot, and which detail level it is drawn at.
## The models come from the folders (ModelCatalogue): a new model is new files, not new code or a new line in a list.
## Settings come from data/owner_buildings.json.

## A corner plot with fewer corner models than this also takes ordinary ones, so the corners of a crossing are not all alike.
const CORNER_POOL: int = 12
const PATH: String = "res://data/owner_buildings.json"

static var _data: Dictionary = {}
static var _catalogue: Dictionary = {}
static var _rows: Array = []
static var _by_id: Dictionary = {} # model id -> its rows
static var _by_slot: Dictionary = {} # Vector4i(zone, density, tier, corner) -> rows, so thousands of models stay quick
static var _broken: Dictionary = {} # id -> true: its files are there but do not load
static var _city_seed: int = 0
static var _asked: Array = [] # [zone, density, tier, kind] of every building definition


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


## The rows in use: every model, or a city's share of them when there are very many.
static func models() -> Array:
	if _rows.is_empty():
		var rows: Array = catalogue()["rows"] as Array
		var limit: int = int((data().get("catalogue", {}) as Dictionary).get("max_models_in_a_city", 0))
		var required: Array = (data().get("catalogue", {}) as Dictionary).get("required_models", []) as Array
		var active: Dictionary = ModelCatalogue.active_ids(rows, limit, _city_seed, required)
		for row: Dictionary in rows:
			if active.has(row["id"]) and not _broken.has(row["id"]):
				_rows.append(_reachable(row))
	return _rows


## A model made for a kind of plot that no building definition asks for (say, a farm of the highest wealth) would never be seen.
## Its wealth, and failing that its density, is widened until at least one building can use it.
static func _reachable(row: Dictionary) -> Dictionary:
	if _asked.is_empty():
		var zones: Dictionary = {"residential": 1, "commercial": 2, "industrial": 3}
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/buildings.json"))
		if parsed is Array:
			for def: Dictionary in parsed as Array:
				_asked.append([int(zones.get(def.get("zone", ""), 0)), int(def.get("density", 1)), int(def.get("tier", 1)), str(def.get("kind", ""))])
	var out: Dictionary = row.duplicate()
	for widen: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 2)]:
		var d: Array = [int((row["density"] as Array)[0]) - widen.x, int((row["density"] as Array)[1]) + widen.x]
		var t: Array = [int((row["tier"] as Array)[0]) - widen.y, int((row["tier"] as Array)[1]) + widen.y]
		var kinds: Array = row.get("kinds", []) as Array
		for q: Array in _asked:
			if _has_int(row["zone"] as Array, q[0]) and q[1] >= d[0] and q[1] <= d[1] and q[2] >= t[0] and q[2] <= t[1] and (kinds.is_empty() or kinds.has(q[3])):
				out["density"] = d
				out["tier"] = t
				return out
	return out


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
	_by_id.clear()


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


static func is_broken(id: String) -> bool:
	return _broken.has(id)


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


## The rows a building may choose from, widening step by step the same way pick does when nothing fits (plot size, height, corner).
static func _rows_for(zone: int, density: int, tier: int, kind: String, corner: bool, height_m: float, plot_tiles: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = candidates(zone, density, tier, kind, corner, height_m, plot_tiles)
	if rows.is_empty() and plot_tiles > 0:
		rows = candidates(zone, density, tier, kind, corner, height_m)
	if rows.is_empty() and height_m >= 0.0:
		rows = candidates(zone, density, tier, kind, corner)
	if rows.is_empty() and corner:
		rows = candidates(zone, density, tier, kind, false, height_m, plot_tiles)
	return rows


## How many different models a building of this kind can choose from (what the neighbour rule has to work with).
static func choice_count(zone: int, density: int, tier: int, kind: String, corner: bool = false, height_m: float = -1.0, plot_tiles: int = 0) -> int:
	return _rows_for(zone, density, tier, kind, corner, height_m, plot_tiles).size()


## True when a model this building already has still suits it (right zone, density, wealth and kind). Height and plot size are not
## asked again: a building keeps its model when it grows a little.
static func still_suits(id: String, zone: int, density: int, tier: int, kind: String) -> bool:
	if _by_id.is_empty():
		for row: Dictionary in models():
			if not _by_id.has(row["id"]):
				_by_id[row["id"]] = []
			(_by_id[row["id"]] as Array).append(row)
	for row_v: Variant in _by_id.get(id, []) as Array:
		var row: Dictionary = row_v as Dictionary
		var d: Array = row["density"] as Array
		var t: Array = row["tier"] as Array
		var kinds: Array = row.get("kinds", []) as Array
		if _has_int(row["zone"] as Array, zone) and density >= int(d[0]) and density <= int(d[1]) and tier >= int(t[0]) and tier <= int(t[1]) and (kinds.is_empty() or kinds.has(kind)):
			return true
	return false


## Like pick, but a model in `avoid` (a dictionary of ids) is left alone when there is any other choice. `refuse` (called with an id, true to
## refuse it) is for models that cannot be used at all (files that do not load). `dislike` is for models that would look like the next door
## (the same colour): left alone while any other model is free, but better than a repeat. Same building and surroundings, same answer.
static func pick_away(zone: int, density: int, tier: int, kind: String, corner: bool, building_id: int, avoid: Dictionary, refuse: Callable, dislike: Callable, salt: int = 0, height_m: float = -1.0, plot_tiles: int = 0) -> String:
	var rows: Array[Dictionary] = _rows_for(zone, density, tier, kind, corner, height_m, plot_tiles)
	if corner and rows.size() < CORNER_POOL:
		# Only a few models are made for corners; the four corners of one crossing are all within four plots, so ordinary models join them.
		for extra: Dictionary in _rows_for(zone, density, tier, kind, false, height_m, plot_tiles):
			if not rows.has(extra):
				rows.append(extra)
	if rows.is_empty():
		return ""
	var total: float = 0.0
	for r: Dictionary in rows:
		total += float(r.get("weight", 1))
	var seen: Dictionary = {}
	for attempt: int in range(48):
		var roll: float = fposmod(float(building_id * 7919 + (salt + attempt * 31) * 104729) * 0.61803398875, 1.0) * total
		var chosen: String = str(rows[rows.size() - 1]["id"])
		for r: Dictionary in rows:
			roll -= float(r.get("weight", 1))
			if roll <= 0.0:
				chosen = str(r["id"])
				break
		if seen.has(chosen):
			continue
		seen[chosen] = true
		if not avoid.has(chosen) and not refuse.call(chosen) and not dislike.call(chosen):
			return chosen
	# The rolls did not land on a free model: walk the list from a place that depends on the building, so every model gets its turn.
	var start: int = absi(building_id * 31 + salt) % rows.size()
	var ok: Array[String] = []
	for i: int in range(rows.size()):
		var id: String = str(rows[(start + i) % rows.size()]["id"])
		if not ok.has(id) and not refuse.call(id):
			ok.append(id)
	for id: String in ok:
		if not avoid.has(id) and not dislike.call(id):
			return id
	for id: String in ok:
		if not avoid.has(id):
			return id
	for id: String in ok:
		if not dislike.call(id):
			return id
	return ok[0] if not ok.is_empty() else ""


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
		var pack: Dictionary = OwnerModels.building_info(id)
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
	var far_tris: int = int(pack["far_tris"]) if pack.has("far_tris") else OwnerModels.triangle_count(pack["far"] as Mesh)
	if far_tris > int(limits.get("max_far_triangles", 2000)):
		return "the far file has %d triangles; it has to be a simple box, it is drawn for every building" % far_tris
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
