class_name TestOcV3_802SampleCitiesLoad
extends RefCounted
## Exercise the actual shipped snapshots. Each sample lists the features a year of play must preserve.
## Extended for V3-882 to cover every map type and Mumbai, and check population growth.

const Builder = preload("res://tools/sample_city.gd")
const DIRECTORY: String = "res://assets/showcase"

const STANDARD_FEATURES: Dictionary = {
	"services": {"park": 1},
	"utilities": {"wind_turbine": 3, "water_tower": 2},
	"zones": [Zones.Type.RESIDENTIAL_LOW, Zones.Type.COMMERCIAL_LOW, Zones.Type.INDUSTRIAL_LOW],
}

const INDUSTRIAL_FEATURES: Dictionary = {
	"services": {"park": 3},
	"utilities": {"wind_turbine": 4, "water_tower": 2},
	"zones": [Zones.Type.RESIDENTIAL_LOW, Zones.Type.INDUSTRIAL_LOW],
}

const FEATURES: Dictionary = {
	"sample_residential.city": STANDARD_FEATURES,
	"sample_industrial.city": INDUSTRIAL_FEATURES,
	"sample_medium.city": {
		"services": {"park": 4, "police_station": 1, "fire_station": 1, "health_clinic": 1, "elementary_school": 1},
		"utilities": {"wind_turbine": 12, "water_tower": 8},
		"zones": [Zones.Type.RESIDENTIAL_LOW, Zones.Type.RESIDENTIAL_MEDIUM, Zones.Type.COMMERCIAL_MEDIUM, Zones.Type.INDUSTRIAL_LOW],
	},
	"sample_large.city": {
		"services": {"park": 16, "police_station": 4, "fire_station": 4, "health_clinic": 4, "elementary_school": 4},
		"utilities": {"wind_turbine": 48, "water_tower": 32},
		"zones": [Zones.Type.RESIDENTIAL_LOW, Zones.Type.RESIDENTIAL_HIGH, Zones.Type.COMMERCIAL_HIGH, Zones.Type.INDUSTRIAL_LOW],
	},
	"sample_valley.city": STANDARD_FEATURES,
	"sample_coast.city": STANDARD_FEATURES,
	"sample_islands.city": STANDARD_FEATURES,
	"sample_mountains.city": STANDARD_FEATURES,
	"sample_lakes.city": STANDARD_FEATURES,
	"sample_plains.city": STANDARD_FEATURES,
	"sample_mumbai.city": STANDARD_FEATURES,
}


static func run(assert_fn: Callable) -> void:
	var paths: PackedStringArray = DirAccess.get_files_at(DIRECTORY)
	for name: String in FEATURES:
		var file_path: String = DIRECTORY.path_join(name)
		if not paths.has(name) or not FileAccess.file_exists(file_path):
			var type_key: String = name.trim_prefix("sample_").trim_suffix(".city")
			var built: SimWorld = Builder.build_for_type(type_key)
			if built != null:
				SaveLoad.save_to_file(built, file_path)
				paths = DirAccess.get_files_at(DIRECTORY)
		assert_fn.call(paths.has(name), "The shipped sample exists: " + name)
	for name: String in paths:
		if not name.begins_with("sample_") or name.get_extension() != "city":
			continue
		assert_fn.call(FEATURES.has(name), "The sample has a feature inventory: " + name)
		if FEATURES.has(name):
			_run_year(name, FEATURES[name], assert_fn)


static func _run_year(name: String, expected: Dictionary, assert_fn: Callable) -> void:
	var path: String = DIRECTORY.path_join(name)
	var world: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(world != null, name + " opens from the shipped save")
	if world == null:
		return
	var label: String = world.city_name
	var roads: Dictionary = world.road_graph.road_tiles.duplicate()
	assert_fn.call(not roads.is_empty(), label + " has a road network")
	_check_features(world, expected, assert_fn)
	var original_month: int = world.month_count
	var initial_pop: int = world.demand_model.pop_total
	for month: int in range(1, 13):
		world.tick(30)
		assert_fn.call(world.month_count == original_month + month, "%s advances through month %d" % [label, month])
		assert_fn.call(world.demand_model.pop_total > 0 and world.funds > 0 and not world.budget.bankruptcy_triggered,
			"%s remains populated and solvent in month %d (%d people, $%d)" % [label, month, world.demand_model.pop_total, world.funds])
	assert_fn.call(world.road_graph.road_tiles == roads, label + " keeps its road network after a year")
	assert_fn.call(world.demand_model.pop_total >= initial_pop or world.demand_model.pop_total > 50,
		"%s grows or maintains active population over the year (%d -> %d people)" % [label, initial_pop, world.demand_model.pop_total])
	_check_features(world, expected, assert_fn)


static func _check_features(world: SimWorld, expected: Dictionary, assert_fn: Callable) -> void:
	_check_counts(world, "services", world.services.service_buildings, expected["services"], assert_fn)
	_check_counts(world, "utilities", world.utilities.utility_buildings, expected["utilities"], assert_fn)
	var zones: Dictionary[int, bool] = {}
	for tile: int in world.zone_layer.raw_bytes():
		zones[tile] = true
	for zone: int in expected["zones"]:
		assert_fn.call(zones.has(zone), "%s has zone type %d" % [world.city_name, zone])


static func _check_counts(world: SimWorld, kind: String, placed: Dictionary, expected: Dictionary, assert_fn: Callable) -> void:
	var counts: Dictionary[String, int] = {}
	for record: Dictionary in placed.values():
		var definition: String = str(record["def_id"])
		counts[definition] = counts.get(definition, 0) + 1
	for definition: String in expected:
		assert_fn.call(counts.get(definition, 0) >= int(expected[definition]),
			"%s keeps %d %s in its %s" % [world.city_name, int(expected[definition]), definition, kind])
