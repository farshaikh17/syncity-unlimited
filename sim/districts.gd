class_name DistrictsSystem
extends RefCounted
## P5-3 Districts: paint areas, name them, and give each its own taxes, building style, density limit and policies.

signal districts_changed()

const MAX_DISTRICTS: int = 32
const KINDS: Array[String] = ["ordinary", "campus", "park", "industry"]
const STYLES: Array[String] = ["default", "classic", "modern", "green", "industrial", "indian", "american", "european", "east_asian", "middle_eastern", "latin_american", "african", "glass", "future", "mono"]
const PALETTE: Array[Color] = [
	Color(0.95, 0.45, 0.35), Color(0.35, 0.65, 0.95), Color(0.55, 0.85, 0.40), Color(0.95, 0.80, 0.30),
	Color(0.75, 0.50, 0.95), Color(0.30, 0.85, 0.80), Color(0.95, 0.60, 0.80), Color(0.70, 0.70, 0.70),
]
## Policies that apply to one district only. Monthly cost is per district.
const POLICIES: Dictionary = {
	"extra_patrols": {"name": "Extra patrols", "cost": 120, "text": "Less crime here"},
	"clean_air": {"name": "Clean air rules", "cost": 150, "text": "Less pollution here, a little less industry"},
	"park_ranger": {"name": "Parks and trees", "cost": 100, "text": "Land value rises here"},
	"night_life": {"name": "Night life", "cost": 90, "text": "More shopping demand, a little more crime"},
	"tax_holiday": {"name": "Tax holiday", "cost": 0, "text": "No taxes here, buildings grow faster"},
}

var width: int
var height: int
var layer: GridLayer
var districts: Dictionary = {} # int id -> {name, color(String html), tax_mod, style, max_density, policies Array}
var _next_id: int = 1
var active_kinds: Dictionary[int, String] = {}
var area_settings: Dictionary = {}


func _init(p_width: int = 256, p_height: int = 256) -> void:
	width = p_width
	height = p_height
	layer = GridLayer.new(width, height, GridLayer.DataType.BYTE, 0.0)


func _default_name(id: int) -> String:
	var picked: String = NamePools.pick("districts", id)
	return picked if not picked.is_empty() else "District %d" % id


func create(name: String) -> int:
	if districts.size() >= MAX_DISTRICTS:
		return -1
	var id: int = _next_id
	_next_id += 1
	var col: Color = PALETTE[(id - 1) % PALETTE.size()]
	districts[id] = {
		"name": name if not name.strip_edges().is_empty() else _default_name(id),
		"color": col.to_html(false),
		"tax_mod": 0.0,
		"style": "default",
		"kind": "ordinary",
		"max_density": 3,
		"policies": [],
	}
	districts_changed.emit()
	return id


func rename(id: int, name: String) -> bool:
	if not districts.has(id) or name.strip_edges().is_empty():
		return false
	var next_name: String = name.strip_edges().left(24)
	if str(districts[id]["name"]) != next_name:
		(districts[id] as Dictionary)["name"] = next_name
		districts_changed.emit()
	return true


func remove(id: int) -> void:
	if not districts.has(id):
		return
	var bytes: PackedByteArray = layer.raw_bytes()
	for i: int in range(bytes.size()):
		if bytes[i] == id:
			bytes[i] = 0
	active_kinds.erase(id)
	districts.erase(id)
	districts_changed.emit()


## Paints (or with id 0 clears) a rectangle. Returns the number of tiles that changed.
func paint(rect: Rect2i, id: int) -> int:
	if id != 0 and not districts.has(id):
		return 0
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, width, height))
	var n: int = 0
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			if int(layer.get_value(x, y)) != id:
				layer.set_value(x, y, float(id))
				n += 1
	if n > 0:
		districts_changed.emit()
	return n


func district_at(tile: Vector2i) -> int:
	if not layer.in_bounds(tile.x, tile.y):
		return 0
	return int(layer.get_value(tile.x, tile.y))


func set_kind(id: int, kind: String) -> bool:
	if not districts.has(id) or not KINDS.has(kind):
		return false
	var district: Dictionary = districts[id]
	if str(district.get("kind", "ordinary")) != kind:
		district["kind"] = kind
		active_kinds.erase(id)
		districts_changed.emit()
	return true


## Refresh once before the month's education, land and production calculations.
func update_areas(world: SimWorld) -> void:
	active_kinds.clear()
	area_settings = world.tuning.get("district_areas", {})
	if not districts.values().any(func(d: Dictionary) -> bool: return d.get("kind", "ordinary") != "ordinary"):
		return
	for service: Dictionary in world.services.service_buildings.values():
		if service.has("broken") or service.has("unfinished"):
			continue
		var id: int = district_at(service["origin"])
		var kind: String = str(districts.get(id, {}).get("kind", "ordinary"))
		var definition: String = str(service["def_id"])
		if kind == "campus" and definition in ["elementary_school", "high_school", "college", "university"]:
			active_kinds[id] = kind
		elif kind == "park" and (definition == "visitor_centre" or str(service["category"]) == "park" and not WalkPaths.KINDS.has(definition)):
			active_kinds[id] = kind
	var sources: Dictionary[int, bool] = {}
	var factories: Dictionary[int, bool] = {}
	for utility: Dictionary in world.utilities.utility_buildings.values():
		if utility.has("broken") or utility.has("unfinished"):
			continue
		var id: int = district_at(utility["origin"])
		if districts.get(id, {}).get("kind", "ordinary") != "industry":
			continue
		if utility["kind"] == "extractor":
			sources[id] = true
		elif utility["kind"] == "processor":
			factories[id] = true
	for id: int in sources:
		if factories.has(id):
			active_kinds[id] = "industry"


func area_bonus(id: int, kind: String, field: String) -> float:
	return float(area_settings.get(field, 0.0)) if active_kinds.get(id, "") == kind else 0.0


func park_attraction() -> float:
	return active_kinds.values().count("park") * float(area_settings.get("park_attraction", 0.0))


func area_description(id: int) -> String:
	match str(districts.get(id, {}).get("kind", "ordinary")):
		"campus":
			return "Education coverage is higher here." if active_kinds.has(id) else "Build a school, college or university inside to improve education."
		"park":
			return "This area raises land value and draws visitors." if active_kinds.has(id) else "Build a park or visitor centre inside to raise land value and draw visitors."
		"industry":
			return "Local extractors and processing plants can produce more." if active_kinds.has(id) else "Build an extractor and a processing plant inside to increase production."
	return "Ordinary district."


func set_style(id: int, style: String) -> bool:
	if not districts.has(id) or not STYLES.has(style):
		return false
	(districts[id] as Dictionary)["style"] = style
	districts_changed.emit()
	return true


func set_max_density(id: int, density: int) -> bool:
	if not districts.has(id) or density < 1 or density > 3:
		return false
	(districts[id] as Dictionary)["max_density"] = density
	districts_changed.emit()
	return true


## Extra tax in percentage points on top of the city rate; may be negative.
func set_tax_mod(id: int, pct: float) -> bool:
	if not districts.has(id):
		return false
	(districts[id] as Dictionary)["tax_mod"] = clampf(pct, -9.0, 9.0)
	districts_changed.emit()
	return true


func toggle_policy(id: int, policy_id: String) -> bool:
	if not districts.has(id) or not POLICIES.has(policy_id):
		return false
	var list: Array = (districts[id] as Dictionary)["policies"] as Array
	if list.has(policy_id):
		list.erase(policy_id)
	else:
		list.append(policy_id)
	districts_changed.emit()
	return true


func has_policy(id: int, policy_id: String) -> bool:
	return districts.has(id) and ((districts[id] as Dictionary)["policies"] as Array).has(policy_id)


## Density a lot at this tile may grow to.
func cap_density(tile: Vector2i, wanted: int) -> int:
	var id: int = district_at(tile)
	if id == 0 or not districts.has(id):
		return wanted
	return mini(wanted, int((districts[id] as Dictionary)["max_density"]))


func style_at(tile: Vector2i) -> String:
	var id: int = district_at(tile)
	return str((districts[id] as Dictionary)["style"]) if districts.has(id) else "default"


func tax_mod_at(tile: Vector2i) -> float:
	var id: int = district_at(tile)
	return float((districts[id] as Dictionary)["tax_mod"]) if districts.has(id) else 0.0


func tile_count(id: int) -> int:
	var n: int = 0
	var bytes: PackedByteArray = layer.raw_bytes()
	for i: int in range(bytes.size()):
		if bytes[i] == id:
			n += 1
	return n


## Centre of a district's tiles, for its name label on the map.
func label_tile(id: int) -> Vector2i:
	var sx: int = 0
	var sy: int = 0
	var n: int = 0
	var bytes: PackedByteArray = layer.raw_bytes()
	for y: int in range(height):
		for x: int in range(width):
			if bytes[y * width + x] == id:
				sx += x
				sy += y
				n += 1
	if n == 0:
		return Vector2i(-1, -1)
	return Vector2i(sx / n, sy / n)


func monthly_policy_cost() -> int:
	var total: int = 0
	for id_v: Variant in districts.keys():
		for p_v: Variant in ((districts[id_v] as Dictionary)["policies"] as Array):
			total += int((POLICIES.get(str(p_v), {}) as Dictionary).get("cost", 0))
	return total


## Monthly effects of district policies on the city layers. Cheap: only tiles inside districts with policies are touched.
func apply_policies(world: SimWorld) -> void:
	var active: Dictionary = {}
	for id_v: Variant in districts.keys():
		var list: Array = (districts[id_v] as Dictionary)["policies"] as Array
		if not list.is_empty():
			active[int(id_v)] = list
	if active.is_empty():
		return
	var bytes: PackedByteArray = layer.raw_bytes()
	for y: int in range(height):
		for x: int in range(width):
			var id: int = bytes[y * width + x]
			if id == 0 or not active.has(id):
				continue
			var list: Array = active[id] as Array
			if list.has("extra_patrols"):
				world.crime_layer.set_value(x, y, world.crime_layer.get_value(x, y) * 0.8)
			if list.has("clean_air"):
				world.pollution_air_layer.set_value(x, y, world.pollution_air_layer.get_value(x, y) * 0.75)
			if list.has("park_ranger"):
				world.land_value_layer.set_value(x, y, minf(255.0, world.land_value_layer.get_value(x, y) + 3.0))
			if list.has("night_life"):
				world.crime_layer.set_value(x, y, minf(255.0, world.crime_layer.get_value(x, y) + 2.0))
				world.desirability_c_layer.set_value(x, y, minf(255.0, world.desirability_c_layer.get_value(x, y) + 4.0))
			if list.has("tax_holiday"):
				world.desirability_r_layer.set_value(x, y, minf(255.0, world.desirability_r_layer.get_value(x, y) + 3.0))
				world.desirability_c_layer.set_value(x, y, minf(255.0, world.desirability_c_layer.get_value(x, y) + 3.0))
				world.desirability_i_layer.set_value(x, y, minf(255.0, world.desirability_i_layer.get_value(x, y) + 3.0))


func to_dict() -> Dictionary:
	return {"layer": layer.to_bytes(), "districts": districts.duplicate(true), "next_id": _next_id}


func from_dict(d: Dictionary) -> void:
	var bytes: Variant = d.get("layer")
	if bytes is PackedByteArray:
		layer.from_bytes(bytes as PackedByteArray)
	districts.clear()
	var src: Dictionary = d.get("districts", {}) as Dictionary
	for k: Variant in src.keys():
		var district: Dictionary = (src[k] as Dictionary).duplicate(true)
		var kind: String = str(district.get("kind", "ordinary"))
		district["kind"] = kind if KINDS.has(kind) else "ordinary"
		districts[int(k)] = district
	_next_id = int(d.get("next_id", districts.size() + 1))


## Building look a district asks for, or "" to use the normal one. Uses only styles the generator already has.
static func style_override(b: Dictionary) -> String:
	var s: String = str(b.get("district_style", "default"))
	if s == "default":
		return ""
	var cat: int = int(b.get("zone_cat", Zones.Category.RESIDENTIAL))
	var den: int = int(b.get("density", 1))
	var odd: bool = int(b.get("id", 1)) % 2 == 1
	match s:
		"classic":
			if cat == Zones.Category.RESIDENTIAL:
				return "row_house" if den <= 2 else "walkup"
			if cat == Zones.Category.COMMERCIAL:
				return "main_street_shop" if den <= 2 else "office_1930s"
		"modern":
			if cat == Zones.Category.RESIDENTIAL:
				return "suburban" if den <= 1 else "office_glass"
			if cat == Zones.Category.COMMERCIAL:
				return "office_glass"
		"green":
			if cat == Zones.Category.RESIDENTIAL:
				return "bungalow" if den <= 1 or odd else "suburban"
			if cat == Zones.Category.COMMERCIAL:
				return "convenience_store"
		"industrial":
			if cat == Zones.Category.COMMERCIAL:
				return "industrial"
	return ""
