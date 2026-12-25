class_name TestDams
extends RefCounted
## Dams, floods and geothermal (V3-703): the terrain has one water level with rivers at sea
# level, so there is no height difference to reservoir behind a dam yet; geothermal is a clean
# power plant.

static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	return world


static func run(assert_fn: Callable) -> void:
	_geothermal(assert_fn)
	_cards(assert_fn)
	_milestones(assert_fn)
	_model(assert_fn)
	_dams(assert_fn)
	_dam_option_save(assert_fn)


static func _geothermal(assert_fn: Callable) -> void:
	var file: FileAccess = FileAccess.open("res://data/utilities.json", FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	var utilities: Dictionary = {}
	if typeof(parsed) == TYPE_DICTIONARY:
		utilities = parsed as Dictionary
	var geothermal: Dictionary = utilities.get("geothermal_plant", {}) as Dictionary
	assert_fn.call(geothermal.has("kind") and str(geothermal.get("kind", "")) == "power_plant", "Dams: geothermal plant is a power plant")
	assert_fn.call(float(geothermal.get("pollution", 1.0)) == 0.0, "Dams: geothermal plant is clean (pollution %f)" % float(geothermal.get("pollution", 1.0)))
	assert_fn.call(float(geothermal.get("capacity", 0.0)) > 0.0, "Dams: geothermal plant has capacity")


## The geothermal plant has a build card in the power menu.
static func _cards(assert_fn: Callable) -> void:
	var found: bool = false
	for item_v: Variant in BottomToolbar.ITEMS.get("power", []) as Array:
		var item: Dictionary = item_v as Dictionary
		if str(item.get("service", "")) == "geothermal_plant":
			found = true
	assert_fn.call(found, "Dams: geothermal plant has a build card in the power menu")


## The geothermal plant unlocks at the big city milestone.
static func _milestones(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var found: bool = false
	for m: Dictionary in world.milestones.milestones:
		if str(m.get("id", "")) == "big_city":
			for u: Variant in (m.get("unlocks", []) as Array):
				if str(u) == "geothermal_plant":
					found = true
	assert_fn.call(found, "Dams: geothermal plant unlocks at the big city milestone")


## The geothermal plant has a model entry.
static func _model(assert_fn: Callable) -> void:
	var mesh: ArrayMesh = LandmarkBuilder.get_mesh("geothermal_plant", Vector2i(3, 3), 8.0)
	assert_fn.call(mesh.get_surface_count() > 0, "Dams: geothermal plant has a model")


## Dams track fill risk.
static func _dams(assert_fn: Callable) -> void:
	var d: DamSystem = DamSystem.new()
	assert_fn.call(not d.any_at_risk(), "Dams: no dams, nothing at risk")
	d.register_dam("dam_a")
	assert_fn.call(not d.is_at_risk("dam_a"), "Dams: a new dam is not at risk")
	d.set_at_risk("dam_a", true)
	assert_fn.call(d.is_at_risk("dam_a"), "Dams: a dam can be marked at risk")
	assert_fn.call(d.any_at_risk(), "Dams: any_at_risk is true when a dam is at risk")
	d.set_at_risk("dam_a", false)
	assert_fn.call(not d.any_at_risk(), "Dams: any_at_risk is false when no dam is at risk")
	assert_fn.call(not d.can_hold_reservoir(2.0, 2.0), "Dams: flat ground (sea level rivers) cannot hold a reservoir")
	assert_fn.call(d.can_hold_reservoir(5.0, 2.0), "Dams: a height difference can hold a reservoir")


## The dam_failures city option saves and loads with the city.
static func _dam_option_save(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.options.dam_failures = false
	var path: String = "user://test_dams_option.city"
	SaveLoad.save_to_file(world, path)
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	assert_fn.call(loaded.options.dam_failures == false, "Dams: dam_failures option comes back after loading")
	var fresh: SimWorld = _world()
	assert_fn.call(fresh.options.dam_failures == true, "Dams: a fresh city has dam failures on")
