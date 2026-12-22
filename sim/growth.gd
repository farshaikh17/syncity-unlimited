class_name GrowthSystem
extends RefCounted
## Monthly lot evaluation, building spawning, level-up, and abandonment per SIMULATION.md §12.


static func step_month(world: SimWorld) -> void:
	evaluate_month(world)
	grow_month(world)


static func evaluate_month(world: SimWorld) -> void:
	evaluate_slice(world, 0, world.buildings.size(), true)


static func evaluate_slice(world: SimWorld, start_idx: int, end_idx: int, recompute_demand: bool) -> void:
	var growth_cfg: Dictionary = world.tuning.get("growth", {}) as Dictionary
	var desir_cfg: Dictionary = world.tuning.get("desirability", {}) as Dictionary
	var abandon_months: int = int(growth_cfg.get("abandon_months", 3))
	var recovery_months: int = int(growth_cfg.get("recovery_months", 2))
	var grace_months: int = int(growth_cfg.get("unemployment_grace_months", 6))

	var keys: Array = world.buildings.keys()
	keys.sort()
	var s: int = clampi(start_idx, 0, keys.size())
	var e: int = clampi(end_idx, s, keys.size())
	_evaluate_existing_buildings(world, desir_cfg, abandon_months, recovery_months, grace_months, keys, s, e)
	if recompute_demand:
		world.demand_model.recompute(world.buildings, world.tuning)


static func grow_month(world: SimWorld) -> void:
	var growth_cfg: Dictionary = world.tuning.get("growth", {}) as Dictionary
	var desir_cfg: Dictionary = world.tuning.get("desirability", {}) as Dictionary
	var max_lots: int = int(growth_cfg.get("max_lots_per_month", 200))

	var candidates: Array[int] = []
	for lid_v: Variant in world.lot_subdivider.lots.keys():
		var lid: int = int(lid_v)
		candidates.append(lid)
	candidates.sort()
	_shuffle_deterministically(candidates, world.rng)

	var grew: bool = false
	var budget: int = mini(max_lots, candidates.size())
	for i: int in range(budget):
		var lid: int = candidates[i]
		if not world.lot_subdivider.lots.has(lid):
			continue
		var lot: Dictionary = world.lot_subdivider.lots[lid] as Dictionary
		if _try_grow_lot(world, lot, desir_cfg):
			grew = true
	if grew and not world.utilities.utility_buildings.is_empty():
		if world.time_slice_monthly:
			world.utilities.dirty = true
		else:
			world.utilities.recompute(world)
			world.utilities_changed.emit()


static func has_powered_job_zone(world: SimWorld) -> bool:
	var z_bytes: PackedByteArray = world.zone_layer.raw_bytes()
	var p_bytes: PackedByteArray = world.utilities.power_layer.raw_bytes()
	var total: int = world.width * world.height
	for i: int in range(total):
		if p_bytes[i] == 0:
			continue
		var cat: Zones.Category = Zones.category_of(int(z_bytes[i]))
		if cat == Zones.Category.COMMERCIAL or cat == Zones.Category.INDUSTRIAL:
			return true
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if bool(b.get("abandoned", false)) or not bool(b.get("has_power", true)):
			continue
		var b_cat: int = int(b.get("zone_cat", Zones.Category.NONE))
		if b_cat == Zones.Category.COMMERCIAL or b_cat == Zones.Category.INDUSTRIAL:
			return true
	return false


static func _evaluate_existing_buildings(world: SimWorld, desir_cfg: Dictionary, abandon_months: int, recovery_months: int, grace_months: int, keys: Array, start_idx: int, end_idx: int) -> void:
	var unemp_enforced: bool = (world.month_count >= grace_months) or has_powered_job_zone(world)
	# A few people between jobs is normal; homes only empty when the city as a whole is short of work.
	var jobless_share: float = float(world.traffic.unemployed_workers) / float(maxi(1, world.traffic.total_workers))
	unemp_enforced = unemp_enforced and jobless_share > float((world.tuning.get("growth", {}) as Dictionary).get("normal_unemployment", 0.08))
	var active_pop: int = 0
	var active_jobs: int = 0
	for b_v: Variant in world.buildings.values():
		var bs: Dictionary = b_v as Dictionary
		if bool(bs.get("abandoned", false)):
			continue
		var b_cat: int = int(bs.get("zone_cat", Zones.Category.NONE))
		if b_cat == Zones.Category.RESIDENTIAL:
			active_pop += int(bs.get("residents", 0))
		else:
			active_jobs += int(bs.get("jobs", 0))
	# Families return only while there are free jobs, and only as many leave as there are people without work. Without these two
	# limits a town keeps emptying and refilling all at once.
	var workers_ratio: float = float((world.tuning.get("demand", {}) as Dictionary).get("workers_per_resident", 0.5))
	var free_jobs: float = float(active_jobs) - float(active_pop) * workers_ratio
	var may_leave: float = maxf(0.0, float(world.traffic.unemployed_workers)) * 0.5

	for idx_k: int in range(start_idx, end_idx):
		var bid_v: Variant = keys[idx_k]
		if not world.buildings.has(bid_v):
			continue
		var b: Dictionary = world.buildings[bid_v] as Dictionary
		var bid: int = int(bid_v)
		var origin: Vector2i = b["origin"] as Vector2i
		var cat: int = int(b["zone_cat"])
		var density: int = int(b["density"])
		# Homes keep going when an area slips below what its wealth level asked for; only really bad surroundings empty them.
		var req_desir: float = _required_desirability(1, 1, desir_cfg) - float(desir_cfg.get("keep_margin", 25.0))
		var desir: float = _sample_desirability(world, origin, cat)
		var ok: bool = bool(b.get("has_power", true))
		if density >= 2:
			ok = ok and bool(b.get("has_water", true))
		b["bad_area"] = desir < req_desir
		ok = ok and desir >= req_desir

		if bool(b.get("abandoned", false)):
			var jobs_ok: bool = (cat != Zones.Category.RESIDENTIAL) or (not unemp_enforced) or free_jobs >= float(b["residents"]) * workers_ratio * 0.5
			if ok and jobs_ok:
				var rec: int = int(b.get("recovery_months", 0)) + 1
				b["recovery_months"] = rec
				if rec >= recovery_months:
					b["abandoned"] = false
					free_jobs -= float(b["residents"]) * workers_ratio
					b["fail_months"] = 0
					b["unemployed_months"] = 0
					b["recovery_months"] = 0
					b["empty_months"] = 0
					b["unemployed_ratio"] = 0.0
					world.traffic.dirty = true
					world.services.dirty = true
					world.building_state_changed.emit(bid)
			else:
				b["recovery_months"] = 0
			b["empty_months"] = int(b.get("empty_months", 0)) + 1
			continue

		if cat == Zones.Category.RESIDENTIAL:
			var unemp: float = float(b.get("unemployed_ratio", 0.0))
			if unemp_enforced and unemp > 0.5:
				b["unemployed_months"] = int(b.get("unemployed_months", 0)) + 1
			else:
				b["unemployed_months"] = 0
			if int(b.get("unemployed_months", 0)) >= abandon_months and may_leave > 0.0:
				may_leave -= float(b["residents"]) * workers_ratio
				b["abandoned"] = true
				b["recovery_months"] = 0
				world.traffic.dirty = true
				world.services.dirty = true
				world.building_state_changed.emit(bid)
				continue
		if ok:
			b["fail_months"] = 0
		else:
			var fails: int = int(b.get("fail_months", 0)) + 1
			b["fail_months"] = fails
			if fails >= abandon_months:
				b["abandoned"] = true
				b["recovery_months"] = 0
				world.traffic.dirty = true
				world.services.dirty = true
				world.building_state_changed.emit(bid)


static func _try_grow_lot(world: SimWorld, lot: Dictionary, desir_cfg: Dictionary) -> bool:
	var z_type: int = int(lot["zone_type"])
	var cat: int = Zones.category_of(z_type)
	var target_density: int = Zones.density_of(z_type)
	target_density = mini(target_density, world.wide.districts.cap_density(lot["origin"] as Vector2i, target_density))
	if cat == Zones.Category.NONE or target_density <= 0:
		return false
	if not world.lot_subdivider.lot_touches_road(lot, world.road_graph):
		return false

	var origin: Vector2i = lot["origin"] as Vector2i
	if not world.lot_has_power(origin):
		return false
	if target_density >= 2 and not world.lot_has_water(origin):
		return false

	var desir: float = _sample_desirability(world, origin, cat)
	var chosen_tier: int = 0
	for t: int in range(3, 0, -1):
		if desir >= _required_desirability(target_density, t, desir_cfg) and world.demand_model.get_tier_demand(cat, t) > 0.0:
			chosen_tier = t
			break
	if chosen_tier <= 0:
		return false

	var min_occupants: int = 0
	var old_b: Dictionary = {}
	var existing_bid: int = int(lot.get("building_id", -1))
	if existing_bid >= 0 and world.buildings.has(existing_bid):
		var cur_b: Dictionary = world.buildings[existing_bid] as Dictionary
		if bool(cur_b.get("abandoned", false)):
			# Long-empty buildings are torn down and replaced by whatever suits the area now.
			if int(cur_b.get("empty_months", 0)) < int((world.tuning.get("growth", {}) as Dictionary).get("redevelop_months", 6)):
				return false
		else:
			if int(cur_b["density"]) >= target_density and int(cur_b["tier"]) >= chosen_tier:
				return false
			min_occupants = int(cur_b["residents"]) + int(cur_b["jobs"])
			old_b = cur_b

	var lot_sz: Vector2i = lot["size"] as Vector2i
	var def: Dictionary = world.building_registry.find_best_match(cat, target_density, chosen_tier, lot_sz, world.rng)
	if def.is_empty():
		return false
	# Rebuilding never shrinks the town: a lived-in lot is only replaced by something that holds at least as many people.
	if int(def.get("residents", 0)) + int(def.get("jobs", 0)) < min_occupants:
		return false
	# The best building that fits can be what already stands here; rebuilding it every month would be pointless.
	if not old_b.is_empty() and int(def.get("density", 1)) <= int(old_b["density"]) and int(def.get("tier", 1)) <= int(old_b["tier"]):
		return false
	if not old_b.is_empty():
		world.demand_model.apply_building_delta(cat, int(old_b["tier"]), -int(old_b["residents"]), -int(old_b["jobs"]), world.tuning)
	world.spawn_building(int(lot["id"]), def, false)
	world.demand_model.apply_building_delta(cat, int(def.get("tier", 1)), int(def.get("residents", 0)), int(def.get("jobs", 0)), world.tuning)
	return true


static func _required_desirability(density: int, tier: int, cfg: Dictionary) -> float:
	var base: float = float(cfg.get("low_threshold", 40.0))
	if density == 2:
		base = float(cfg.get("medium_threshold", 90.0))
	elif density >= 3:
		base = float(cfg.get("high_threshold", 140.0))
	if tier == 2:
		base += float(cfg.get("wealth_mid_bonus", 30.0))
	elif tier >= 3:
		base += float(cfg.get("wealth_high_bonus", 70.0))
	return base


static func _sample_desirability(world: SimWorld, origin: Vector2i, cat: int) -> float:
	match cat:
		Zones.Category.RESIDENTIAL:
			return world.desirability_r_layer.get_value(origin.x, origin.y)
		Zones.Category.COMMERCIAL:
			return world.desirability_c_layer.get_value(origin.x, origin.y)
		Zones.Category.INDUSTRIAL:
			return world.desirability_i_layer.get_value(origin.x, origin.y)
		_:
			return 0.0


static func _shuffle_deterministically(arr: Array[int], rng: RandomNumberGenerator) -> void:
	for i: int in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
