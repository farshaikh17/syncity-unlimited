class_name RegionPacks
extends RefCounted
## Three hand-made regions of six cities each (data/region_pack_*.json): roads, zones, landmarks and trade between them.
## The main menu offers them as ready-planned cities (ui/main_menu.gd, _pack_card). build_city() lays one city's roads and zones into a world.
## Landmarks are listed in the data but not placed: the game has no matching buildings for them yet.

const IDS: Array[String] = ["coast", "mountains", "desert_delta"]
const CATEGORY: Dictionary = {"residential": 0, "commercial": 1, "industrial": 2}
const DENSITY: Dictionary = {"low": 1, "medium": 2, "high": 3}


static func load_pack(id: String) -> Dictionary:
	var file: FileAccess = FileAccess.open("res://data/region_pack_%s.json" % id, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


static func city(pack: Dictionary, city_id: String) -> Dictionary:
	for c_v: Variant in pack.get("cities", []) as Array:
		if str((c_v as Dictionary).get("id", "")) == city_id:
			return c_v as Dictionary
	return {}


static func zone_type(zone: Dictionary) -> int:
	return int(CATEGORY[str(zone["zone_type"])]) * 3 + int(DENSITY[str(zone["density"])])


static func rect_of(zone: Dictionary) -> Rect2i:
	var r: Array = zone["rect"] as Array
	return Rect2i(int(r[0]), int(r[1]), int(r[2]) - int(r[0]) + 1, int(r[3]) - int(r[1]) + 1)


## A 256 by 256 flat world with one city of a pack laid out: its roads and zones, ordinary money and the normal unlocks.
static func new_world(pack: Dictionary, city_id: String) -> SimWorld:
	var world: SimWorld = SimWorld.new(1, 256, 256)
	world.terrain.heights.fill(12.0)
	var saved_funds: int = world.funds
	world.funds = 100000000
	world.cheats.unlimited_money = true
	world.milestones.unlock_all()
	build_city(world, pack, city_id)
	world.cheats.unlimited_money = false
	world.funds = saved_funds
	return world


## Lays the city's roads, then its zones. The world needs 256 by 256 tiles, money and everything unlocked.
## Returns how many roads and zones were placed, and how many the land refused.
static func build_city(world: SimWorld, pack: Dictionary, city_id: String) -> Dictionary:
	var out: Dictionary = {"roads": 0, "roads_refused": 0, "zones": 0, "zones_refused": 0, "left_empty": 0}
	var c: Dictionary = city(pack, city_id)
	for r_v: Variant in c.get("roads", []) as Array:
		var r: Dictionary = r_v as Dictionary
		var a: Array = r["start"] as Array
		var b: Array = r["end"] as Array
		var ok: bool = world.command_bus.place_road(Vector2i(int(a[0]), int(a[1])), Vector2i(int(b[0]), int(b[1])), str(r["type"]))
		out["roads" if ok else "roads_refused"] += 1
	for z_v: Variant in c.get("zones", []) as Array:
		var z: Dictionary = z_v as Dictionary
		if not CATEGORY.has(str(z["zone_type"])):
			# Parks, civic and farm ground are not zones in this game.
			out["left_empty"] += 1
			continue
		var ok: bool = world.command_bus.zone_area(rect_of(z), zone_type(z))
		out["zones" if ok else "zones_refused"] += 1
	return out
