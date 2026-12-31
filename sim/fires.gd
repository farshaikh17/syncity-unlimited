class_name FireSystem
extends RefCounted
## Fires start at random, more often in industry. A fire station that reaches the building saves it; otherwise it burns down and
## can jump to the neighbours.

signal fire_started(building_id: int)
signal fire_ended(building_id: int, saved: bool)

var burning: Dictionary = {} # building id -> {"days": int, "arrive": int (-1: nobody comes), "origin": Vector2i, "size": Vector2i, "height": float}
var fires_total: int = 0
var saved_total: int = 0
var lost_total: int = 0
var _roll_state: int = 1


func setup(seed_value: int) -> void:
	_roll_state = (absi(hash(seed_value + 90001)) % 2147483646) + 1


## Own number sequence, so fires don't change how the city grows and a loaded city carries on the same.
func _roll() -> float:
	_roll_state = (_roll_state * 48271) % 2147483647
	return float(_roll_state) / 2147483647.0


func engines(world: SimWorld) -> int:
	var n: int = 0
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s["category"]) == "fire" and not s.has("broken"):
			n += 5 if str(s["def_id"]) == "fire_hq" else 2
	return n


func step_day(world: SimWorld) -> void:
	if not world.options.fires:
		put_out_all()
		return
	var cfg: Dictionary = world.civics.get_part("fires")
	var count: int = world.buildings.size()
	if count >= int(cfg.get("min_buildings", 25)):
		var chance: float = float(count) / 1000.0 * float(cfg.get("per_1000_buildings_month", 3.2)) / 30.0 * world.policies.factor("fire")
		if _roll() < chance:
			_start_somewhere(world, cfg)
	if burning.is_empty():
		return
	var days_to_burn: int = int(cfg.get("days_to_burn", 14))
	for bid_v: Variant in burning.keys():
		var bid: int = int(bid_v)
		var f: Dictionary = burning[bid] as Dictionary
		if not world.buildings.has(bid):
			burning.erase(bid)
			fire_ended.emit(bid, false)
			continue
		f["days"] = int(f["days"]) + 1
		var arrive: int = int(f["arrive"])
		if arrive >= 0 and int(f["days"]) >= arrive + 3:
			burning.erase(bid)
			saved_total += 1
			fire_ended.emit(bid, true)
		elif int(f["days"]) == days_to_burn / 2 + 1 and _roll() < float(cfg.get("spread_chance", 0.35)):
			_spread(world, f, cfg)
		elif int(f["days"]) >= days_to_burn:
			burning.erase(bid)
			lost_total += 1
			_leave_rubble(world, f)
			world.remove_building(bid, false)
			world.utilities.dirty = true
			fire_ended.emit(bid, false)


## Puts out every fire at once, when fires are switched off: nothing is lost.
func put_out_all() -> void:
	for bid_v: Variant in burning.keys():
		burning.erase(bid_v)
		fire_ended.emit(int(bid_v), true)


## A burnt-out plot stays black for some weeks, like one wrecked by a disaster.
func _leave_rubble(world: SimWorld, f: Dictionary) -> void:
	var o: Vector2i = f["origin"] as Vector2i
	var sz: Vector2i = f["size"] as Vector2i
	for y: int in range(o.y, o.y + sz.y):
		for x: int in range(o.x, o.x + sz.x):
			world.wide.disasters.rubble[Vector2i(x, y)] = DisasterSystem.RUBBLE_DAYS


func ignite(world: SimWorld, bid: int) -> bool:
	if not world.options.fires or burning.has(bid) or not world.buildings.has(bid):
		return false
	var b: Dictionary = world.buildings[bid] as Dictionary
	var o: Vector2i = b["origin"] as Vector2i
	var cover: float = world.coverage_fire_layer.get_value(o.x, o.y)
	var arrive: int = -1
	if cover >= float(world.civics.get_part("fires").get("response_at_coverage", 40.0)) and burning.size() < engines(world):
		arrive = 1 + roundi((1.0 - cover / 255.0) * 5.0)
	burning[bid] = {"days": 0, "arrive": arrive, "origin": o, "size": b["size"], "height": float(b.get("height_m", 6.0))}
	fires_total += 1
	fire_started.emit(bid)
	return true


func _start_somewhere(world: SimWorld, cfg: Dictionary) -> void:
	var ids: Array = world.buildings.keys()
	var factor: float = float(cfg.get("industry_factor", 2.5))
	for _try: int in range(6):
		var bid: int = int(ids[mini(ids.size() - 1, int(_roll() * float(ids.size())))])
		var is_industry: bool = int((world.buildings[bid] as Dictionary)["zone_cat"]) == Zones.Category.INDUSTRIAL
		if is_industry or _roll() < 1.0 / factor:
			ignite(world, bid)
			return


func _spread(world: SimWorld, f: Dictionary, _cfg: Dictionary) -> void:
	var area: Rect2i = Rect2i(f["origin"] as Vector2i, f["size"] as Vector2i).grow(1).intersection(Rect2i(0, 0, world.width, world.height))
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var other: int = world.tile_to_building[y * world.width + x]
			if other >= 0 and not burning.has(other):
				ignite(world, other)
				return
