class_name MegaProjects
extends RefCounted
## Mega projects (V3-215): a site is placed like a building, then paid for and built stage by stage over years. Only a finished
## project has any effect. A shared one is built once in a region, the towns pay a part, and the other cities profit too.
## Definitions in data/services.json: "stages", "shared", "needs_people", "income".


## Buildings there is only one of in a whole region: shared projects and the tourism wonders (V3-216).
static func region_unique(world: SimWorld) -> Array[String]:
	var out: Array[String] = []
	for id_v: Variant in world.services.defs.keys():
		var def: Dictionary = world.services.defs[id_v] as Dictionary
		if bool(def.get("shared", false)) or bool(def.get("wonder", false)):
			out.append(str(id_v))
	return out


static func ids(world: SimWorld) -> Array[String]:
	var out: Array[String] = []
	for id_v: Variant in world.services.defs.keys():
		if (world.services.defs[id_v] as Dictionary).has("stages"):
			out.append(str(id_v))
	return out


## The service building of this project in the city, or an empty Dictionary.
static func site(world: SimWorld, id: String) -> Dictionary:
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s["def_id"]) == id:
			return s
	return {}


static func stages(world: SimWorld, id: String) -> Array:
	return world.services.get_def(id).get("stages", []) as Array


static func finished(world: SimWorld, id: String) -> bool:
	var s: Dictionary = site(world, id)
	return not s.is_empty() and not s.has("unfinished")


## Built by another city of the region, so this one profits and can't build it again.
static func elsewhere(world: SimWorld, id: String) -> bool:
	return world.wide.region_projects.has(id)


## Why the site can't be placed yet, or "".
static func site_problem(world: SimWorld, id: String) -> String:
	var def: Dictionary = world.services.get_def(id)
	if elsewhere(world, id):
		return "Another city of the region has built this already"
	if not def.has("stages"):
		return ""
	if world.milestones.enforce_unlocks and world.demand_model.pop_total < int(def.get("needs_people", 0)):
		return "Needs a city of %d people" % int(def["needs_people"])
	return ""


## What the next stage costs this city. The towns of the region pay a quarter of a shared project.
static func price(world: SimWorld, id: String) -> int:
	var s: Dictionary = site(world, id)
	var list: Array = stages(world, id)
	var next: int = int(s.get("stage", 0))
	if next >= list.size():
		return 0
	var cost: int = int((list[next] as Dictionary)["cost"])
	if bool(world.services.get_def(id).get("shared", false)) and world.wide.region_towns > 0:
		cost = cost * 3 / 4
	return cost


## Pays for the next stage and starts work on it. Returns why it can't, or "".
static func start(world: SimWorld, id: String) -> String:
	var s: Dictionary = site(world, id)
	if s.is_empty():
		return "Place the site first"
	if not s.has("unfinished"):
		return "It is finished"
	if int(s.get("months_left", 0)) > 0:
		return "Work on this stage is still going on"
	var cost: int = price(world, id)
	if world.funds < cost:
		return "Not enough money"
	world.funds -= cost
	s["months_left"] = int((stages(world, id)[int(s["stage"])] as Dictionary)["months"])
	return ""


## True only in tests and sample-city tools: service and utility buildings then appear finished
## at once instead of building over months (the player always gets the building sequence).
static var instant_build: bool = false


## One month of building. Returns what the finished projects earned.
static func step_month(world: SimWorld) -> int:
	var income: int = 0
	var changed: bool = false
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		var def: Dictionary = world.services.get_def(str(s["def_id"]))
		if def.has("stages"):
			if not s.has("unfinished"):
				if not s.has("broken"):
					income += int(def.get("income", 0))
				continue
			if int(s.get("months_left", 0)) <= 0:
				continue
			s["months_left"] = int(s["months_left"]) - 1
			if int(s["months_left"]) > 0:
				continue
			s["stage"] = int(s["stage"]) + 1
			changed = true
			if int(s["stage"]) >= (def["stages"] as Array).size():
				s.erase("unfinished")
				s["upkeep"] = int(def.get("upkeep", 0))
			continue
		# Construction-schedule service (wind turbine, power plant, ...): builds
		# phase by phase over the months in its schedule, then becomes operational.
		if s.has("schedule") and s.has("unfinished"):
			if int(s.get("construction_months_left", 0)) <= 0:
				s.erase("unfinished")
				s["upkeep"] = int(def.get("upkeep", 0))
				changed = true
				continue
			s["construction_months_left"] = int(s["construction_months_left"]) - 1
			changed = true
			continue
		if not def.has("stages"):
			continue
		if int(s.get("months_left", 0)) <= 0:
			continue
		s["months_left"] = int(s["months_left"]) - 1
		if int(s["months_left"]) > 0:
			continue
		s["stage"] = int(s["stage"]) + 1
		changed = true
		if int(s["stage"]) >= (def["stages"] as Array).size():
			s.erase("unfinished")
			s["upkeep"] = int(def.get("upkeep", 0))
	# Construction-schedule utility (wind turbine, power plant, ...): builds
	# phase by phase over the months in its schedule, then becomes operational.
	var utility_opened: bool = false
	for u_v: Variant in world.utilities.utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		var udef: Dictionary = world.utilities.get_def(str(u.get("def_id", "")))
		if not u.has("schedule") or not u.has("unfinished"):
			continue
		if int(u.get("construction_months_left", 0)) <= 0:
			u.erase("unfinished")
			u["upkeep"] = int(udef.get("upkeep", 0))
			changed = true
			utility_opened = true
			continue
		u["construction_months_left"] = int(u["construction_months_left"]) - 1
		changed = true
		continue
	if changed:
		world.services.dirty = true
		world.traffic.dirty = true
		world.services_changed.emit()
		world.utilities.dirty = true
		world.utilities_changed.emit()
	# Only working plants and water sources feed a network, so one that has just opened needs the network found again
	# (the daily sharing keeps the old reach, which was found while the plant was still being built).
	if utility_opened:
		world.utilities.recompute(world)
	return income


## Visitor points that another city's finished project brings here.
static func shared_attraction(world: SimWorld) -> float:
	var total: float = 0.0
	for id: String in world.wide.region_projects:
		var def: Dictionary = world.services.get_def(id)
		if bool(def.get("shared", false)):
			total += float(def.get("attraction", 0.0)) * 0.5
	return total


## The finished wonders of this city.
static func wonders(world: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if bool(world.services.get_def(str(s["def_id"])).get("wonder", false)) and not s.has("broken") and not s.has("unfinished"):
			out.append(s)
	return out
