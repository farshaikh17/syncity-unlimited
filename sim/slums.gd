class_name SlumSystem
extends RefCounted
## Slums (V3-212): when enough people have no home, they put up simple homes on free land near where the work is. The homes
## come and go with the problem. Numbers in tuning "slums".

var homes: Dictionary = {} # Vector2i -> people living there
## Slum homes the city has given water, power and paths: an ordinary neighbourhood now, which stays.
var improved: Dictionary = {} # Vector2i -> people living there
## Homes burnt down last month, and where.
var burnt: int = 0
var burnt_tile: Vector2i = Vector2i(-1, -1)


static func _cfg(world: SimWorld, key: String, fallback: float) -> float:
	return float((world.tuning.get("slums", {}) as Dictionary).get(key, fallback))


func people() -> int:
	var n: int = 0
	for v: int in homes.values():
		n += v
	return n


func improved_places() -> int:
	var n: int = 0
	for v: int in improved.values():
		n += v
	return n


## The slum homes a clinic reaches, which are the ones that can be improved.
func servable(world: SimWorld) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for t: Vector2i in homes.keys():
		if world.coverage_health_layer.get_value(t.x, t.y) >= _cfg(world, "clinic_reach", 50.0):
			out.append(t)
	return out


func improve(world: SimWorld) -> void:
	for t: Vector2i in servable(world):
		improved[t] = homes[t]
		homes.erase(t)


## Whether a home could stand here: dry, level, empty, unzoned land a short walk from a road.
static func is_free(world: SimWorld, t: Vector2i, reach: int = 3) -> bool:
	if not is_open(world, t):
		return false
	for d: int in range(1, reach + 1):
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if world.road_graph.has_road(t + step * d):
				return true
	return false


## The same without asking for a road.
static func is_open(world: SimWorld, t: Vector2i) -> bool:
	if t.x < 0 or t.y < 0 or t.x >= world.width or t.y >= world.height:
		return false
	var i: int = t.y * world.width + t.x
	if world.tile_to_building[i] >= 0 or world.utilities.tile_to_utility[i] >= 0 or world.services.tile_to_service[i] >= 0:
		return false
	if world.road_graph.has_road(t) or int(world.zone_layer.get_value(t.x, t.y)) != Zones.Type.NONE or world.terrain.is_water_tile(t.x, t.y):
		return false
	var h0: float = world.terrain.get_corner_height(t.x, t.y)
	for c: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		if absf(world.terrain.get_corner_height(t.x + c.x, t.y + c.y) - h0) > 1.5:
			return false
	return true


func step(world: SimWorld) -> void:
	burnt = 0
	# Homes the city has since built over make way.
	for t: Vector2i in homes.keys():
		if not is_open(world, t):
			homes.erase(t)
	for t: Vector2i in improved.keys():
		if not is_open(world, t):
			improved.erase(t)
	if not world.options.slums or not world.options.homelessness:
		homes.clear()
		return
	var each: int = int(_cfg(world, "people_per_home", 6.0))
	var wanted: int = 0
	if world.housing.homeless >= int(_cfg(world, "from_homeless", 40.0)):
		wanted = int(float(world.housing.homeless) * _cfg(world, "share", 0.6)) / each
	var change: int = wanted - homes.size()
	var pace: int = int(_cfg(world, "homes_per_month", 6.0)) + absi(change) / 4
	if change > 0:
		_build(world, mini(change, pace), each)
	elif change < 0:
		var last: Array = homes.keys()
		for i: int in range(mini(-change, pace)):
			homes.erase(last[last.size() - 1 - i])
	_fire(world)


## New homes go beside the old ones first; a new slum starts near work, close to where most people lost their home.
func _build(world: SimWorld, count: int, each: int) -> void:
	var added: int = 0
	for t: Vector2i in homes.keys():
		for step_to: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			if added >= count:
				return
			var next: Vector2i = t + step_to
			if not homes.has(next) and not improved.has(next) and is_free(world, next):
				homes[next] = each
				added += 1
	for place: Dictionary in world.housing.places:
		var work: Vector2i = _work_near(world, place["tile"] as Vector2i)
		if work.x < 0:
			continue
		for radius: int in range(2, int(_cfg(world, "from_work", 16.0))):
			for y: int in range(-radius, radius + 1):
				for x: int in range(-radius, radius + 1):
					if added >= count:
						return
					var at: Vector2i = work + Vector2i(x, y)
					if maxi(absi(x), absi(y)) == radius and not homes.has(at) and not improved.has(at) and is_free(world, at):
						homes[at] = each
						added += 1


## The nearest shop or factory with jobs, or (-1, -1).
static func _work_near(world: SimWorld, from: Vector2i) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: int = 1 << 30
	for b: Dictionary in world.buildings.values():
		if int(b.get("jobs", 0)) <= 0 or bool(b.get("abandoned", false)):
			continue
		var o: Vector2i = b["origin"] as Vector2i
		var d: int = absi(o.x - from.x) + absi(o.y - from.y)
		if d < best_d:
			best_d = d
			best = o
	return best


## Crowded timber and tin burns easily where no fire station reaches.
func _fire(world: SimWorld) -> void:
	var at_risk: Array[Vector2i] = []
	for t: Vector2i in homes.keys():
		if world.coverage_fire_layer.get_value(t.x, t.y) < 80.0:
			at_risk.append(t)
	if at_risk.is_empty() or world.rng.randf() >= minf(0.12, at_risk.size() * _cfg(world, "fire_chance", 0.001)):
		return
	var start: Vector2i = at_risk[world.rng.randi_range(0, at_risk.size() - 1)]
	for t: Vector2i in homes.keys():
		if absi(t.x - start.x) + absi(t.y - start.y) <= 2:
			homes.erase(t)
			burnt += 1
	burnt_tile = start


## Every home cleared away (the cheat menu, and the switches turned off).
func clear() -> void:
	homes.clear()
	burnt = 0
