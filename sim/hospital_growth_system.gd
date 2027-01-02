class_name HospitalGrowthSystem
extends RefCounted
## Manages all HospitalGrowth instances across the city simulation.
## Coordinates patient demand, clinical wings, upgrades, ambulance fleets, and save/load.

var hospitals: Dictionary = {} # sid: int -> HospitalGrowth
var last_total_demand: int = 0
var last_total_served: int = 0
var last_total_unserved: int = 0


func register_hospital(sid: int, origin: Vector2i, world: SimWorld) -> HospitalGrowth:
	var max_r: float = float(maxi(world.width, world.height)) if world != null else 120.0
	var h: HospitalGrowth = HospitalGrowth.new(float(origin.x), float(origin.y), true, max_r)
	if world != null and world.services.service_buildings.has(sid):
		var s: Dictionary = world.services.service_buildings[sid] as Dictionary
		var exts: Array = s.get("extensions", []) as Array
		h.extensions_attached = exts.duplicate(true)
	hospitals[sid] = h
	return h


func remove_hospital(sid: int) -> void:
	hospitals.erase(sid)


func get_hospital(sid: int) -> HospitalGrowth:
	return hospitals.get(sid, null) as HospitalGrowth


func get_hospital_at(tile: Vector2i, world: SimWorld) -> HospitalGrowth:
	if world == null or tile.x < 0 or tile.y < 0 or tile.x >= world.width or tile.y >= world.height:
		return null
	var i: int = tile.y * world.width + tile.x
	var sid: int = world.services.tile_to_service[i]
	if sid > 0:
		return get_hospital(sid)
	return null


func has_hospital(sid: int) -> bool:
	return hospitals.has(sid)


func total_capacity() -> int:
	var total: int = 0
	for h_v: Variant in hospitals.values():
		var h: HospitalGrowth = h_v as HospitalGrowth
		total += h.effective_capacity()
	return total


func total_hospital_places() -> int:
	var total: int = 0
	for h_v: Variant in hospitals.values():
		var h: HospitalGrowth = h_v as HospitalGrowth
		total += h.hospital_places()
	return total


func total_ambulances_capacity() -> int:
	var total: int = 0
	for h_v: Variant in hospitals.values():
		var h: HospitalGrowth = h_v as HospitalGrowth
		total += h.ambulances_capacity()
	return total


func total_active_ambulances() -> int:
	var total: int = 0
	for h_v: Variant in hospitals.values():
		var h: HospitalGrowth = h_v as HospitalGrowth
		total += h.active_ambulances
	return total


func ambulances_capacity_for(s: Dictionary) -> int:
	var sid: int = int(s.get("id", -1))
	if hospitals.has(sid):
		return (hospitals[sid] as HospitalGrowth).ambulances_capacity()
	var base_amb: int = 1 if str(s.get("def_id", "")) == "hospital" else 1
	for ext_v: Variant in (s.get("extensions", []) as Array):
		var ext: Dictionary = ext_v as Dictionary
		if str(ext.get("id", "")) == "ambulance_bay":
			base_amb += 2
		elif str(ext.get("id", "")) == "helipad":
			base_amb += 1
	return base_amb


func _count_free_adjacent_tiles(world: SimWorld, s: Dictionary) -> int:
	if world == null or s.is_empty():
		return 99
	var origin: Vector2i = s["origin"] as Vector2i
	var size: Vector2i = s.get("size", Vector2i(3, 3)) as Vector2i
	var area: Rect2i = Rect2i(origin, size)
	var ring: Rect2i = area.grow(1)
	var free_count: int = 0
	for y: int in range(ring.position.y, ring.end.y):
		for x: int in range(ring.position.x, ring.end.x):
			var t: Vector2i = Vector2i(x, y)
			if area.has_point(t) or not Extensions._is_free(world, t):
				continue
			free_count += 1
	return free_count


func can_upgrade(sid: int, world: SimWorld) -> Dictionary:
	if not hospitals.has(sid):
		return {"ok": false, "reason": "No hospital found with this ID."}
	var h: HospitalGrowth = hospitals[sid] as HospitalGrowth
	if not h.is_operational():
		return {"ok": false, "reason": "Hospital construction is still in progress."}
	if h.is_upgrading():
		return {"ok": false, "reason": "Hospital upgrade is already in progress."}
	if h.level() >= HospitalGrowth.LEVEL_SPECS.size():
		return {"ok": false, "reason": "Hospital is already at maximum level."}

	var req: Dictionary = h.next_upgrade_requirements()
	var money_needed: int = int(req.get("money_needed", 0))
	if world != null and world.funds < money_needed:
		return {"ok": false, "reason": "Not enough funds (need $%d, have $%d)." % [money_needed, world.funds]}

	var s: Dictionary = world.services.service_buildings.get(sid, {}) if world != null else {}
	var free_land: int = _count_free_adjacent_tiles(world, s)
	var land_needed: int = int(req.get("extra_land_needed", 0))
	if free_land < land_needed:
		return {"ok": false, "reason": "Not enough open adjacent land for expansion wings."}

	return {
		"ok": true,
		"reason": "",
		"money_needed": money_needed,
		"target_level": int(req["target_level"]),
		"name": str(req["name"]),
		"capacity": int(req["capacity"]),
		"build_months": int(req["build_months"]),
	}


func start_upgrade(sid: int, world: SimWorld) -> Dictionary:
	var check: Dictionary = can_upgrade(sid, world)
	if not bool(check.get("ok", false)):
		return check

	var h: HospitalGrowth = hospitals[sid] as HospitalGrowth
	var s: Dictionary = world.services.service_buildings.get(sid, {}) if world != null else {}
	var free_land: int = _count_free_adjacent_tiles(world, s)
	var available_funds: int = world.funds if world != null else 999999999

	var res: Dictionary = h.start_upgrade(available_funds, free_land)
	if bool(res.get("ok", false)) and world != null:
		world.funds -= int(res["money_spent"])
	return res


func cancel_upgrade(sid: int, world: SimWorld) -> Dictionary:
	if not hospitals.has(sid):
		return {"ok": false, "reason": "No hospital found with this ID."}
	var h: HospitalGrowth = hospitals[sid] as HospitalGrowth
	var res: Dictionary = h.cancel_upgrade()
	if bool(res.get("ok", false)) and world != null:
		world.funds += int(res["money_refunded"])
	return res


func step_month(world: SimWorld) -> void:
	last_total_demand = 0
	last_total_served = 0
	last_total_unserved = 0

	for sid_v: Variant in hospitals.keys():
		var sid: int = int(sid_v)
		var h: HospitalGrowth = hospitals[sid] as HospitalGrowth

		# Construction and damage stop growth and patient care until service resumes.
		if world != null:
			var s: Dictionary = world.services.service_buildings.get(sid, {}) as Dictionary
			if s.is_empty() or s.has("broken") or s.has("unfinished"):
				continue
			h.extensions_attached = (s.get("extensions", []) as Array).duplicate(true)

		var step_res: Dictionary = h.step_month()

		# Sync back attributes to services dictionary on completion or change
		if world != null and world.services.service_buildings.has(sid):
			var s: Dictionary = world.services.service_buildings[sid] as Dictionary
			s["capacity"] = h.effective_capacity()
			s["radius_tiles"] = roundi(h.effective_radius())
			s["upkeep"] = h.monthly_upkeep()
			s["hospital_places"] = h.hospital_places()
			s["name"] = h.name()

		# Compute patient demand for this hospital
		var demand: int = _compute_patient_demand(h, sid, world)
		var serve_res: Dictionary = h.serve_patients(demand)

		last_total_demand += int(serve_res["demand"])
		last_total_served += int(serve_res["served"])
		last_total_unserved += int(serve_res["unserved"])


func _compute_patient_demand(h: HospitalGrowth, sid: int, world: SimWorld) -> int:
	if world == null:
		return 100

	var s: Dictionary = world.services.service_buildings.get(sid, {}) as Dictionary
	var center: Vector2i = s.get("origin", Vector2i.ZERO) as Vector2i
	var radius: float = h.effective_radius()

	var local_pop: float = 0.0
	var elderly_pop: float = 0.0
	var city_has_residents: bool = false
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b.get("zone_cat", 0)) != Zones.Category.RESIDENTIAL or bool(b.get("abandoned", false)):
			continue
		var res: float = float(int(b.get("residents", 0)))
		if res > 0.0:
			city_has_residents = true
		var o: Vector2i = b["origin"] as Vector2i
		var dist: float = (Vector2(o) - Vector2(center)).length()
		if dist <= radius:
			local_pop += res
			var bid: int = int(b.get("id", -1))
			if world.aging != null and world.aging.ages.has(bid):
				elderly_pop += float(world.aging.elderly(bid))

	# Fallback if local buildings not yet assigned residents
	if not city_has_residents:
		local_pop = float(world.demand_model.pop_total)

	# Base medical intake rate: 5% of residents visit hospital per month
	var demand_float: float = local_pop * 0.05
	# Elderly residents have 2.5x higher hospitalization need
	demand_float += elderly_pop * 0.125
	# Pollution illness impact
	demand_float += world.civics.avg_air * 1.5
	demand_float += world.civics.dirty_water * 40.0
	# Road accident injuries
	demand_float += float(world.road_wear.accidents.size()) * 15.0

	return maxi(0, roundi(demand_float))


func restore_from_services(services: ServicesSystem, world: SimWorld) -> void:
	if services == null:
		return
	for s_v: Variant in services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s.get("def_id", "")) == "hospital":
			var sid: int = int(s["id"])
			if not hospitals.has(sid):
				var origin: Vector2i = s.get("origin", Vector2i.ZERO) as Vector2i
				var max_r: float = float(maxi(world.width, world.height)) if world != null else 120.0
				var h: HospitalGrowth = HospitalGrowth.new(float(origin.x), float(origin.y), true, max_r)
				var cap: int = int(s.get("capacity", 1000))
				# Determine level from capacity
				for sp: Dictionary in HospitalGrowth.LEVEL_SPECS:
					if int(sp["capacity"]) <= cap:
						h._level = int(sp["level"])
						h._target_level = h._level
				h.extensions_attached = (s.get("extensions", []) as Array).duplicate(true)
				hospitals[sid] = h


func to_dict() -> Dictionary:
	var out: Dictionary = {
		"last_total_demand": last_total_demand,
		"last_total_served": last_total_served,
		"last_total_unserved": last_total_unserved,
		"hospitals": {},
	}
	for sid_v: Variant in hospitals.keys():
		var sid_str: String = str(sid_v)
		out["hospitals"][sid_str] = (hospitals[int(sid_v)] as HospitalGrowth).to_dict()
	return out


static func from_dict(data: Dictionary, world: SimWorld = null) -> HospitalGrowthSystem:
	var sys: HospitalGrowthSystem = HospitalGrowthSystem.new()
	sys.last_total_demand = maxi(0, int(data.get("last_total_demand", 0)))
	sys.last_total_served = maxi(0, int(data.get("last_total_served", 0)))
	sys.last_total_unserved = maxi(0, int(data.get("last_total_unserved", 0)))

	var hosp_dict: Dictionary = data.get("hospitals", {}) as Dictionary
	for sid_str: Variant in hosp_dict.keys():
		var sid: int = int(str(sid_str))
		var h_data: Dictionary = hosp_dict[sid_str] as Dictionary
		sys.hospitals[sid] = HospitalGrowth.from_dict(h_data)

	return sys
