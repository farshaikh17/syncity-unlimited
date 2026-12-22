class_name LandValueSystem
extends RefCounted
## Monthly land value calculation using water view, park/service bonuses, pollution/crime penalties, and diffusion (§5).


static func build_water_bonus_layer(terrain: TerrainMap, bonus: float = 40.0, radius: int = 4) -> GridLayer:
	var layer: GridLayer = GridLayer.new(terrain.width, terrain.height, GridLayer.DataType.FLOAT, 0.0)
	var out: PackedFloat32Array = layer.raw_floats()
	var w: int = terrain.width
	var h: int = terrain.height
	for y: int in range(h):
		for x: int in range(w):
			if not terrain.is_water_tile(x, y):
				continue
			for dy: int in range(-radius, radius + 1):
				var ny: int = y + dy
				if ny < 0 or ny >= h:
					continue
				for dx: int in range(-radius, radius + 1):
					var nx: int = x + dx
					if nx < 0 or nx >= w:
						continue
					if dx * dx + dy * dy <= radius * radius:
						out[ny * w + nx] = bonus
	return layer


static func step_month(world: SimWorld) -> void:
	var lv_cfg: Dictionary = world.tuning.get("land_value", {}) as Dictionary
	var base_val: float = float(lv_cfg.get("base", 64.0))
	var service_bonus: float = float(lv_cfg.get("service_bonus", 20.0))

	var lv: PackedFloat32Array = world.land_value_layer.raw_floats()
	var wb: PackedFloat32Array = world.water_bonus_layer.raw_floats()
	var pb: PackedFloat32Array = world.park_layer.raw_floats()
	var pol: PackedFloat32Array = world.pollution_air_layer.raw_floats()
	var crm: PackedFloat32Array = world.crime_layer.raw_floats()
	var cov_p: PackedFloat32Array = world.coverage_police_layer.raw_floats()
	var cov_f: PackedFloat32Array = world.coverage_fire_layer.raw_floats()
	var cov_h: PackedFloat32Array = world.coverage_health_layer.raw_floats()
	var cov_e: PackedFloat32Array = world.coverage_education_layer.raw_floats()

	var total: int = world.width * world.height
	for i: int in range(total):
		var cov_avg: float = (cov_p[i] + cov_f[i] + cov_h[i] + cov_e[i]) * (0.25 / 255.0)
		var val: float = base_val + wb[i] + pb[i] + cov_avg * service_bonus - pol[i] * 0.5 - crm[i] * 0.3
		lv[i] = clampf(val, 0.0, 255.0)

	var coarse: GridLayer = world.land_value_layer.downsample_mean(4)
	coarse.blend_diffuse(0.35, 0.0)
	world.land_value_layer.copy_from_coarse(coarse, 4)
	# Preserve immediate local pollution penalty sharpness.
	for i: int in range(total):
		lv[i] = clampf(lv[i] - pol[i] * 0.25, 0.0, 255.0)
