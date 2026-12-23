class_name Parking
extends RefCounted
## Where the cars stand, when the Parking switch is on. Every shop, office and factory has some room on its own plot; dense ones
## never have enough. The rest must be found nearby: car parks, garages and parking lanes. Good public transport needs less.

const CARS_PER_JOB: float = 0.5
const OWN_PER_TILE: float = 6.0 # spaces a business fits on each tile of its plot
const LANE_SPACES: float = 8.0 # on a road tile with parking down the middle or under a flyover
const WITH_TRANSIT: float = 0.5 # share still needing a space where a stop is close
const AREA: int = 12 # tiles; a driver looks in this square and the eight around it
const STOP_AREA: int = 4
const LOST: float = 0.15 # share of their taxes businesses lose with no parking at all

var need: float = 0.0 # spaces wanted beyond the businesses' own, over the whole city
var missing: float = 0.0
var short_areas: Dictionary = {} # Vector2i area -> true
var _share: float = 0.0


func clear() -> void:
	need = 0.0
	missing = 0.0
	_share = 0.0
	short_areas.clear()


## What shops and factories still earn.
func earnings() -> float:
	return 1.0 - LOST * _share


func short_at(tile: Vector2i) -> bool:
	return short_areas.has(tile / AREA)


func step(world: SimWorld) -> void:
	clear()
	if not world.options.parking:
		return
	var near_stop: Dictionary = {}
	for line_v: Variant in world.transit.lines.values():
		var line: Dictionary = line_v as Dictionary
		if bool(line.get("broken", false)):
			continue
		for stop_v: Variant in line["stops"] as Array:
			var at: Vector2i = (stop_v as Vector2i) / STOP_AREA
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					near_stop[at + Vector2i(dx, dy)] = true
	var wanted: Dictionary = {} # area -> spaces
	var all_wanted: float = 0.0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var cat: int = int(b["zone_cat"])
		if bool(b.get("abandoned", false)) or (cat != Zones.Category.COMMERCIAL and cat != Zones.Category.INDUSTRIAL):
			continue
		var origin: Vector2i = b["origin"] as Vector2i
		var cars: float = float(b.get("jobs", 0)) * CARS_PER_JOB
		if near_stop.has(origin / STOP_AREA):
			cars *= WITH_TRANSIT
		all_wanted += cars
		var size: Vector2i = b["size"] as Vector2i
		var over: float = cars - float(size.x * size.y) * OWN_PER_TILE
		if over > 0.0:
			wanted[origin / AREA] = float(wanted.get(origin / AREA, 0.0)) + over
	for area_v: Variant in wanted:
		need += float(wanted[area_v])
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if not s.has("broken") and not s.has("unfinished"):
			_offer(wanted, (s["origin"] as Vector2i) / AREA, float(world.services.get_def(str(s["def_id"])).get("parking_spaces", 0.0)))
	for tile_v: Variant in world.road_graph.extras.middle:
		if str(world.road_graph.extras.middle[tile_v]) == "parking":
			_offer(wanted, (tile_v as Vector2i) / AREA, LANE_SPACES)
	for area_v: Variant in wanted:
		var left: float = float(wanted[area_v])
		if left > 0.5:
			missing += left
			short_areas[area_v] = true
	_share = missing / all_wanted if all_wanted > 0.0 else 0.0


## Shares some spaces out among the areas round about, where they are wanted most.
static func _offer(wanted: Dictionary, from: Vector2i, spaces: float) -> void:
	if spaces <= 0.0:
		return
	var total: float = 0.0
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			total += float(wanted.get(from + Vector2i(dx, dy), 0.0))
	if total <= 0.0:
		return
	var given: float = minf(1.0, spaces / total)
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var at: Vector2i = from + Vector2i(dx, dy)
			if wanted.has(at):
				wanted[at] = float(wanted[at]) * (1.0 - given)
