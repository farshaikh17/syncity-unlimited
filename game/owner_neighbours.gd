class_name OwnerNeighbours
extends RefCounted
## Chooses the building model of each plot with its neighbours in mind, so a street does not repeat itself.
## Rules (the ones of sim/building_picker.gd, applied to the real model catalogue):
##  - the same model is not used twice within four plots, when the kind of building has any other model to choose;
##  - two buildings side by side do not get the same colour;
##  - the building's own wealth, density and kind still decide which models are allowed (OwnerBuildingTable).
## The choice is written into the building (`owner_model`), so it is saved with the city and the same building keeps its
## model after loading. Buildings are given a model in the order of their numbers, each looking at those already chosen.

const KEY: String = "owner_model"
const PLOTS_APART: int = 4
const CELL: int = 16
const MIN_PLOT_TILES: int = 3

var _world: SimWorld
var _cells: Dictionary = {} # Vector2i cell -> Array[int] building ids that have a model
var _in_cells: Dictionary = {} # building id -> true
var _prepared: bool = false
## Counted for the report of tools/repeat_report.gd
var relaxed: int = 0 # choices where no free model was left and a near repeat was allowed


func setup(world: SimWorld) -> void:
	_world = world
	_cells.clear()
	_in_cells.clear()
	_prepared = false


## Gives every building that has no model yet one, in the order of the building numbers. Done once after a city is opened, so that a
## city saved before this rule is dressed the same way every time it is loaded.
func prepare(corner_of: Callable) -> void:
	if _prepared or _world == null:
		return
	_prepared = true
	var ids: Array = _world.buildings.keys()
	ids.sort()
	for id_v: Variant in ids:
		var b: Dictionary = _world.buildings[id_v] as Dictionary
		if _wants_model(b):
			model_for(b, bool(corner_of.call(b)))


static func _wants_model(b: Dictionary) -> bool:
	if bool(b.get("abandoned", false)) or not OwnerBuildingTable.theme_allowed(str(b.get("theme", ""))):
		return false
	var zone_cat: int = int(b.get("zone_cat", 0))
	return zone_cat == Zones.Category.RESIDENTIAL or zone_cat == Zones.Category.COMMERCIAL or zone_cat == Zones.Category.INDUSTRIAL


## The model of a building: the one it already has when that still suits it, else a new one away from its neighbours. "" when the
## building keeps its old generated look.
func model_for(b: Dictionary, corner: bool) -> String:
	var zone_cat: int = int(b.get("zone_cat", 0))
	var density: int = int(b.get("density", 1))
	var tier: int = int(b.get("tier", 1))
	var kind: String = str(b.get("kind", ""))
	var have: String = str(b.get(KEY, ""))
	if not have.is_empty() and OwnerBuildingTable.still_suits(have, zone_cat, density, tier, kind) and not OwnerBuildingTable.is_broken(have):
		_register(b)
		return have
	var near: Dictionary = _around(b)
	var refuse: Callable = func(id: String) -> bool:
		var pack: Dictionary = OwnerModels.building_info(id)
		if pack.is_empty() or not OwnerBuildingTable.pack_problem(pack).is_empty():
			OwnerBuildingTable.reject(id, "does not load or is too heavy")
			return true
		return false
	var dislike: Callable = func(id: String) -> bool:
		var colour: Color = OwnerModels.model_colour(id)
		for c: Color in near["side_by_side"] as Array:
			if OwnerModels.similar_colour(colour, c):
				return true
		return false
	var avoid: Dictionary = near["models"] as Dictionary
	var id: String = OwnerBuildingTable.pick_away(zone_cat, density, tier, kind, corner, int(b.get("id", 0)), avoid, refuse, dislike, 0, float(b.get("height_m", -1.0)), _plot_tiles(b))
	if id.is_empty():
		return ""
	if avoid.has(id):
		relaxed += 1
	b[KEY] = id
	_register(b)
	return id


## Models (and colours) of the buildings around one: {"models": {id: true} within four plots, "side_by_side": [colours of those touching]}.
func _around(b: Dictionary) -> Dictionary:
	var models: Dictionary = {}
	var touching: Array[Color] = []
	var me: Rect2i = _rect(b)
	var reach: int = PLOTS_APART * maxi(MIN_PLOT_TILES, _plot_tiles(b))
	var centre: Vector2 = Vector2(me.position) + Vector2(me.size) * 0.5
	var c0: Vector2i = Vector2i(floori((centre.x - reach) / CELL), floori((centre.y - reach) / CELL))
	var c1: Vector2i = Vector2i(floori((centre.x + reach) / CELL), floori((centre.y + reach) / CELL))
	var my_id: int = int(b.get("id", -1))
	for cy: int in range(c0.y, c1.y + 1):
		for cx: int in range(c0.x, c1.x + 1):
			var list: Array = _cells.get(Vector2i(cx, cy), []) as Array
			for other_id_v: Variant in list:
				var other_id: int = int(other_id_v)
				if other_id == my_id or not _world.buildings.has(other_id):
					continue
				var o: Dictionary = _world.buildings[other_id] as Dictionary
				var model: String = str(o.get(KEY, ""))
				if model.is_empty():
					continue
				var rect: Rect2i = _rect(o)
				var oc: Vector2 = Vector2(rect.position) + Vector2(rect.size) * 0.5
				var gap: float = maxf(absf(oc.x - centre.x) - float(rect.size.x + me.size.x) * 0.5, absf(oc.y - centre.y) - float(rect.size.y + me.size.y) * 0.5)
				# "Four plots": four plot widths of the bigger of the two.
				var limit: float = float(PLOTS_APART * maxi(MIN_PLOT_TILES, maxi(_plot_tiles(o), _plot_tiles(b))))
				if maxf(absf(oc.x - centre.x), absf(oc.y - centre.y)) <= limit:
					models[model] = true
				if gap <= 2.0:
					touching.append(OwnerModels.model_colour(model))
	return {"models": models, "side_by_side": touching}


func _register(b: Dictionary) -> void:
	var id: int = int(b.get("id", -1))
	if _in_cells.has(id):
		return
	_in_cells[id] = true
	var r: Rect2i = _rect(b)
	var cell: Vector2i = Vector2i(floori(float(r.position.x + r.size.x / 2) / CELL), floori(float(r.position.y + r.size.y / 2) / CELL))
	if not _cells.has(cell):
		_cells[cell] = []
	(_cells[cell] as Array).append(id)


static func _rect(b: Dictionary) -> Rect2i:
	return Rect2i(b.get("origin", Vector2i.ZERO) as Vector2i, b.get("size", Vector2i.ONE) as Vector2i)


static func _plot_tiles(b: Dictionary) -> int:
	var sz: Vector2i = b.get("size", Vector2i.ZERO) as Vector2i
	return mini(sz.x, sz.y)
