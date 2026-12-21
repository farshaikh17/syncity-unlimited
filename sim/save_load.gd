class_name SaveLoad
extends RefCounted
## JSON v1 save/load serialization with base64 layers preserving exact state_hash() (§13).

const SAVE_VERSION: int = 1


static func save_to_dict(world: SimWorld) -> Dictionary:
	var layers: Dictionary = {
		"zone": Marshalls.raw_to_base64(world.zone_layer.to_bytes()),
		"land_value": Marshalls.raw_to_base64(world.land_value_layer.to_bytes()),
		"pollution_air": Marshalls.raw_to_base64(world.pollution_air_layer.to_bytes()),
		"crime": Marshalls.raw_to_base64(world.crime_layer.to_bytes()),
		"desirability_r": Marshalls.raw_to_base64(world.desirability_r_layer.to_bytes()),
		"desirability_c": Marshalls.raw_to_base64(world.desirability_c_layer.to_bytes()),
		"desirability_i": Marshalls.raw_to_base64(world.desirability_i_layer.to_bytes()),
		"terrain": Marshalls.raw_to_base64(world.terrain.to_bytes()),
		"roads": Marshalls.raw_to_base64(world.road_graph.tile_layer.to_bytes()),
		"lots_grid": Marshalls.raw_to_base64(world.lot_subdivider.to_bytes()),
		"buildings_grid": Marshalls.raw_to_base64(world.tile_to_building.to_byte_array()),
		"power_lines": Marshalls.raw_to_base64(world.utilities.power_lines.to_bytes()),
		"water_pipes": Marshalls.raw_to_base64(world.utilities.water_pipes.to_bytes()),
		"power": Marshalls.raw_to_base64(world.utilities.power_layer.to_bytes()),
		"water": Marshalls.raw_to_base64(world.utilities.water_layer.to_bytes()),
		"utilities_grid": Marshalls.raw_to_base64(world.utilities.tile_to_utility.to_byte_array()),
		"services_grid": Marshalls.raw_to_base64(world.services.tile_to_service.to_byte_array()),
	}

	var taxes: Dictionary = {}
	for cat_v: Variant in world.demand_model.tax_rates.keys():
		taxes[str(cat_v)] = (world.demand_model.tax_rates[cat_v] as Array).duplicate()

	return {
		"version": SAVE_VERSION,
		"seed": world.seed_value,
		"width": world.width,
		"height": world.height,
		"tick": world.tick_count,
		"month": world.month_count,
		"funds": world.funds,
		"rng_state_b64": Marshalls.raw_to_base64(var_to_bytes(world.rng.state)),
		"layers": layers,
		"lots": _serialize_dict_with_vec2i(world.lot_subdivider.lots),
		"next_lot_id": world.lot_subdivider.get_next_id(),
		"buildings": _serialize_dict_with_vec2i(world.buildings),
		"next_building_id": world.get_next_building_id(),
		"utility_buildings": _serialize_dict_with_vec2i(world.utilities.utility_buildings),
		"next_utility_id": world.utilities.get_next_id(),
		"service_buildings": _serialize_dict_with_vec2i(world.services.service_buildings),
		"next_service_id": world.services.get_next_id(),
		"taxes": taxes,
		"budget": {
			"last_tax_income": world.budget.last_tax_income,
			"last_road_upkeep": world.budget.last_road_upkeep,
			"last_utility_upkeep": world.budget.last_utility_upkeep,
			"last_service_upkeep": world.budget.last_service_upkeep,
			"last_net": world.budget.last_net,
			"months_in_bankruptcy": world.budget.months_in_bankruptcy,
			"bankruptcy_enabled": world.budget.bankruptcy_enabled,
			"bankruptcy_triggered": world.budget.bankruptcy_triggered,
		},
		"milestones": {
			"unlocked_milestones": world.milestones.unlocked_milestones.duplicate(),
			"enforce_unlocks": world.milestones.enforce_unlocks,
			"current_name": world.milestones.current_name,
		},
	}


static func load_from_dict(data: Dictionary) -> SimWorld:
	var p_seed: int = int(data.get("seed", 1))
	var w: int = int(data.get("width", 256))
	var h: int = int(data.get("height", 256))
	var world: SimWorld = SimWorld.new(p_seed, w, h)
	world.tick_count = int(data.get("tick", 0))
	world.month_count = int(data.get("month", 0))
	world.funds = int(data.get("funds", 0))

	var rng_bytes: PackedByteArray = Marshalls.base64_to_raw(str(data.get("rng_state_b64", "")))
	if not rng_bytes.is_empty():
		world.rng.state = int(bytes_to_var(rng_bytes))

	var layers: Dictionary = data.get("layers", {}) as Dictionary
	world.zone_layer.from_bytes(Marshalls.base64_to_raw(str(layers.get("zone", ""))))
	world.land_value_layer.from_bytes(Marshalls.base64_to_raw(str(layers.get("land_value", ""))))
	world.pollution_air_layer.from_bytes(Marshalls.base64_to_raw(str(layers.get("pollution_air", ""))))
	world.crime_layer.from_bytes(Marshalls.base64_to_raw(str(layers.get("crime", ""))))
	world.desirability_r_layer.from_bytes(Marshalls.base64_to_raw(str(layers.get("desirability_r", ""))))
	world.desirability_c_layer.from_bytes(Marshalls.base64_to_raw(str(layers.get("desirability_c", ""))))
	world.desirability_i_layer.from_bytes(Marshalls.base64_to_raw(str(layers.get("desirability_i", ""))))

	var t_bytes: PackedByteArray = Marshalls.base64_to_raw(str(layers.get("terrain", "")))
	if not t_bytes.is_empty():
		world.terrain.heights = t_bytes.to_float32_array()

	var r_bytes: PackedByteArray = Marshalls.base64_to_raw(str(layers.get("roads", "")))
	if not r_bytes.is_empty():
		world.road_graph.load_from_bytes(r_bytes)

	var lot_bytes: PackedByteArray = Marshalls.base64_to_raw(str(layers.get("lots_grid", "")))
	if not lot_bytes.is_empty():
		world.lot_subdivider.tile_to_lot = lot_bytes.to_int32_array()
	world.lot_subdivider.lots = _deserialize_dict_with_vec2i(data.get("lots", {}) as Dictionary)
	world.lot_subdivider.set_next_id(int(data.get("next_lot_id", 1)))

	var b_bytes: PackedByteArray = Marshalls.base64_to_raw(str(layers.get("buildings_grid", "")))
	if not b_bytes.is_empty():
		world.tile_to_building = b_bytes.to_int32_array()
	world.buildings = _deserialize_dict_with_vec2i(data.get("buildings", {}) as Dictionary)
	world.set_next_building_id(int(data.get("next_building_id", 1)))

	world.utilities.power_lines.from_bytes(Marshalls.base64_to_raw(str(layers.get("power_lines", ""))))
	world.utilities.water_pipes.from_bytes(Marshalls.base64_to_raw(str(layers.get("water_pipes", ""))))
	world.utilities.power_layer.from_bytes(Marshalls.base64_to_raw(str(layers.get("power", ""))))
	world.utilities.water_layer.from_bytes(Marshalls.base64_to_raw(str(layers.get("water", ""))))
	var u_bytes: PackedByteArray = Marshalls.base64_to_raw(str(layers.get("utilities_grid", "")))
	if not u_bytes.is_empty():
		world.utilities.tile_to_utility = u_bytes.to_int32_array()
	world.utilities.utility_buildings = _deserialize_dict_with_vec2i(data.get("utility_buildings", {}) as Dictionary)
	world.utilities.set_next_id(int(data.get("next_utility_id", 1)))

	var s_bytes: PackedByteArray = Marshalls.base64_to_raw(str(layers.get("services_grid", "")))
	if not s_bytes.is_empty():
		world.services.tile_to_service = s_bytes.to_int32_array()
	world.services.service_buildings = _deserialize_dict_with_vec2i(data.get("service_buildings", {}) as Dictionary)
	world.services.set_next_id(int(data.get("next_service_id", 1)))

	var taxes: Dictionary = data.get("taxes", {}) as Dictionary
	for cat_str: Variant in taxes.keys():
		var cat: int = int(str(cat_str))
		var arr: Array = taxes[cat_str] as Array
		for i: int in range(mini(3, arr.size())):
			world.demand_model.set_tax_rate(cat, i + 1, float(arr[i]))
	world.demand_model.recompute(world.buildings, world.tuning)

	var b_data: Dictionary = data.get("budget", {}) as Dictionary
	world.budget.last_tax_income = int(b_data.get("last_tax_income", 0))
	world.budget.last_road_upkeep = int(b_data.get("last_road_upkeep", 0))
	world.budget.last_utility_upkeep = int(b_data.get("last_utility_upkeep", 0))
	world.budget.last_service_upkeep = int(b_data.get("last_service_upkeep", 0))
	world.budget.last_net = int(b_data.get("last_net", 0))
	world.budget.months_in_bankruptcy = int(b_data.get("months_in_bankruptcy", 0))
	world.budget.bankruptcy_enabled = bool(b_data.get("bankruptcy_enabled", true))
	world.budget.bankruptcy_triggered = bool(b_data.get("bankruptcy_triggered", false))

	var m_data: Dictionary = data.get("milestones", {}) as Dictionary
	world.milestones.enforce_unlocks = bool(m_data.get("enforce_unlocks", true))
	world.milestones.unlocked_milestones.clear()
	world.milestones.unlocked_keys.clear()
	for mid_v: Variant in (m_data.get("unlocked_milestones", []) as Array):
		var mid: String = str(mid_v)
		world.milestones.unlocked_milestones.append(mid)
		for m: Dictionary in world.milestones.milestones:
			if str(m.get("id", "")) == mid:
				for k_v: Variant in (m.get("unlocks", []) as Array):
					world.milestones.unlocked_keys[str(k_v)] = true
	world.milestones.current_name = str(m_data.get("current_name", "Hamlet"))
	return world


static func save_to_file(world: SimWorld, path: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(save_to_dict(world)))
	return true


static func load_from_file(path: String) -> SimWorld:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	return load_from_dict(parsed as Dictionary)


static func _serialize_dict_with_vec2i(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k_v: Variant in src.keys():
		var item: Dictionary = (src[k_v] as Dictionary).duplicate(true)
		for fk_v: Variant in item.keys():
			if item[fk_v] is Vector2i:
				var vec: Vector2i = item[fk_v] as Vector2i
				item[fk_v] = {"__v2i": [vec.x, vec.y]}
		out[str(k_v)] = item
	return out


static func _deserialize_dict_with_vec2i(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k_v: Variant in src.keys():
		var item: Dictionary = (src[k_v] as Dictionary).duplicate(true)
		for fk_v: Variant in item.keys():
			var val: Variant = item[fk_v]
			if typeof(val) == TYPE_DICTIONARY and (val as Dictionary).has("__v2i"):
				var arr: Array = (val as Dictionary)["__v2i"] as Array
				item[fk_v] = Vector2i(int(arr[0]), int(arr[1]))
			elif typeof(val) == TYPE_FLOAT and String(fk_v) in ["id", "lot_id", "zone_type", "building_id", "zone_cat", "density", "tier", "residents", "jobs", "power_use", "water_use", "fail_months", "unemployed_months", "capacity", "upkeep", "radius_tiles"]:
				item[fk_v] = int(val)
		out[int(str(k_v))] = item
	return out
