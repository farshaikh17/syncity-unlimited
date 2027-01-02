class_name PollutionSystem
extends RefCounted
## Monthly air pollution emission, 4x4 coarse diffusion, park absorption, and decay (§6).


static func step_month(world: SimWorld) -> void:
	var coarse: GridLayer = begin_step(world)
	add_traffic_rows(world, coarse, 0, world.height)
	diffuse_and_parks(world, coarse)
	world.pollution_air_layer.copy_from_coarse(coarse, 4)


static func begin_step(world: SimWorld) -> GridLayer:
	var coarse: GridLayer = world.pollution_air_layer.downsample_mean(4)
	add_sources(world, coarse)
	return coarse


## The smoke of power plants, special buildings and factories, added to the coarse map.
static func add_sources(world: SimWorld, coarse: GridLayer) -> void:
	var p_cfg: Dictionary = world.tuning.get("pollution", {}) as Dictionary
	var dirty_emit: float = float(p_cfg.get("dirty_industry", 60.0))
	var mfg_emit: float = float(p_cfg.get("manufacturing", 30.0))
	var farm_emit: float = float(p_cfg.get("farming", 0.0))
	var tech_emit: float = float(p_cfg.get("high_tech", 6.0))
	var cf: PackedFloat32Array = coarse.raw_floats()
	var cw: int = coarse.width
	var ch: int = coarse.height

	var pol_factor: float = world.policies.factor("pollution")
	for u_v: Variant in world.utilities.utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		if u.has("unfinished") or u.has("broken"):
			continue
		var emit: float = float(u.get("pollution", 0.0)) * pol_factor
		if emit <= 0.0:
			continue
		var origin: Vector2i = u["origin"] as Vector2i
		var cx: int = clampi(origin.x / 4, 0, cw - 1)
		var cy: int = clampi(origin.y / 4, 0, ch - 1)
		cf[cy * cw + cx] = minf(255.0, cf[cy * cw + cx] + emit)

	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if s.has("unfinished") or s.has("broken"):
			continue
		var emit: float = float(world.services.get_def(str(s["def_id"])).get("pollution", 0.0)) * pol_factor
		if emit > 0.0:
			var so: Vector2i = s["origin"] as Vector2i
			var si: int = (so.y / 4) * cw + so.x / 4
			cf[si] = minf(255.0, cf[si] + emit)

	var smoke: float = world.civics.industry_smoke(world)
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if bool(b.get("abandoned", false)) or int(b.get("zone_cat", 0)) != Zones.Category.INDUSTRIAL:
			continue
		var emit: float = mfg_emit
		match DemandModel.kind_of(b, Zones.Category.INDUSTRIAL):
			"heavy":
				emit = dirty_emit
			"farming":
				emit = farm_emit
			"high_tech":
				emit = tech_emit
		emit *= smoke
		var origin: Vector2i = b["origin"] as Vector2i
		var cx: int = clampi(origin.x / 4, 0, cw - 1)
		var cy: int = clampi(origin.y / 4, 0, ch - 1)
		cf[cy * cw + cx] = minf(255.0, cf[cy * cw + cx] + emit * 0.5)


static func add_traffic_rows(world: SimWorld, coarse: GridLayer, y_start: int, y_end: int) -> void:
	var cf: PackedFloat32Array = coarse.raw_floats()
	var cw: int = coarse.width
	var traf: PackedFloat32Array = world.traffic_layer.raw_floats()
	var share: float = 0.008 * world.policies.factor("traffic_pollution")
	var ys: int = clampi(y_start, 0, world.height)
	var ye: int = clampi(y_end, ys, world.height)
	for y: int in range(ys, ye):
		var cy_off: int = (y / 4) * cw
		var row_off: int = y * world.width
		for x: int in range(world.width):
			var tv: float = traf[row_off + x]
			if tv > 0.0:
				var cidx: int = cy_off + (x / 4)
				cf[cidx] = minf(255.0, cf[cidx] + tv * share)


static func diffuse_and_parks(world: SimWorld, coarse: GridLayer) -> void:
	var p_cfg: Dictionary = world.tuning.get("pollution", {}) as Dictionary
	var decay: float = float(p_cfg.get("decay_rate", 0.10))
	var park_absorb: float = float(p_cfg.get("park_absorb", 15.0))
	var park_radius: int = int(p_cfg.get("park_radius", 3))
	coarse.blend_diffuse(0.45, decay)
	if not world.park_tiles.is_empty():
		var cf: PackedFloat32Array = coarse.raw_floats()
		var cw: int = coarse.width
		var ch: int = coarse.height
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
	# Planted trees clean a little air nearby, capped per coarse cell so carpeting the map in trees is never an exploit.
	if world.wide.forest_count > 0:
		var tree_per: float = float(p_cfg.get("tree_absorb_per_tile", 0.75))
		var tree_cap: float = float(p_cfg.get("tree_absorb_cap", 10.0))
		if tree_per > 0.0 and tree_cap > 0.0:
			var cf: PackedFloat32Array = coarse.raw_floats()
			var cw: int = coarse.width
			var ch: int = coarse.height
			var counts: PackedInt32Array = PackedInt32Array()
			counts.resize(cw * ch)
			var fb: PackedByteArray = world.wide.forest.raw_bytes()
			var w: int = world.width
			var h: int = world.height
			for y: int in range(h):
				var cy_off: int = (y / 4) * cw
				var row_off: int = y * w
				for x: int in range(w):
					if fb[row_off + x] > 0:
						counts[cy_off + (x / 4)] += 1
			for cy: int in range(ch):
				for cx: int in range(cw):
					var nearby: int = 0
					for dy: int in range(-1, 2):
						var ny: int = cy + dy
						if ny < 0 or ny >= ch:
							continue
						for dx: int in range(-1, 2):
							var nx: int = cx + dx
							if nx < 0 or nx >= cw:
								continue
							nearby += counts[ny * cw + nx]
					if nearby > 0:
						var clean: float = minf(tree_cap, float(nearby) * tree_per)
						cf[cy * cw + cx] = maxf(0.0, cf[cy * cw + cx] - clean)
