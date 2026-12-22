class_name PollutionSystem
extends RefCounted
## Monthly air pollution emission, 4x4 coarse diffusion, park absorption, and decay (§6).


static func step_month(world: SimWorld) -> void:
	var p_cfg: Dictionary = world.tuning.get("pollution", {}) as Dictionary
	var decay: float = float(p_cfg.get("decay_rate", 0.10))
	var dirty_emit: float = float(p_cfg.get("dirty_industry", 60.0))
	var mfg_emit: float = float(p_cfg.get("manufacturing", 30.0))
	var park_absorb: float = float(p_cfg.get("park_absorb", 15.0))
	var park_radius: int = int(p_cfg.get("park_radius", 3))

	var coarse: GridLayer = world.pollution_air_layer.downsample_mean(4)
	var cf: PackedFloat32Array = coarse.raw_floats()
	var cw: int = coarse.width
	var ch: int = coarse.height

	for u_v: Variant in world.utilities.utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		var emit: float = float(u.get("pollution", 0.0))
		if emit <= 0.0:
			continue
		var origin: Vector2i = u["origin"] as Vector2i
		var cx: int = clampi(origin.x / 4, 0, cw - 1)
		var cy: int = clampi(origin.y / 4, 0, ch - 1)
		cf[cy * cw + cx] = minf(255.0, cf[cy * cw + cx] + emit)

	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if bool(b.get("abandoned", false)) or int(b.get("zone_cat", 0)) != Zones.Category.INDUSTRIAL:
			continue
		var emit: float = dirty_emit if int(b.get("density", 1)) >= 2 else mfg_emit
		var origin: Vector2i = b["origin"] as Vector2i
		var cx: int = clampi(origin.x / 4, 0, cw - 1)
		var cy: int = clampi(origin.y / 4, 0, ch - 1)
		cf[cy * cw + cx] = minf(255.0, cf[cy * cw + cx] + emit * 0.5)

	var traf: PackedFloat32Array = world.traffic_layer.raw_floats()
	for y: int in range(world.height):
		var cy: int = y / 4
		var row_off: int = y * world.width
		for x: int in range(world.width):
			var tv: float = traf[row_off + x]
			if tv > 0.0:
				var cidx: int = cy * cw + (x / 4)
				cf[cidx] = minf(255.0, cf[cidx] + tv * 0.008)

	coarse.blend_diffuse(0.45, decay)

	if not world.park_tiles.is_empty():
		var r_c: int = maxi(1, ceili(float(park_radius) / 4.0))
		for pt: Vector2i in world.park_tiles:
			var pcx: int = pt.x / 4
			var pcy: int = pt.y / 4
			for dy: int in range(-r_c, r_c + 1):
				for dx: int in range(-r_c, r_c + 1):
					var nx: int = pcx + dx
					var ny: int = pcy + dy
					if nx >= 0 and nx < cw and ny >= 0 and ny < ch:
						cf[ny * cw + nx] = maxf(0.0, cf[ny * cw + nx] - park_absorb)

	world.pollution_air_layer.copy_from_coarse(coarse, 4)
