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
	step_base_rows(world, 0, world.height)
	var coarse: GridLayer = build_diffused_coarse(world)
	apply_coarse_rows(world, coarse, 0, world.height)


static func step_base_rows(world: SimWorld, y_start: int, y_end: int) -> void:
	var lv_cfg: Dictionary = world.tuning.get("land_value", {}) as Dictionary
	var base_val: float = float(lv_cfg.get("base", 64.0))
	var service_bonus: float = float(lv_cfg.get("service_bonus", 20.0))

	var lv: PackedFloat32Array = world.land_value_layer.raw_floats()
	var wb: PackedFloat32Array = world.water_bonus_layer.raw_floats()
	var pb: PackedFloat32Array = world.park_layer.raw_floats()
	var pol: PackedFloat32Array = world.pollution_air_layer.raw_floats()
	var crm: PackedFloat32Array = world.crime_layer.raw_floats()
	var nz: PackedFloat32Array = world.noise_layer.raw_floats()
	var cov_p: PackedFloat32Array = world.coverage_police_layer.raw_floats()
	var cov_f: PackedFloat32Array = world.coverage_fire_layer.raw_floats()
	var cov_h: PackedFloat32Array = world.coverage_health_layer.raw_floats()
	var cov_e: PackedFloat32Array = world.coverage_education_layer.raw_floats()

	var ys: int = clampi(y_start, 0, world.height)
	var ye: int = clampi(y_end, ys, world.height)
	var start_i: int = ys * world.width
	var end_i: int = ye * world.width
	var cov_scale: float = (0.25 / 255.0) * service_bonus
	# Noise from busy roads: the penalty is put on the road tiles and spreads to the homes beside them when the map is blurred.
	# Avenues have trees in the middle, which soften it.
	var traf: PackedFloat32Array = world.traffic_layer.raw_floats()
	var noise_k: float = float(lv_cfg.get("traffic_noise", 0.25))
	var tree_soft: float = float(lv_cfg.get("avenue_tree_softening", 0.5))
	var noise_pen: float = float(lv_cfg.get("noise_penalty", 0.3))
	var rg: RoadGraph = world.road_graph
	# Empty zoned plots (waiting for a building) are more sensitive to their surroundings.
	var empty_poll_mult: float = float(lv_cfg.get("empty_plot_pollution_multiplier", 1.5))
	var empty_park_mult: float = float(lv_cfg.get("empty_plot_park_multiplier", 1.5))
	var zl: PackedByteArray = world.zone_layer.raw_bytes()
	var t2b: PackedInt32Array = world.tile_to_building
	var sl: PackedByteArray = world.sanctuary_layer.raw_bytes()
	var wf: PackedByteArray = world.waterfront.layer.raw_bytes()
	var fb: PackedByteArray = world.wide.forest.raw_bytes()
	var has_trees: bool = world.wide.forest_count > 0
	var tree_per: float = float(lv_cfg.get("tree_bonus_per_tile", 2.0))
	var tree_cap: float = float(lv_cfg.get("tree_bonus_cap", 10.0))
	var tree_rad: int = maxi(1, int(lv_cfg.get("tree_radius", 2)))
	var sanctuary_bonus: float = float(lv_cfg.get("sanctuary_bonus", 15.0))
	var waterfront_bonus: float = float((world.tuning.get("waterfront", {}) as Dictionary).get("land_bonus", 10.0))
	var districts: DistrictsSystem = world.wide.districts
	var has_area_bonus: bool = not districts.active_kinds.is_empty()
	var district_ids: PackedByteArray = districts.layer.raw_bytes() if has_area_bonus else PackedByteArray()
	for i: int in range(start_i, end_i):
		var cov_avg: float = (cov_p[i] + cov_f[i] + cov_h[i] + cov_e[i]) * cov_scale
		var pol_pen: float = pol[i] * 0.5
		var park_bonus: float = pb[i]
		var sanct_bonus: float = 0.0
		if int(sl[i]) != 0:
			sanct_bonus = sanctuary_bonus
		# An empty zoned plot feels pollution more and values parks more.
		if int(zl[i]) != int(Zones.Type.NONE) and t2b[i] < 0:
			pol_pen *= empty_poll_mult
			park_bonus *= empty_park_mult
		var val: float = base_val + wb[i] + park_bonus + cov_avg - pol_pen - crm[i] * 0.3 + sanct_bonus - nz[i] * noise_pen
		if has_area_bonus:
			val += districts.area_bonus(district_ids[i], "park", "park_land_value")
		var tv: float = traf[i]
		if tv > 0.0:
			var noise: float = tv * noise_k
			if RoadGraph.is_avenue(rg.get_road_type(Vector2i(i % world.width, i / world.width))):
				noise *= tree_soft
			var t: Vector2i = Vector2i(i % world.width, i / world.width)
			if rg.extras.middle.has(t):
				noise *= float((RoadReshape.USES[rg.extras.middle[t]] as Dictionary)["noise"])
			val -= noise
		# Sea view: drawn waterfront raises value beside it; a tall structure on the shore cuts the view.
		var view: float = 0.0
		if int(wf[i]) != 0:
			view += waterfront_bonus
		else:
			var beside: bool = false
			var taller_beside: bool = false
			var xi: int = i % world.width
			var yi: int = i / world.width
			for dy2: int in range(-1, 2):
				for dx2: int in range(-1, 2):
					if dx2 == 0 and dy2 == 0:
						continue
					var nx2: int = xi + dx2
					var ny2: int = yi + dy2
					if nx2 < 0 or nx2 >= world.width or ny2 < 0 or ny2 >= world.height:
						continue
					var ni2: int = ny2 * world.width + nx2
					if int(wf[ni2]) != 0:
						beside = true
						if int(wf[ni2]) == WaterfrontSystem.MARINA or int(wf[ni2]) == WaterfrontSystem.PIER:
							taller_beside = true
			if beside:
				view += waterfront_bonus * (0.4 if taller_beside else 1.0)
		val += view
		# Planted trees gently lift nearby land value up to a modest cap.
		if has_trees and tree_per > 0.0 and tree_cap > 0.0:
			var t_bonus: float = 0.0
			var xi3: int = i % world.width
			var yi3: int = i / world.width
			var y0: int = maxi(0, yi3 - tree_rad)
			var y1: int = mini(world.height - 1, yi3 + tree_rad)
			var x0: int = maxi(0, xi3 - tree_rad)
			var x1: int = mini(world.width - 1, xi3 + tree_rad)
			for ty3: int in range(y0, y1 + 1):
				var row3: int = ty3 * world.width
				for tx3: int in range(x0, x1 + 1):
					if fb[row3 + tx3] > 0:
						t_bonus += tree_per
						if t_bonus >= tree_cap:
							t_bonus = tree_cap
							break
				if t_bonus >= tree_cap:
					break
			val += t_bonus
		lv[i] = clampf(val, 0.0, 255.0)
	for t_v: Variant in rg.extras.side:
		var beside: Vector2i = t_v as Vector2i
		var b: int = beside.y * world.width + beside.x
		if b >= start_i and b < end_i:
			lv[b] = clampf(lv[b] + float((SideWalks.DECOR[SideWalks.decor_of(int(rg.extras.side[beside]))] as Dictionary)["value"]), 0.0, 255.0)
	for t_v: Variant in rg.extras.furniture:
		var by: Vector2i = t_v as Vector2i
		var k: int = by.y * world.width + by.x
		if k >= start_i and k < end_i:
			lv[k] = clampf(lv[k] + float((StreetFurniture.USES[rg.extras.furniture[by]] as Dictionary)["value"]), 0.0, 255.0)
	for t_v: Variant in rg.extras.middle:
		var at: Vector2i = t_v as Vector2i
		var j: int = at.y * world.width + at.x
		if j >= start_i and j < end_i:
			lv[j] = clampf(lv[j] + float((RoadReshape.USES[rg.extras.middle[at]] as Dictionary)["value"]), 0.0, 255.0)
	# Homes beside a pedestrian street are worth more.
	for k: int in world.lot_subdivider.street_near_list:
		if k >= start_i and k < end_i:
			lv[k] = clampf(lv[k] + WalkPaths.LAND_BONUS, 0.0, 255.0)


static func build_diffused_coarse(world: SimWorld) -> GridLayer:
	var coarse: GridLayer = world.land_value_layer.downsample_mean(4)
	diffuse(coarse)
	return coarse


static func diffuse(coarse: GridLayer) -> void:
	coarse.blend_diffuse(0.35, 0.0)


static func apply_coarse_rows(world: SimWorld, coarse: GridLayer, y_start: int, y_end: int) -> void:
	world.land_value_layer.copy_from_coarse_rows(coarse, 4, y_start, y_end)
	var lv: PackedFloat32Array = world.land_value_layer.raw_floats()
	var pol: PackedFloat32Array = world.pollution_air_layer.raw_floats()
	var ys: int = clampi(y_start, 0, world.height)
	var ye: int = clampi(y_end, ys, world.height)
	var start_i: int = ys * world.width
	var end_i: int = ye * world.width
	# Preserve immediate local pollution penalty sharpness.
	for i: int in range(start_i, end_i):
		lv[i] = clampf(lv[i] - pol[i] * 0.25, 0.0, 255.0)
