class_name NoiseSystem
extends RefCounted
## Monthly noise level, 4x4 coarse diffusion (§11). Road traffic by volume and road kind, rail and high-speed lines,
## flyovers, industry, airport, seaport, stadium and events make noise. Trees, parks, planted medians, distance and
## pedestrian streets quieten it. Homes near noise lose some land value and happiness; shops and industry hardly care.

static func step_month(world: SimWorld) -> void:
	var coarse: GridLayer = begin_step(world)
	add_traffic_rows(world, coarse, 0, world.height)
	diffuse_and_quiet(world, coarse)
	world.noise_layer.copy_from_coarse(coarse, 4)


static func begin_step(world: SimWorld) -> GridLayer:
	var coarse: GridLayer = world.noise_layer.new_coarse(4)
	add_sources(world, coarse)
	return coarse


## The hum of industry and the big visitor buildings, added to the coarse map.
static func add_sources(world: SimWorld, coarse: GridLayer) -> void:
	var n_cfg: Dictionary = world.tuning.get("noise", {}) as Dictionary
	var ind: float = float(n_cfg.get("industry", 30.0))
	var ap: float = float(n_cfg.get("airport", 60.0))
	var sp: float = float(n_cfg.get("seaport", 45.0))
	var st: float = float(n_cfg.get("stadium", 40.0))
	var cf: PackedFloat32Array = coarse.raw_floats()
	var cw: int = coarse.width
	var ch: int = coarse.height
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if bool(b.get("abandoned", false)) or int(b.get("zone_cat", 0)) != Zones.Category.INDUSTRIAL:
			continue
		var origin: Vector2i = b["origin"] as Vector2i
		var cx: int = clampi(origin.x / 4, 0, cw - 1)
		var cy: int = clampi(origin.y / 4, 0, ch - 1)
		cf[cy * cw + cx] = minf(255.0, cf[cy * cw + cx] + ind)
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if s.has("unfinished") or s.has("broken"):
			continue
		var def_id: String = str(s["def_id"])
		var emit: float = 0.0
		match def_id:
			"airport": emit = ap
			"seaport": emit = sp
			"stadium": emit = st
			"theme_park": emit = st
		if emit <= 0.0:
			continue
		var so: Vector2i = s["origin"] as Vector2i
		var si: int = (so.y / 4) * cw + so.x / 4
		cf[si] = minf(255.0, cf[si] + emit)


static func add_traffic_rows(world: SimWorld, coarse: GridLayer, y_start: int, y_end: int) -> void:
	var n_cfg: Dictionary = world.tuning.get("noise", {}) as Dictionary
	var base: float = float(n_cfg.get("road_traffic", 0.06))
	var cf: PackedFloat32Array = coarse.raw_floats()
	var cw: int = coarse.width
	var traf: PackedFloat32Array = world.traffic_layer.raw_floats()
	var rg: RoadGraph = world.road_graph
	var road_tiles: Dictionary = rg.road_tiles
	# Precompute per-road-type multipliers so the inner loop avoids array scans.
	var mult_by_type: Dictionary = {
		"highway": base * float(n_cfg.get("highway", 1.5)),
		"expressway": base * float(n_cfg.get("highway", 1.5)),
		"avenue": base * float(n_cfg.get("avenue", 1.0)),
		"boulevard": base * float(n_cfg.get("avenue", 1.0)),
		"grand_boulevard": base * float(n_cfg.get("avenue", 1.0)),
	}
	var ys: int = clampi(y_start, 0, world.height)
	var ye: int = clampi(y_end, ys, world.height)
	# Only tiles that have roads can have traffic noise: far fewer than every tile.
	for key_v in road_tiles.keys():
		var t: Vector2i = key_v as Vector2i
		var x: int = t.x
		var y: int = t.y
		if y < ys or y >= ye:
			continue
		var tv: float = traf[y * world.width + x]
		if tv > 0.0:
			var rt: String = str(road_tiles[t])
			var mult: float = mult_by_type.get(rt, base)
			var cidx: int = (y / 4) * cw + (x / 4)
			cf[cidx] = minf(255.0, cf[cidx] + tv * mult)


static func diffuse_and_quiet(world: SimWorld, coarse: GridLayer) -> void:
	var n_cfg: Dictionary = world.tuning.get("noise", {}) as Dictionary
	var decay: float = float(n_cfg.get("decay_rate", 0.10))
	var park_absorb: float = float(n_cfg.get("park_absorb", 15.0))
	var park_radius: int = int(n_cfg.get("park_radius", 3))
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
