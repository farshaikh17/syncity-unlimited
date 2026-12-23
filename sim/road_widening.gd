class_name RoadWidening
extends RefCounted
## Widens the fullest roads of the whole city in one go: streets become roads or avenues, and avenues grow to six and eight lanes. Nothing is knocked down,
## because every road is one tile wide. Highways are left to the player, since nothing can stand beside them.

const FULL: float = 0.9 # widen a little before a road is really full
const STEPS: Array[String] = ["street", "road", "avenue", "boulevard", "grand_boulevard"]


## What would be widened, fullest first, for at most `budget`:
## {"tiles": {tile: new type}, "roads": how many, "cost", "left": full roads the money does not reach}.
static func plan(world: SimWorld, budget: int) -> Dictionary:
	var rg: RoadGraph = world.road_graph
	var wanted: Array[Dictionary] = []
	var widest: int = _widest(world)
	for e: Dictionary in rg.edges:
		var volume: float = _volume(world, e)
		var now: int = STEPS.find(str(e["road_type"]))
		if now < 0 or volume <= FULL * _capacity(rg, e) or now >= widest:
			continue
		var to: int = now + 1
		while to < widest and volume > FULL * float(rg.get_road_def(STEPS[to]).get("capacity", 0.0)) * rg.capacity_mult:
			to += 1
		wanted.append({"edge": e, "to": to, "ratio": volume / _capacity(rg, e)})
	wanted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if float(a["ratio"]) != float(b["ratio"]):
			return float(a["ratio"]) > float(b["ratio"])
		return int((a["edge"] as Dictionary)["id"]) < int((b["edge"] as Dictionary)["id"]))
	var tiles: Dictionary = {}
	var cost: int = 0
	var roads: int = 0
	var left: int = 0
	for w: Dictionary in wanted:
		var mine: Dictionary = {}
		var price: float = 0.0
		for t: Vector2i in ((w["edge"] as Dictionary)["tiles"] as Array[Vector2i]):
			var rank: int = STEPS.find(str(tiles.get(t, rg.get_road_type(t))))
			if rank >= 0 and rank < int(w["to"]) and not mine.has(t):
				mine[t] = STEPS[int(w["to"])]
				if not tiles.has(t): # where two of these roads meet, the tile is paid for once
					price += float(rg.get_road_def(STEPS[int(w["to"])]).get("cost", 0)) * float(RoadGraph.LEVEL_COST[rg.get_level(t)])
		if cost + roundi(price) > budget:
			left += 1
			continue
		cost += roundi(price)
		roads += 1
		tiles.merge(mine, true)
	return {"tiles": tiles, "roads": roads, "cost": cost, "left": left}


static func apply(world: SimWorld, _payload: Dictionary) -> bool:
	var p: Dictionary = plan(world, world.funds)
	if int(p["roads"]) == 0:
		return world._fail_action("Not enough money to widen a road" if int(p["left"]) > 0 else "No street or road is full")
	var tiles: Dictionary = p["tiles"] as Dictionary
	world.funds -= int(p["cost"])
	world.last_action_error = ""
	var changed: Array[Vector2i] = []
	changed.assign(tiles.keys())
	world.road_graph.widen_tiles(tiles)
	RoadBuilder.refresh_after(changed, world)
	return true


## How the traffic of the whole city is doing: {"full": share of road tiles that are full, "delay": how many times longer a trip takes than
## on empty roads, "stuck": full roads that are as wide as they go, "worst": a tile on the fullest of those}.
static func state(world: SimWorld) -> Dictionary:
	var rg: RoadGraph = world.road_graph
	var all: int = 0
	var full: int = 0
	var stuck: int = 0
	var worst: Vector2i = Vector2i(-1, -1)
	var worst_ratio: float = 0.0
	var top: int = _widest(world)
	var spent: float = 0.0
	var free: float = 0.0
	for e: Dictionary in rg.edges:
		var volume: float = _volume(world, e)
		var tiles: Array[Vector2i] = e["tiles"] as Array[Vector2i]
		all += tiles.size()
		spent += volume * rg.get_edge_minutes(int(e["id"]), volume)
		free += volume * rg.get_edge_minutes(int(e["id"]), 0.0)
		var ratio: float = volume / _capacity(rg, e)
		if ratio <= 1.0:
			continue
		full += tiles.size()
		if STEPS.find(str(e["road_type"])) in [-1, top]:
			stuck += 1
			if ratio > worst_ratio:
				worst_ratio = ratio
				worst = tiles[tiles.size() / 2]
	return {"full": float(full) / float(maxi(1, all)), "delay": spent / free if free > 0.0 else 1.0, "stuck": stuck, "worst": worst}


## How far along the steps the city may build so far.
static func _widest(world: SimWorld) -> int:
	var widest: int = 0
	while widest < STEPS.size() - 1 and world.milestones.is_unlocked(STEPS[widest + 1]):
		widest += 1
	return widest


static func _volume(world: SimWorld, e: Dictionary) -> float:
	return float(world.traffic.edge_volumes.get(int(e["id"]), 0.0))


static func _capacity(rg: RoadGraph, e: Dictionary) -> float:
	return maxf(1.0, float(e["capacity"]) * rg.capacity_mult)
