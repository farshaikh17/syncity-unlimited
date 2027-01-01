class_name ModelDefs
extends RefCounted
## Services, parks and power or water buildings that are drawn from an owner model. A definition in data/services.json or
## data/utilities.json with a "model" key (the id of a model in assets/models/owner/) is drawn from that model, not from
## the built-in shapes. An optional "menu" key puts it on a build menu (the id of a tab, such as "parks").
## tools/model_import/import_models.py writes these entries; docs/MODEL-IMPORT.md says how.

const KINDS: Array[String] = ["services", "utilities"]
## Entries written by the import script live in their own files, so the hand-written data files stay free of generated lines.
const IMPORTED_DIR: String = "res://data/imported/"

static var _by_def: Dictionary = {} # def id -> {"model", "menu", "name", "source"}
static var _loaded: bool = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	for kind: String in KINDS:
		var base: Dictionary = _read("res://data/%s.json" % kind)
		var merged: Dictionary = merge(base, kind)
		for id_v: Variant in merged.keys():
			var def: Variant = merged[id_v]
			if def is Dictionary and (def as Dictionary).has("model"):
				var d: Dictionary = def as Dictionary
				var models_arr: Array[String] = []
				if d.has("models") and d["models"] is Array:
					for m_v: Variant in d["models"] as Array:
						models_arr.append(str(m_v))
				elif not str(d.get("model", "")).is_empty():
					models_arr.append(str(d["model"]))
				_by_def[str(id_v)] = {
					"model": str(d["model"]),
					"models": models_arr,
					"menu": str(d.get("menu", "")),
					"name": str(d.get("name", id_v)),
					"folder": str(d.get("folder", "")),
					"unlock": str(d.get("unlock", id_v)),
					"open": bool(d.get("always_open", false)),
					"text": str(d.get("text", ""))
				}


static func _read(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


## The definitions of a data file ("services" or "utilities") plus the imported ones. A hand-written definition with the same id wins.
static func merge(base: Dictionary, kind: String) -> Dictionary:
	var out: Dictionary = base
	var extra: Dictionary = _read(IMPORTED_DIR + kind + ".json")
	for id_v: Variant in extra.keys():
		if not out.has(id_v) and extra[id_v] is Dictionary:
			out[id_v] = extra[id_v]
	return out


## The primary model id a definition is drawn from, or "" when it keeps its built-in shape.
static func model_of(def_id: String) -> String:
	_load()
	return str((_by_def.get(def_id, {}) as Dictionary).get("model", ""))


## All models (looks) a definition can be drawn from, or [model_of(def_id)] if only one.
static func models_of(def_id: String) -> Array[String]:
	_load()
	var info: Dictionary = _by_def.get(def_id, {}) as Dictionary
	if info.has("models") and info["models"] is Array:
		var list: Array[String] = []
		for m: Variant in info["models"] as Array:
			list.append(str(m))
		if not list.is_empty():
			return list
	var single: Array[String] = []
	var m: String = model_of(def_id)
	if not m.is_empty():
		single.append(m)
	return single


## Pick one of the looks for a building, based on position or variant index.
static func pick_model(def_id: String, variant: int) -> String:
	var list: Array[String] = models_of(def_id)
	if list.is_empty():
		return model_of(def_id)
	return list[posmod(variant, list.size())]


## The folder (under assets/models/owner/) of a model that is drawn for a definition, or "" when no definition uses it.
static func folder_of_model(model_id: String) -> String:
	_load()
	for info_v: Variant in _by_def.values():
		var info: Dictionary = info_v as Dictionary
		if str(info.get("model", "")) == model_id:
			return str(info["folder"])
		if info.has("models") and (info["models"] as Array).has(model_id):
			return str(info["folder"])
	return ""


## Definition ids that are drawn from a model, in file order.
static func ids() -> Array[String]:
	_load()
	var out: Array[String] = []
	for k: Variant in _by_def.keys():
		out.append(str(k))
	return out


## The cards for the build menus: {tab id: [item, ...]}. The same shape as the hand-written items in BottomToolbar.
static func menu_items() -> Dictionary:
	_load()
	var out: Dictionary = {}
	for id: String in ids():
		var info: Dictionary = _by_def[id] as Dictionary
		var tab: String = str(info["menu"])
		if tab.is_empty():
			continue
		if not out.has(tab):
			out[tab] = []
		(out[tab] as Array).append({"label": str(info["name"]), "service": id, "unlock": str(info["unlock"]), "text": str(info["text"])})
	return out


## True for a connected model that has no levels and no unlocking: it is on its build menu from the start.
static func is_always_open(id: String) -> bool:
	_load()
	return _by_def.has(id) and bool((_by_def[id] as Dictionary).get("open", false))


## The unlock key each model-drawn definition opens with (the id of the hand-written building it is priced like).
static func unlock_keys() -> Dictionary:
	_load()
	var out: Dictionary = {}
	for id: String in ids():
		out[id] = str((_by_def[id] as Dictionary)["unlock"])
	return out


## For tests: look at the data files again.
static func forget() -> void:
	_loaded = false
	_by_def.clear()
