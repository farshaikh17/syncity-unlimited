class_name DesirabilitySystem
extends RefCounted
## Monthly R/C/I desirability computation per tile (§4).


static func step_month(world: SimWorld) -> void:
	step_rows(world, 0, world.height)


static func step_rows(world: SimWorld, y_start: int, y_end: int) -> void:
	var d_cfg: Dictionary = world.tuning.get("desirability", {}) as Dictionary
	var off_r: float = float(d_cfg.get("base_offset_r", 40.0))
	var off_c: float = float(d_cfg.get("base_offset_c", 45.0))

	var rubbish: float = world.civics.garbage_stress * float(world.civics.get_part("garbage").get("value_penalty", 45.0))
	off_r -= rubbish
	off_c -= rubbish * 0.6

	var lv: PackedFloat32Array = world.land_value_layer.raw_floats()
	var pol: PackedFloat32Array = world.pollution_air_layer.raw_floats()
	var crm: PackedFloat32Array = world.crime_layer.raw_floats()
	var pb: PackedFloat32Array = world.park_layer.raw_floats()
	var traf: PackedFloat32Array = world.traffic_layer.raw_floats()
	var cp: PackedFloat32Array = world.coverage_police_layer.raw_floats()
	var cf: PackedFloat32Array = world.coverage_fire_layer.raw_floats()
	var ch: PackedFloat32Array = world.coverage_health_layer.raw_floats()
	var ce: PackedFloat32Array = world.coverage_education_layer.raw_floats()

	var street: PackedByteArray = world.lot_subdivider.street_near # tiles beside a pedestrian street
	var dr: PackedFloat32Array = world.desirability_r_layer.raw_floats()
	var dc: PackedFloat32Array = world.desirability_c_layer.raw_floats()
	var di: PackedFloat32Array = world.desirability_i_layer.raw_floats()

	var farms: Array[Dictionary] = LivingFarms.collect_farms(world)
	var has_farms: bool = not farms.is_empty()
	var w: int = world.width
	var ys: int = clampi(y_start, 0, world.height)
	var ye: int = clampi(y_end, ys, world.height)
	var start_i: int = ys * w
	var end_i: int = ye * w
	for i: int in range(start_i, end_i):
		var cov_avg: float = (cp[i] + cf[i] + ch[i] + ce[i]) * 0.25
		var t_val: float = traf[i]
		var farm_shop_bonus: float = LivingFarms.shop_bonus_at(world, i % w, i / w, farms) if has_farms else 0.0
		dr[i] = clampf(off_r + lv[i] * 0.5 + cov_avg * 0.25 + pb[i] * 0.15 - pol[i] * 0.6 - crm[i] * 0.3 - t_val * 0.2 + float(street[i]) * WalkPaths.HOME_BONUS, 0.0, 255.0)
		dc[i] = clampf(off_c + lv[i] * 0.4 + minf(t_val, 150.0) * 0.3 + cov_avg * 0.1 + farm_shop_bonus - crm[i] * 0.3 + float(street[i]) * WalkPaths.SHOP_BONUS, 0.0, 255.0)
		di[i] = clampf(128.0 - lv[i] * 0.2, 0.0, 255.0)
