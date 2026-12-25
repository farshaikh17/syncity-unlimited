class_name TestOcV3_802SampleCitiesLoad
extends RefCounted
## Exercise the actual shipped snapshots. Each sample lists the features a year of play must preserve.

const DIRECTORY: String = "res://assets/showcase"
const FEATURES: Dictionary = {
	"sample_residential.city": {
		"services": {"park": 1},
		"utilities": {"wind_turbine": 3, "water_tower": 2},
		"zones": [Zones.Type.RESIDENTIAL_LOW, Zones.Type.COMMERCIAL_LOW, Zones.Type.INDUSTRIAL_LOW],
	},
}


static func run(assert_fn: Callable) -> void:
	var paths: PackedStringArray = DirAccess.get_files_at(DIRECTORY)
	for name: String in FEATURES:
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
	for month: int in range(1, 13):
		world.tick(30)
		assert_fn.call(world.month_count == original_month + month, "%s advances through month %d" % [label, month])
		assert_fn.call(world.demand_model.pop_total > 0 and world.funds > 0 and not world.budget.bankruptcy_triggered,
			"%s remains populated and solvent in month %d (%d people, $%d)" % [label, month, world.demand_model.pop_total, world.funds])
	assert_fn.call(world.road_graph.road_tiles == roads, label + " keeps its road network after a year")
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
