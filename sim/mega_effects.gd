class_name MegaEffects
extends RefCounted
## What a mega project does to the city it stands in (job 3 of docs/SAKSHI-BUILD-LIST.md).
## A finished project needs power, water, a road and someone to take its rubbish away, and it gives jobs, visitors, income and land
## value only as far as the city carries it ("fit", 0 to 1). While it is being built it draws part of that load (crews, cranes),
## and a site that stands idle for a year becomes an eyesore that costs money and lowers the land around it.
## Definitions in data/services.json: "needs_power", "needs_water", "waste".

## Part of the finished load that a running construction stage already needs.
const BUILDING_SHARE: float = 0.3
## Months a paid-for site may stand without work before it counts as abandoned.
const IDLE_MONTHS: int = 12
## Monthly cost of fencing and guarding an abandoned site, as a share of what has been paid into it.
const IDLE_COST_SHARE: float = 0.004
## Land value lost around an abandoned site, and how far.
const BLIGHT: float = -18.0
const BLIGHT_RADIUS: int = 7
## How much of the effect is lost for each missing need.
const LOSS_POWER: float = 0.35
const LOSS_WATER: float = 0.35
const LOSS_ROAD: float = 0.3


## The need of one site: full for a finished project, partial while a stage is built, nothing for an idle or paused site.
static func load_of(world: SimWorld, s: Dictionary, key: String) -> float:
	var def: Dictionary = world.services.get_def(str(s["def_id"]))
	var full: float = float(def.get(key, 0.0))
	if full <= 0.0 or not def.has("stages"):
		return 0.0
	if not s.has("unfinished"):
		return 0.0 if s.has("broken") else full
	if int(s.get("months_left", 0)) > 0 and not bool(s.get("paused", false)):
		return full * BUILDING_SHARE
	return 0.0


## Total power ("needs_power"), water ("needs_water") or rubbish ("waste") of every mega project in the city.
static func total(world: SimWorld, key: String) -> float:
	var sum: float = 0.0
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if world.services.get_def(str(s["def_id"])).has("stages"):
			sum += load_of(world, s, key)
	return sum


## Power and water use in the units the utility grid counts.
static func grid_load(world: SimWorld, source_kind: String) -> int:
	return ceili(total(world, "needs_power" if source_kind == "power_plant" else "needs_water"))


## What is missing around a site: a list of keys from "road", "power", "water", "rubbish".
static func missing(world: SimWorld, s: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	if world.traffic.road_beside(world, origin, sz).x < 0:
		out.append("road")
	var def: Dictionary = world.services.get_def(str(s["def_id"]))
	for pair: Array in [["power_plant", "needs_power", "power"], ["water_source", "needs_water", "water"]]:
		if float(def.get(str(pair[1]), 0.0)) <= 0.0:
			continue
		var layer: GridLayer = world.utilities.power_layer if str(pair[0]) == "power_plant" else world.utilities.water_layer
		var bal: Dictionary = world.utilities.get_balance(world, str(pair[0]))
		if layer.get_value(origin.x, origin.y) < 0.5 or int(bal["use"]) > int(bal["supply"]):
			out.append(str(pair[2]))
	if float(def.get("waste", 0.0)) > 0.0 and world.civics.garbage_stress >= 0.6:
		out.append("rubbish")
	return out


## 1.0 when the city carries the project, less for each need that is missing.
static func fit_of(world: SimWorld, s: Dictionary) -> float:
	var lost: float = 0.0
	for key: String in missing(world, s):
		match key:
			"road":
				lost += LOSS_ROAD
			"power":
				lost += LOSS_POWER
			"water":
				lost += LOSS_WATER
			"rubbish":
				lost += 0.1
	return clampf(1.0 - lost, 0.2, 1.0)


## The fit stored at the last month's end; 1.0 for a site that has not been looked at yet.
static func fit(s: Dictionary) -> float:
	return float(s.get("fit", 1.0))


## Months a paid-for site has stood without work.
static func idle_months(s: Dictionary) -> int:
	return int(s.get("idle", 0))


static func abandoned(s: Dictionary) -> bool:
	return s.has("unfinished") and int(s.get("stage", 0)) + int(bool(s.get("started", false))) > 0 and idle_months(s) >= IDLE_MONTHS


## Money put into a site so far, its finished stages plus the running one.
static func paid_in(world: SimWorld, s: Dictionary) -> int:
	var list: Array = world.services.get_def(str(s["def_id"])).get("stages", []) as Array
	var total_paid: int = 0
	var n: int = int(s.get("stage", 0)) + (1 if int(s.get("months_left", 0)) > 0 else 0)
	for i: int in range(mini(n, list.size())):
		total_paid += int((list[i] as Dictionary)["cost"])
	return total_paid


## Once a month, after the projects have moved on: the fit of each, the idle count, and the cost of guarding an abandoned site.
## Returns the money spent on abandoned sites.
static func step_month(world: SimWorld) -> int:
	var cost: int = 0
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		var def: Dictionary = world.services.get_def(str(s["def_id"]))
		if not def.has("stages"):
			continue
		s["fit"] = fit_of(world, s)
		if not s.has("unfinished"):
			s.erase("idle")
			continue
		if int(s.get("months_left", 0)) > 0 and not bool(s.get("paused", false)):
			s["idle"] = 0
			continue
		var paid: int = paid_in(world, s)
		if paid > 0 or int(s.get("stage", 0)) > 0:
			s["idle"] = int(s.get("idle", 0)) + 1
			if abandoned(s):
				cost += roundi(float(paid) * IDLE_COST_SHARE)
	return cost


## Plain words for the Projects page: what is wrong with this site, one line each. Empty when all is well.
static func problems(world: SimWorld, s: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: String in missing(world, s):
		match key:
			"road":
				out.append("No road beside it: nobody can get in or out.")
			"power":
				out.append("Not enough power reaches it.")
			"water":
				out.append("Not enough water reaches it.")
			"rubbish":
				out.append("The city's rubbish is piling up and it makes its own.")
	if abandoned(s):
		out.append("Work stopped %d months ago. The site costs money and drags down the land around it." % idle_months(s))
	elif bool(s.get("paused", false)):
		out.append("Work is paused.")
	return out
