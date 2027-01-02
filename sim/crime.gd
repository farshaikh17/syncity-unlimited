class_name CrimeSystem
extends RefCounted
## Monthly crime calculation based on zone density, land value, and police coverage (§7).


static func step_month(world: SimWorld) -> void:
	step_rows(world, 0, world.height)


static func step_rows(world: SimWorld, y_start: int, y_end: int) -> void:
	var crime_cfg: Dictionary = world.tuning.get("crime", {}) as Dictionary
	var base_crime: float = float(crime_cfg.get("base", 20.0))

	var crm: PackedFloat32Array = world.crime_layer.raw_floats()
	var lv: PackedFloat32Array = world.land_value_layer.raw_floats()
	var pol_cov: PackedFloat32Array = world.coverage_police_layer.raw_floats()
	var t2b: PackedInt32Array = world.tile_to_building
	var blds: Dictionary = world.buildings
	var ys: int = clampi(y_start, 0, world.height)
	var ye: int = clampi(y_end, ys, world.height)
	var policy: float = world.policies.factor("crime")
	var start_i: int = ys * world.width
	var end_i: int = ye * world.width

	for i: int in range(start_i, end_i):
		var density_score: float = 0.0
		var bid: int = t2b[i]
		if bid >= 0 and blds.has(bid):
			density_score = float(blds[bid]["density"]) * 25.0
		var val: float = base_crime + density_score * 0.3 + (255.0 - lv[i]) * 0.2 - pol_cov[i] * 0.8
		crm[i] = clampf(val * policy, 0.0, 255.0)
	# Streets around a slum are less safe, unless the police reach them.
	for t: Vector2i in world.slums.homes.keys():
		for y: int in range(maxi(ys, t.y - 2), mini(ye, t.y + 3)):
			for x: int in range(maxi(0, t.x - 2), mini(world.width, t.x + 3)):
				var i: int = y * world.width + x
				crm[i] = minf(255.0, crm[i] + 3.0 * policy)
	# Casinos raise crime nearby unless the police cover them.
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if s.has("broken") or s.has("unfinished"):
			continue
		var def_id: String = str(s["def_id"])
		if def_id != "casino" and def_id != "casino_resort":
			continue
		var o: Vector2i = s["origin"] as Vector2i
		var sz: Vector2i = s["size"] as Vector2i
		var radius: int = 12 if def_id == "casino" else 20
		var y0: int = maxi(ys, o.y - radius)
		var y1: int = mini(ye - 1, o.y + sz.y + radius - 1)
		var x0: int = maxi(0, o.x - radius)
		var x1: int = mini(world.width - 1, o.x + sz.x + radius - 1)
		for y: int in range(y0, y1 + 1):
			for x: int in range(x0, x1 + 1):
				var i: int = y * world.width + x
				var covered: float = pol_cov[i]
				crm[i] = minf(255.0, crm[i] + maxf(0.0, 8.0 - covered * 0.04) * policy)
