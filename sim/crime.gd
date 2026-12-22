class_name CrimeSystem
extends RefCounted
## Monthly crime calculation based on zone density, land value, and police coverage (§7).


static func step_month(world: SimWorld) -> void:
	var crime_cfg: Dictionary = world.tuning.get("crime", {}) as Dictionary
	var base_crime: float = float(crime_cfg.get("base", 20.0))

	var crm: PackedFloat32Array = world.crime_layer.raw_floats()
	var lv: PackedFloat32Array = world.land_value_layer.raw_floats()
	var pol_cov: PackedFloat32Array = world.coverage_police_layer.raw_floats()
	var total: int = world.width * world.height

	for i: int in range(total):
		var density_score: float = 0.0
		var bid: int = world.tile_to_building[i]
		if bid >= 0 and world.buildings.has(bid):
			density_score = float(world.buildings[bid]["density"]) * 25.0
		var val: float = base_crime + density_score * 0.3 + (255.0 - lv[i]) * 0.2 - pol_cov[i] * 0.8
		crm[i] = clampf(val, 0.0, 255.0)
