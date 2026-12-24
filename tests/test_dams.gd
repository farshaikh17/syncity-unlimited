class_name TestDams
extends RefCounted
## Dams, floods and geothermal (V3-703): the terrain has one water level with rivers at sea
# level, so there is no height difference to reservoir behind a dam yet; geothermal is a clean
# power plant.

static func run(assert_fn: Callable) -> void:
	_geothermal(assert_fn)
	_dams(assert_fn)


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
