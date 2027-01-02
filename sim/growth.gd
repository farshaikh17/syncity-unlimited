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
	var candidates: Array[int] = pick_lots(world)
	finish_growth(world, grow_lots(world, candidates, 0, candidates.size()))


## The lots that get a chance to grow this month, in a random order.
static func pick_lots(world: SimWorld) -> Array[int]:
	var growth_cfg: Dictionary = world.tuning.get("growth", {}) as Dictionary
	var max_lots: int = int(growth_cfg.get("max_lots_per_month", 200))
	var candidates: Array[int] = []
	var empty: Dictionary = {Zones.Category.RESIDENTIAL: 0, Zones.Category.COMMERCIAL: 0, Zones.Category.INDUSTRIAL: 0}
	var big_industry: bool = false
	for lid_v: Variant in world.lot_subdivider.lots.keys():
		var lid: int = int(lid_v)
		candidates.append(lid)
		var lot: Dictionary = world.lot_subdivider.lots[lid] as Dictionary
		if Zones.category_of(int(lot["zone_type"])) == Zones.Category.INDUSTRIAL and Zones.density_of(int(lot["zone_type"])) != Zones.Density.LOW:
			big_industry = true
		if int(lot.get("building_id", -1)) < 0:
			var cat: int = Zones.category_of(int(lot["zone_type"]))
			empty[cat] = int(empty.get(cat, 0)) + 1
	world.demand_model.empty_plots = empty
	# Heavy industry and laboratories only go on medium or dense industrial land. Without it their share of the wished-for jobs
	# would never be built, and a farm town would stop growing far below its own work.
	world.demand_model.blocked_kinds = {} if big_industry else {"heavy": true, "high_tech": true}
	candidates.sort()
	_shuffle_deterministically(candidates, world.rng)
	world.utilities.growth_waits.clear()
	# A share of the plots each month, so a new street fills over some months and can be watched growing.
	var shares: Array = growth_cfg.get("share_by_speed", [0.12, 0.4, 1.0]) as Array
	var share: float = float(shares[clampi(world.options.growth, 0, 2)])
	var most: int = max_lots
	match world.options.growth:
		0:
			most = maxi(1, max_lots / 4)
		2:
			most = max_lots * 2
	# A share of the plots each month, so a large new street fills over some
	# months and can be watched growing. Tiny zonings fill at once instead of
	# being starved to one candidate per month (ceili(2 * 0.12) == 1, so a
	# two-lot street would take months on Low speed).
	var wanted: int = ceili(float(candidates.size()) * share)
	if candidates.size() <= 4:
		wanted = candidates.size()
	candidates.resize(mini(most, maxi(1, wanted)))
	return candidates


## Tries a share of the picked lots. Returns true when anything was built.
static func grow_lots(world: SimWorld, candidates: Array[int], first: int, last: int) -> bool:
	var desir_cfg: Dictionary = world.tuning.get("desirability", {}) as Dictionary
	var need_hw: bool = CityStart.requires_highway_connection(world)
	var hw_reach: Dictionary = CityStart.reachable_from_highway(world) if need_hw else {}
	var grew: bool = false
	world.utilities.measure_growth_room(world)
	for i: int in range(first, last):
		var lid: int = candidates[i]
		if not world.lot_subdivider.lots.has(lid):
			continue
		var lot: Dictionary = world.lot_subdivider.lots[lid] as Dictionary
		if _try_grow_lot(world, lot, desir_cfg, need_hw, hw_reach):
			grew = true
	return grew


## New buildings need power and water.
static func finish_growth(world: SimWorld, grew: bool) -> void:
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
	# Looks only at the tiles of each work zone, because going through a big map tile by tile is slow.
	for zone: int in range(256):
		var cat: Zones.Category = Zones.category_of(zone)
		if cat != Zones.Category.COMMERCIAL and cat != Zones.Category.INDUSTRIAL:
			continue
		var i: int = z_bytes.find(zone)
		while i >= 0 and i < total:
			if p_bytes[i] != 0:
				return true
			i = z_bytes.find(zone, i + 1)
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if bool(b.get("abandoned", false)) or not bool(b.get("has_power", true)):
			continue
		var b_cat: int = int(b.get("zone_cat", Zones.Category.NONE))
		if b_cat == Zones.Category.COMMERCIAL or b_cat == Zones.Category.INDUSTRIAL:
			return true
	return false


static func _evaluate_existing_buildings(world: SimWorld, desir_cfg: Dictionary, abandon_months: int, recovery_months: int, grace_months: int, keys: Array, start_idx: int, end_idx: int) -> void:
	# A few people between jobs is normal; homes only empty when the city as a whole is short of work.
	var jobless_share: float = float(world.traffic.unemployed_workers) / float(maxi(1, world.traffic.total_workers))
	var unemp_enforced: bool = jobless_share > float((world.tuning.get("growth", {}) as Dictionary).get("normal_unemployment", 0.08))
	unemp_enforced = unemp_enforced and ((world.month_count >= grace_months) or has_powered_job_zone(world))
	var active_workers: int = 0
	var active_jobs: int = 0
	for b_v: Variant in world.buildings.values():
		var bs: Dictionary = b_v as Dictionary
		if bool(bs.get("abandoned", false)):
			continue
		var b_cat: int = int(bs.get("zone_cat", Zones.Category.NONE))
		if b_cat == Zones.Category.RESIDENTIAL:
			active_workers += world.aging.workers_at(bs, world.tuning)
		else:
			active_jobs += int(bs.get("jobs", 0))
	# Families return only while there are free jobs, and only as many leave as there are people without work. Without these two
	# limits a town keeps emptying and refilling all at once.
	var free_jobs: float = active_jobs + world.demand_model.landmark_jobs - active_workers
	var may_leave: float = maxf(0.0, float(world.traffic.unemployed_workers)) * 0.5

	var moving: MovingOut = MovingOut.new(world)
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
		ok = ok and desir >= req_desir and not world.goods.cut_off.has(bid)

		var tower_cfg: Dictionary = world.tuning.get("growth", {}) as Dictionary
		var is_tower: bool = density >= 3 and cat != Zones.Category.INDUSTRIAL
		var tower_ok: bool = true
		var decline_cause: String = ""
		if is_tower:
			var tower_req_desir: float = _required_desirability(density, 1, desir_cfg, crowding(world)) - float(tower_cfg.get("tower_keep_margin", 35.0))
			var carried: int = TransportCarry.max_density(world, b)
			var tier_d: float = world.demand_model.get_tier_demand(cat, int(b.get("tier", 1)))
			var cat_d: float = world.demand_model.raw_r if cat == Zones.Category.RESIDENTIAL else world.demand_model.raw_c
			if desir < tower_req_desir:
				tower_ok = false
				decline_cause = "low_land_value"
			elif carried < density:
				tower_ok = false
				decline_cause = "traffic_jammed" if carried == 1 else "needs_transit"
			elif tier_d < float(tower_cfg.get("tower_min_demand", -10.0)) and cat_d <= 0.0:
				tower_ok = false
				decline_cause = "no_demand"

		# A tower already standing in an older city keeps going until it has once met the new conditions,
		# so that loading an old or ready-built city does not empty it.
		if is_tower and bool(b.get("tower_grace", false)):
			if tower_ok:
				b.erase("tower_grace")
			tower_ok = true

		if bool(b.get("abandoned", false)):
			var prospective: int = int(b.get("resident_capacity", b["residents"]))
			var tier: int = int(b.get("tier", 1))
			if cat == Zones.Category.RESIDENTIAL:
				prospective = world.policies.stamp_arrivals(tier, prospective)
			var arrivals: Dictionary = world.aging.newcomers(prospective)
			var returning_workers: int = world.aging.workers(int(arrivals["adults"]))
			var jobs_ok: bool = (cat != Zones.Category.RESIDENTIAL) or (not unemp_enforced) or free_jobs >= returning_workers * 0.5
			b["fed_up"] = moving.is_fed_up(b)
			if ok and jobs_ok and not bool(b["fed_up"]) and (not is_tower or tower_ok):
				var rec: int = int(b.get("recovery_months", 0)) + 1
				b["recovery_months"] = rec
				if rec >= recovery_months:
					b["abandoned"] = false
					b["declining"] = false
					b["decline_months"] = 0
					b.erase("decline_reason")
					b.erase("abandon_reason")
					b.erase("damaged")
					if cat == Zones.Category.RESIDENTIAL:
						world.aging.set_mix(b, arrivals)
						world.policies.record_stamp_arrivals(tier, AgingSystem.headcount(arrivals))
						free_jobs -= returning_workers
					b["fail_months"] = 0
					b["unemployed_months"] = 0
					b["recovery_months"] = 0
					b["empty_months"] = 0
					b["unemployed_ratio"] = 0.0
					b["fed_up_months"] = 0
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
				may_leave -= world.aging.workers_at(b, world.tuning)
				world.aging.vacate(b)
				b["abandoned"] = true
				b["recovery_months"] = 0
				world.traffic.dirty = true
				world.services.dirty = true
				world.building_state_changed.emit(bid)
				continue
		var fed_up: bool = moving.is_fed_up(b)
		if fed_up or b.has("fed_up"):
			b["fed_up"] = fed_up
			b["fed_up_months"] = int(b.get("fed_up_months", 0)) + 1 if fed_up else 0
		if fed_up and int(b["fed_up_months"]) >= MovingOut.months_until_leaving(origin, abandon_months):
			world.aging.vacate(b)
			b["abandoned"] = true
			b["recovery_months"] = 0
			world.traffic.dirty = true
			world.services.dirty = true
			world.building_state_changed.emit(bid)
			continue
		if is_tower and not tower_ok:
			# Tower conditions (land value, demand, transport) do not allow this tower to thrive.
			# Step 1: Decline. If tier > 1, filter down in wealth tier first.
			var current_tier: int = int(b.get("tier", 1))
			if current_tier > 1:
				var target_tier: int = current_tier - 1
				var b_sz: Vector2i = b["size"] as Vector2i if b["size"] is Vector2i else Vector2i.ONE
				var new_def: Dictionary = world.building_registry.find_best_match(cat, density, target_tier, b_sz, world.rng, str(b.get("kind", "")), int(b.get("stage", 8)))
				if not new_def.is_empty():
					b["tier"] = target_tier
					b["def_id"] = str(new_def["id"])
					b["name"] = str(new_def.get("name", new_def["id"]))
					if new_def.has("residents"):
						b["resident_capacity"] = int(new_def["residents"])
						if int(b["residents"]) > int(b["resident_capacity"]):
							_shrink_residents(world, b, int(b["resident_capacity"]))
					if new_def.has("jobs"):
						b["jobs"] = int(new_def["jobs"])
			b["declining"] = true
			b["decline_reason"] = decline_cause
			var d_months: int = int(b.get("decline_months", 0)) + 1
			b["decline_months"] = d_months
			if cat == Zones.Category.RESIDENTIAL:
				var res: int = int(b.get("residents", 0))
				var leaving: int = maxi(1, res / 4)
				_shrink_residents(world, b, maxi(0, res - leaving))
				world.traffic.dirty = true
			elif int(b.get("jobs", 0)) > 0:
				var j: int = int(b.get("jobs", 0))
				var leaving_jobs: int = maxi(1, j / 4)
				b["jobs"] = maxi(0, j - leaving_jobs)
				world.traffic.dirty = true

			if d_months >= abandon_months:
				world.aging.vacate(b)
				b["abandoned"] = true
				b["declining"] = false
				b["recovery_months"] = 0
				b["abandon_reason"] = decline_cause
				world.traffic.dirty = true
				world.services.dirty = true
				world.building_state_changed.emit(bid)
				continue
		elif is_tower and bool(b.get("declining", false)):
			b["declining"] = false
			b["decline_months"] = 0
			b.erase("decline_reason")
			world.building_state_changed.emit(bid)

		if ok:
			b["fail_months"] = 0
			# A home with spare rooms can take newcomers even when there is no empty lot to develop.
			if cat == Zones.Category.RESIDENTIAL and not fed_up and not bool(b.get("declining", false)) and free_jobs > 0.0 and world.demand_model.raw_r > 0.0:
				var room: int = int(b.get("resident_capacity", b["residents"])) - int(b["residents"])
				var tier: int = int(b.get("tier", 1))
				var arrivals: int = world.policies.stamp_arrivals(tier, mini(room, floori(free_jobs)))
				if arrivals > 0 and float(b.get("unemployed_ratio", 0.0)) <= 0.5:
					var workers_before: int = world.aging.workers_at(b, world.tuning)
					world.aging.add_newcomers(bid, arrivals)
					world.policies.record_stamp_arrivals(tier, arrivals)
					b["residents"] += arrivals
					var jobs_used: int = world.aging.workers_at(b, world.tuning) - workers_before
					free_jobs -= jobs_used
					world.traffic.dirty = world.traffic.dirty or jobs_used > 0
					world.services.dirty = true
		else:
			var fails: int = int(b.get("fail_months", 0)) + 1
			b["fail_months"] = fails
			if fails >= abandon_months:
				world.aging.vacate(b)
				b["abandoned"] = true
				b["recovery_months"] = 0
				world.traffic.dirty = true
				world.services.dirty = true
				world.building_state_changed.emit(bid)


## Remove departing residents from the actual cohorts, preserving proportions and exact headcount.
static func _shrink_residents(world: SimWorld, b: Dictionary, remaining: int) -> void:
	var mix: Dictionary = world.aging.ages.get(int(b["id"]), {}) as Dictionary
	var total: int = AgingSystem.headcount(mix) if not mix.is_empty() else 0
	if total < remaining or total <= 0:
		world.aging.set_mix(b, world.aging.split_residents(remaining))
		return
	var kept: Dictionary = {}
	var cumulative: int = 0
	var assigned: int = 0
	for group: String in AgingSystem.GROUPS:
		cumulative += int(mix.get(group, 0))
		var through: int = roundi(float(cumulative) * remaining / total)
		kept[group] = through - assigned
		assigned = through
	world.aging.set_mix(b, kept)


## Shared, read-only site gates for both actual growth and the inspection screen.
static func site_blocker(world: SimWorld, lot: Dictionary) -> String:
	if bool(lot.get("zoning_mismatch", false)):
		return "zoning_mismatch"
	var z_type: int = int(lot["zone_type"])
	var origin: Vector2i = lot["origin"] as Vector2i
	var density: int = world.wide.districts.cap_density(origin, Zones.density_of(z_type))
	if Zones.category_of(z_type) == Zones.Category.NONE or density <= 0:
		return "zoning"
	if not world.lot_subdivider.lot_touches_road(lot, world.road_graph):
		return "road"
	if not world.lot_has_power(origin):
		return "power"
	if density >= 2 and not world.lot_has_water(origin):
		return "water"
	return ""


static func _try_grow_lot(world: SimWorld, lot: Dictionary, desir_cfg: Dictionary, need_hw: bool = false, hw_reach: Dictionary = {}) -> bool:
	if not site_blocker(world, lot).is_empty():
		return false
	if need_hw and not CityStart.lot_reaches_highway(world, lot, hw_reach):
		return false
	var z_type: int = int(lot["zone_type"])
	var cat: int = Zones.category_of(z_type)
	var origin: Vector2i = lot["origin"] as Vector2i
	var target_density: int = world.wide.districts.cap_density(origin, Zones.density_of(z_type))

	var desir: float = _sample_desirability(world, origin, cat)
	# Where people lived before a fire they come back sooner than they would settle on bare land; without this, towns slowly wear away.
	if bool(lot.get("settled", false)) and int(lot.get("building_id", -1)) < 0:
		desir += float(desir_cfg.get("rebuild_bonus", 15.0))
	var existing: Dictionary = {}
	var existing_bid: int = int(lot.get("building_id", -1))
	if existing_bid >= 0 and world.buildings.has(existing_bid):
		# A protected old building is never pulled down to build something else.
		if world.heritage.is_protected(existing_bid):
			return false
		existing = world.buildings[existing_bid] as Dictionary
		if bool(existing.get("abandoned", false)):
			# Long-empty buildings are torn down and replaced by whatever suits the area now.
			if int(existing.get("empty_months", 0)) < int((world.tuning.get("growth", {}) as Dictionary).get("redevelop_months", 6)):
				return false
			existing = {}
	if existing.is_empty() and MovingOut.has_had_enough(world, cat, origin, MovingOut.tax_at(world, origin, MovingOut.average_tax(world, cat))):
		return false

	var max_stage: int = max_stage_now(world)
	# Dense only where roads and transit can carry it. What already stands keeps its density.
	if cat != Zones.Category.INDUSTRIAL and target_density >= 2:
		var standing: int = 1 if existing.is_empty() else int(existing["density"])
		target_density = mini(target_density, maxi(standing, TransportCarry.max_density(world, lot)))
	# A zone says how dense a street may become. Until the area is good enough for that, smaller buildings make a start.
	var lowest: int = 1 if existing.is_empty() else int(existing["density"])
	# Near the sights a hotel can be worth more than another shop, when visitors have nowhere to sleep.
	if cat == Zones.Category.COMMERCIAL and desir >= _required_desirability(target_density, 1, desir_cfg, crowding(world)) * float(desir_cfg.get("commerce_ease", 0.75)) and Hotels.try_open(world, lot, target_density, existing, max_stage):
		return true
	for density: int in range(target_density, lowest - 1, -1):
		for wish: Dictionary in _wishes(world, cat, origin, desir, density, desir_cfg):
			if _build_wish(world, lot, cat, density, wish, existing, max_stage):
				return true
	return false


## How large buildings may get now: hamlets have houses, only big cities have a skyline.
static func max_stage_now(world: SimWorld) -> int:
	var steps: Array = (world.tuning.get("growth", {}) as Dictionary).get("stage_population", []) as Array
	if steps.is_empty() or not world.milestones.enforce_unlocks:
		return 8
	var stage: int = 1
	for i: int in range(steps.size()):
		if float(world.demand_model.pop_total) >= float(steps[i]):
			stage = i + 1
	return stage


## What could be built here, best first: {"kind", "tier"}. Empty when nobody wants to come.
static func _wishes(world: SimWorld, cat: int, origin: Vector2i, desir: float, density: int, cfg: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var demand: DemandModel = world.demand_model
	var best_tier: int = 0
	# Shops and offices follow the traffic, so they need a less lovely spot than homes do.
	var ease: float = float(cfg.get("commerce_ease", 0.75)) if cat == Zones.Category.COMMERCIAL else 1.0
	var crowded: float = crowding(world)
	for t: int in range(3, 0, -1):
		if desir >= _required_desirability(density, t, cfg, crowded) * ease and demand.get_tier_demand(cat, t) > 0.0:
			best_tier = t
			break
	if cat == Zones.Category.RESIDENTIAL:
		if best_tier > 0:
			out.append({"kind": "", "tier": best_tier})
		return out
	var kinds: Array[String] = DemandModel.KINDS_C.duplicate() if cat == Zones.Category.COMMERCIAL else DemandModel.KINDS_I.duplicate()
	kinds.sort_custom(func(a: String, b: String) -> bool: return demand.get_kind_demand(a) > demand.get_kind_demand(b))
	for kind: String in kinds:
		if demand.get_kind_demand(kind) <= 0.0:
			break
		if cat == Zones.Category.COMMERCIAL:
			if best_tier > 0:
				# Offices exist only for the two better-paid levels; the first of them opens in ordinary streets too.
				out.append({"kind": kind, "tier": maxi(2, best_tier) if kind == "offices" else best_tier})
		elif _industry_fits(world, kind, origin, density):
			out.append({"kind": kind, "tier": 3 if kind == "high_tech" else world.rng.randi_range(1, 2)})
	return out


## Industry looks at the place, not at how pretty it is: farms want clean, cheap land, laboratories want schooled people.
static func _industry_fits(world: SimWorld, kind: String, origin: Vector2i, density: int, record_wait: bool = true) -> bool:
	var air: float = world.pollution_air_layer.get_value(origin.x, origin.y)
	match kind:
		"farming":
			return density == 1 and air < 30.0 and world.land_value_layer.get_value(origin.x, origin.y) < 110.0
		"high_tech":
			if density < 2 or world.civics.education < 40.0:
				return false
			if record_wait and air >= 70.0 and world.demand_model.get_kind_demand(kind) >= 100.0 and not world.utilities.growth_waits.has("clean_air"):
				world.utilities.growth_waits.append("clean_air")
			return air < 70.0
		"heavy":
			return density >= 2
		_:
			return true


static func _build_wish(world: SimWorld, lot: Dictionary, cat: int, density: int, wish: Dictionary, existing: Dictionary, max_stage: int) -> bool:
	var kind: String = str(wish["kind"])
	var tier: int = int(wish["tier"])
	var lot_sz: Vector2i = lot["size"] as Vector2i
	var def: Dictionary = world.building_registry.find_best_match(cat, density, tier, lot_sz, world.rng, kind, max_stage)
	var people_now: int = int(existing.get("residents", 0)) + int(existing.get("jobs", 0))
	var good: bool = not def.is_empty() and _is_step_up(def, existing, people_now)
	# A bigger building can take over the plots beside it once the city is ready for it.
	if density >= 2 and lot_sz.x < density + 1 and world.rng.randf() < 0.25:
		var bigger: int = _try_merge(world, lot, cat, density, tier, kind, max_stage, def)
		if bigger >= 0:
			return true
	if not good or not _has_supply(world, def, existing):
		return false
	# Within one zone type the city renews itself bit by bit, not all in one month.
	if not existing.is_empty() and int(def["density"]) == int(existing["density"]) and world.rng.randf() < 0.6:
		return false
	_replace(world, int(lot["id"]), cat, def, existing)
	return true


## Rebuilding never shrinks the town: a lived-in lot is only replaced by something better that holds at least as many people.
static func _is_step_up(def: Dictionary, existing: Dictionary, people_now: int) -> bool:
	if existing.is_empty():
		return true
	if int(def.get("residents", 0)) + int(def.get("jobs", 0)) < people_now:
		return false
	if int(def["density"]) != int(existing["density"]):
		return int(def["density"]) > int(existing["density"])
	return int(def.get("stage", 1)) > int(existing.get("stage", 1)) or (int(def.get("stage", 1)) == int(existing.get("stage", 1)) and int(def["tier"]) > int(existing["tier"]))


static func _extra_use(what: String, def: Dictionary, existing: Dictionary) -> int:
	return int(def.get(what + "_use", 1)) - int(existing.get(what + "_use", 0))


## Nobody builds a house that would sit in the dark. Without this a small town fills up at once, and half of it is then given up.
static func supply_blocker(world: SimWorld, def: Dictionary, existing: Dictionary) -> String:
	for what: String in ["power", "water"]:
		if what == "water" and int(def.get("density", 1)) < 2:
			continue
		var extra: int = _extra_use(what, def, existing)
		if extra > 0 and extra > int(world.utilities.growth_room[what]):
			return what
	return ""


static func _has_supply(world: SimWorld, def: Dictionary, existing: Dictionary) -> bool:
	var shortage: String = supply_blocker(world, def, existing)
	if shortage.is_empty():
		return true
	if not world.utilities.growth_waits.has(shortage):
		world.utilities.growth_waits.append(shortage)
	return false


static func _replace(world: SimWorld, lot_id: int, cat: int, def: Dictionary, existing: Dictionary, household: Dictionary = {}) -> void:
	if not existing.is_empty() and not bool(existing.get("abandoned", false)):
		AgingSystem.add_mix(household, world.aging.ages.get(int(existing["id"]), {}))
		_count(world, cat, existing, -1)
	var arrivals: int = 0
	var tier: int = int(def.get("tier", 1))
	if cat == Zones.Category.RESIDENTIAL:
		var room: int = maxi(0, int(def["residents"]) - AgingSystem.headcount(household))
		arrivals = world.policies.stamp_arrivals(tier, room)
		AgingSystem.add_mix(household, world.aging.newcomers(arrivals))
	var bid: int = world.spawn_building(lot_id, def, false, household)
	if cat == Zones.Category.RESIDENTIAL and bid >= 0:
		world.policies.record_stamp_arrivals(tier, arrivals)
	for what: String in ["power", "water"]:
		world.utilities.growth_room[what] = int(world.utilities.growth_room[what]) - _extra_use(what, def, existing)
	_count(world, cat, world.buildings[bid], 1)


static func _count(world: SimWorld, cat: int, b: Dictionary, sign_i: int) -> void:
	var workers: int = world.aging.workers_at(b, world.tuning) if cat == Zones.Category.RESIDENTIAL else 0
	world.demand_model.apply_building_delta(cat, int(b.get("tier", 1)), sign_i * int(b.get("residents", 0)),
		sign_i * int(b.get("jobs", 0)), world.tuning, false, str(b.get("kind", "")), sign_i * workers)


## Joins the plots around this one into a larger square one for a bigger building. Returns the new lot, or -1.
static func _try_merge(world: SimWorld, lot: Dictionary, cat: int, density: int, tier: int, kind: String, max_stage: int, fits_now: Dictionary) -> int:
	var side_now: int = mini((lot["size"] as Vector2i).x, (lot["size"] as Vector2i).y)
	for side: int in range(density + 1, side_now, -1):
		var def: Dictionary = world.building_registry.find_best_match(cat, density, tier, Vector2i(side, side), world.rng, kind, max_stage)
		if def.is_empty() or int((def["size"] as Array)[0]) != side or int(def["density"]) != density:
			continue
		if int(def.get("stage", 1)) <= int(fits_now.get("stage", 0)):
			continue
		var rect: Rect2i = world.lot_subdivider.find_merge_rect(lot, side)
		var cut: bool = not rect.has_area()
		if cut:
			rect = world.lot_subdivider.find_merge_rect(lot, side, true)
		if not rect.has_area():
			continue
		if not _has_supply(world, def, {}):
			continue
		var lost: int = 0
		var inner: Array[int] = world.lot_subdivider.lots_inside(rect)
		if inner.any(func(lid: int) -> bool: return world.heritage.is_protected(int((world.lot_subdivider.lots[lid] as Dictionary)["building_id"]))):
			continue
		for lid: int in inner:
			var b: Dictionary = world.buildings.get(int((world.lot_subdivider.lots[lid] as Dictionary)["building_id"]), {}) as Dictionary
			if not b.is_empty() and not bool(b.get("abandoned", false)):
				lost += int(b["residents"]) + int(b["jobs"])
		if float(lost) * 1.4 > float(int(def["residents"]) + int(def["jobs"])):
			continue
		var household: Dictionary = {}
		for lid: int in inner:
			var bid: int = int((world.lot_subdivider.lots[lid] as Dictionary)["building_id"])
			if world.buildings.has(bid):
				var old_b: Dictionary = world.buildings[bid] as Dictionary
				if not bool(old_b.get("abandoned", false)):
					AgingSystem.add_mix(household, world.aging.ages.get(bid, {}))
					_count(world, cat, old_b, -1)
				world.remove_building(bid, false)
		var new_id: int = world.lot_subdivider.merge(rect, lot)
		_replace(world, new_id, cat, def, {}, household)
		# Corners of plots that were cut become small plots of their own, and the yards behind find a new owner.
		if cut:
			world._refresh_lots_in_rect(rect)
		else:
			world.lot_subdivider.update_yards(rect.grow(LotSubdivider.YARD_DEPTH), world.zone_layer, world.road_graph, world.terrain)
		return new_id
	return -1


## 0 in a town, 1 in a metropolis. Where many people want to live, they accept flats and towers in streets that are not special.
static func crowding(world: SimWorld) -> float:
	var steps: Array = (world.tuning.get("growth", {}) as Dictionary).get("crowding_population", [8000, 60000]) as Array
	return clampf((float(world.demand_model.pop_total) - float(steps[0])) / maxf(1.0, float(steps[1]) - float(steps[0])), 0.0, 1.0)


static func _required_desirability(density: int, tier: int, cfg: Dictionary, crowded: float = 0.0) -> float:
	var low: float = float(cfg.get("low_threshold", 40.0))
	var base: float = low
	if density == 2:
		base = float(cfg.get("medium_threshold", 90.0))
	elif density >= 3:
		base = float(cfg.get("high_threshold", 140.0))
	base = lerpf(base, low + (base - low) * float(cfg.get("crowded_share", 0.35)), crowded)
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
