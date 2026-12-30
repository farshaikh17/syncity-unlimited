class_name Freight
extends RefCounted
## Where trucks go. Factories supply the shops of the city and send the rest away: to a port, an airport, a trade depot or the road to
## a neighbour, whichever is nearest. When the factories make too little, the shops are supplied from there as well.

const MIN_ROUTES: int = 4
const MAX_ROUTES: int = 16
const FACTORIES_PER_ROUTE: int = 5
const MAX_IMPORT_ROUTES: int = 6
const SHOPS_COMPARED: int = 6
const PORTS: Array[String] = ["seaport", "airport", "trade_depot"]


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


## With a railway to a neighbour, freight trains take half of what would go in and out by truck.
static func road_share(world: SimWorld) -> float:
	for id_v: Variant in world.transit.lines_next_door(world):
		if str((world.transit.lines[id_v] as Dictionary)["mode"]) == "train":
			return 0.5
	return 1.0


## Road tiles where goods leave the city: roads over the map edge, and beside ports, airports and trade depots.
static func ways_out(world: SimWorld) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in world.neighbours.gate_tiles(world):
		out.append(Vector2i(i % world.width, i / world.width))
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		var def_id: String = str(s.get("def_id", ""))
		var ups: Array = s.get("upgrades", []) as Array
		var is_port: bool = PORTS.has(def_id) or (def_id == "passenger_station" and ups.has("freight_hub")) or (def_id == "ferry_terminal" and ups.has("harbour"))
		if is_port:
			var at: Vector2i = world.traffic.road_beside(world, s["origin"] as Vector2i, s["size"] as Vector2i)
			if at.x >= 0:
				out.append(at)
	return out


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
