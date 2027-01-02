class_name Freight
extends RefCounted
## Where trucks go. Factories supply the shops of the city and send the rest away: to a port, an airport, a trade depot or the road to
## a neighbour, whichever is nearest. When the factories make too little, the shops are supplied from there as well.

const MIN_ROUTES: int = 4
const MAX_ROUTES: int = 16
const FACTORIES_PER_ROUTE: int = 5
const MAX_IMPORT_ROUTES: int = 6
const SHOPS_COMPARED: int = 6
const PORTS: Array[String] = [
	"seaport", "airport", "trade_depot", "freight_station",
	"b16_rail_l3_grand_station", "sc104_automated_logistics_megaport", "sc105_deep_water_salvage_yard"
]


## The deliveries of a day: [{"src", "dst", "trucks", "kind": "freight"}]. Everything goes by building number, so it is the same every time.
static func plan(world: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cfg: Dictionary = world.tuning.get("traffic", {}) as Dictionary
	var per_job: float = float(cfg.get("trucks_per_job", 0.15))
	if per_job <= 0.0:
		return out
	var shops: Array[int] = []
	var shop_jobs: float = 0.0
	var factories: Array[int] = []
	var ids: Array = world.buildings.keys()
	ids.sort()
	for bid_v: Variant in ids:
		var b: Dictionary = world.buildings[bid_v] as Dictionary
		var cat: int = int(b["zone_cat"])
		if bool(b.get("abandoned", false)) or (cat != Zones.Category.COMMERCIAL and cat != Zones.Category.INDUSTRIAL):
			continue
		if cat == Zones.Category.COMMERCIAL:
			shops.append(int(bid_v))
			shop_jobs += float(b.get("jobs", 0))
		elif int(b.get("jobs", 0)) > 0:
			factories.append(int(bid_v))
	var gates: Array[Vector2i] = ways_out(world)
	var away: float = 0.0 if gates.is_empty() else (1.0 if shops.is_empty() else float(cfg.get("goods_sent_away", 0.35)))
	var stayed: float = 0.0
	var by_road: float = road_share(world)
	# A big city has hundreds of factories; every few of them stand for the group so the routes stay cheap to work out.
	var stride: int = _stride(factories.size(), clampi(factories.size() / FACTORIES_PER_ROUTE, MIN_ROUTES, MAX_ROUTES))
	for k: int in range(0, factories.size(), stride):
		var trucks: float = 0.0
		for g: int in range(k, mini(k + stride, factories.size())):
			trucks += float((world.buildings[factories[g]] as Dictionary)["jobs"]) * per_job
		var src: Vector2i = _road_of(world, factories[k])
		if src.x < 0:
			continue
		if not shops.is_empty():
			_add(out, src, _nearest(src, _some(world, shops, k)), trucks * (1.0 - away))
			stayed += trucks * (1.0 - away)
		if away > 0.0:
			_add(out, src, _nearest(src, gates), trucks * away * by_road)
	var missing: float = shop_jobs * float(cfg.get("trucks_per_shop_job", 0.05)) - stayed
	if missing > 0.0 and not gates.is_empty():
		var every: int = _stride(shops.size(), MAX_IMPORT_ROUTES)
		for k: int in range(0, shops.size(), every):
			var shop: Vector2i = _road_of(world, shops[k])
			_add(out, _nearest(shop, gates), shop, missing * by_road * float(mini(every, shops.size() - k)) / float(shops.size()))
	return out


## With a railway to a neighbour or active freight stations, freight trains take a share of what would go by truck.
static func road_share(world: SimWorld) -> float:
	for id_v: Variant in world.transit.lines_next_door(world):
		if str((world.transit.lines[id_v] as Dictionary)["mode"]) in ["train", "highspeed"]:
			return 0.5
	if world.services.count_built("freight_station") > 0 or world.services.count_built("b16_rail_l3_grand_station") > 0:
		return 0.7
	return 1.0


## Road tiles where goods leave the city: roads over the map edge, beside ports, airports, trade depots, and stations.
static func ways_out(world: SimWorld) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in world.neighbours.gate_tiles(world):
		out.append(Vector2i(i % world.width, i / world.width))
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if PORTS.has(str(s["def_id"])) or int(s.get("trade_capacity", 0)) > 0:
			var at: Vector2i = world.traffic.road_beside(world, s["origin"] as Vector2i, s["size"] as Vector2i)
			if at.x >= 0 and not out.has(at):
				out.append(at)
	for line_v: Variant in world.transit.lines.values():
		var line: Dictionary = line_v as Dictionary
		if str(line.get("mode", "")) in ["train", "highspeed"]:
			for stop_v: Variant in (line.get("stops", []) as Array):
				var stop: Vector2i = stop_v as Vector2i
				var road: Vector2i = world.traffic.road_beside(world, stop, Vector2i.ONE)
				if road.x >= 0 and not out.has(road):
					out.append(road)
	return out


## Returns what type of freight hub this road tile serves: "port", "airport", "station", "depot", or "border".
static func hub_kind(world: SimWorld, tile: Vector2i, table: Array = []) -> String:
	if table.is_empty():
		table = _hub_table(world)
	var w: int = world.width
	var h: int = world.height
	if tile.x == 0 or tile.y == 0 or tile.x == w - 1 or tile.y == h - 1:
		return "border"
	for entry_v: Variant in table:
		var entry: Dictionary = entry_v as Dictionary
		var def_id: String = str(entry["def_id"])
		var at: Vector2i = entry["at"] as Vector2i
		var o: Vector2i = entry["origin"] as Vector2i
		var sz: Vector2i = entry["size"] as Vector2i
		var beside: bool = tile.x >= o.x - 1 and tile.x <= o.x + sz.x and tile.y >= o.y - 1 and tile.y <= o.y + sz.y
		if at == tile or (beside and at.x < 0):
			if def_id == "airport":
				return "airport"
			elif def_id in ["seaport", "sc104_automated_logistics_megaport", "sc105_deep_water_salvage_yard"]:
				return "port"
			elif def_id in ["freight_station", "b16_rail_l3_grand_station"]:
				return "station"
			elif def_id == "trade_depot":
				return "depot"
			return "port"
	for line_v: Variant in world.transit.lines.values():
		var line: Dictionary = line_v as Dictionary
		if str(line.get("mode", "")) in ["train", "highspeed"]:
			for stop_v: Variant in (line.get("stops", []) as Array):
				var stop: Vector2i = stop_v as Vector2i
				if absi(stop.x - tile.x) + absi(stop.y - tile.y) <= 2:
					return "station"
	return ""


## Every service building with the road tile beside it, worked out once (road_beside is slow, and a month asks for it many times).
static func _hub_table(world: SimWorld) -> Array:
	var out: Array = []
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		out.append({"def_id": str(s.get("def_id", "")), "origin": s["origin"], "size": s["size"],
			"at": world.traffic.road_beside(world, s["origin"] as Vector2i, s["size"] as Vector2i)})
	return out


## A friendly name for the freight destination.
static func hub_name(world: SimWorld, tile: Vector2i) -> String:
	var kind: String = hub_kind(world, tile)
	match kind:
		"border":
			return "the road out of the city"
		"port":
			return "the seaport"
		"airport":
			return "the airport"
		"station":
			return "the freight rail station"
		"depot":
			return "the trade depot"
	return "a freight hub"


## Calculates monthly goods moved and money earned across all hubs: stations, port, airport, trade depot, and border.
static func monthly_report(world: SimWorld) -> Dictionary:
	var plan_routes: Array[Dictionary] = plan(world)
	var table: Array = _hub_table(world)
	var hub_trucks: Dictionary = {
		"station": 0.0,
		"port": 0.0,
		"airport": 0.0,
		"depot": 0.0,
		"border": 0.0,
		"internal": 0.0,
	}
	for route: Dictionary in plan_routes:
		var trucks: float = float(route.get("trucks", 0.0))
		var src: Vector2i = route.get("src", Vector2i(-1, -1)) as Vector2i
		var dst: Vector2i = route.get("dst", Vector2i(-1, -1)) as Vector2i
		var src_kind: String = hub_kind(world, src, table)
		var dst_kind: String = hub_kind(world, dst, table)
		if not dst_kind.is_empty():
			hub_trucks[dst_kind] = float(hub_trucks.get(dst_kind, 0.0)) + trucks
		elif not src_kind.is_empty():
			hub_trucks[src_kind] = float(hub_trucks.get(src_kind, 0.0)) + trucks
		else:
			hub_trucks["internal"] = float(hub_trucks.get("internal", 0.0)) + trucks

	var port_loads: float = float(hub_trucks["port"]) * 30.0
	var airport_loads: float = float(hub_trucks["airport"]) * 30.0
	var station_loads: float = float(hub_trucks["station"]) * 30.0
	var depot_loads: float = float(hub_trucks["depot"]) * 30.0
	var border_loads: float = float(hub_trucks["border"]) * 30.0

	var by_road: float = road_share(world)
	if by_road < 1.0:
		var shifted_ratio: float = (1.0 - by_road) / by_road
		var rail_bonus_loads: float = (border_loads + station_loads) * shifted_ratio
		station_loads += rail_bonus_loads

	# Per load, a tenth of what it was: a trade depot in an 18,000-person town earned $278,000 a month (taxes were $58,000),
	# so every grown sample city ended its first year millions richer and no budget choice mattered.
	var port_income: int = roundi(port_loads * 4.0)
	var airport_income: int = roundi(airport_loads * 6.0)
	var station_income: int = roundi(station_loads * 3.0)
	var depot_income: int = roundi(depot_loads * 2.0)
	var total_income: int = port_income + airport_income + station_income + depot_income

	var total_goods: float = (port_loads + airport_loads + station_loads + depot_loads + border_loads) * 25.0

	return {
		"total_goods": total_goods,
		"moved_total": total_goods,
		"goods_port": port_loads * 25.0,
		"goods_airport": airport_loads * 25.0,
		"goods_station": station_loads * 25.0,
		"total_income": total_income,
		"port_income": port_income,
		"airport_income": airport_income,
		"station_income": station_income,
		"depot_income": depot_income,
		"port_loads": port_loads,
		"airport_loads": airport_loads,
		"station_loads": station_loads,
		"depot_loads": depot_loads,
		"border_loads": border_loads,
		"trucks_daily": hub_trucks,
	}


## Total monthly earnings from stations, port, and airport moving goods.
static func monthly_income(world: SimWorld) -> int:
	var rep: Dictionary = monthly_report(world)
	return int(rep.get("total_income", 0))


static func _stride(count: int, routes: int) -> int:
	return maxi(1, ceili(float(count) / float(routes)))


static func _road_of(world: SimWorld, bid: int) -> Vector2i:
	return world.traffic.building_road_tile(world.buildings[bid] as Dictionary, world)


static func _some(world: SimWorld, shops: Array[int], k: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for j: int in range(mini(SHOPS_COMPARED, shops.size())):
		var at: Vector2i = _road_of(world, shops[(k * 3 + j) % shops.size()])
		if at.x >= 0:
			out.append(at)
	return out


static func _nearest(from: Vector2i, places: Array[Vector2i]) -> Vector2i:
	var best: Vector2i = places[0] if not places.is_empty() else from
	for p: Vector2i in places:
		if absi(p.x - from.x) + absi(p.y - from.y) < absi(best.x - from.x) + absi(best.y - from.y):
			best = p
	return best


static func _add(out: Array[Dictionary], src: Vector2i, dst: Vector2i, trucks: float) -> void:
	if src != dst and trucks > 0.0:
		out.append({"src": src, "dst": dst, "trucks": trucks, "kind": "freight"})
