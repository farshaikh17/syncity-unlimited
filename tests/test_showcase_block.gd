class_name TestShowcaseBlock
extends RefCounted

static func run(check: Callable) -> void:
	for theme: String in ["european", "american", "indian"]:
		var w: SimWorld = ShowcaseBlock.build(theme)
		check.call(w.buildings.size() == 10, "Showcase %s: ten fixed buildings" % theme)
		var exact: bool = true
		var footprint: bool = true
		var power: bool = true
		var distinct: Dictionary = {}
		for plot: Array in ShowcaseBlock.PLOTS:
			var corner: Vector2i = ShowcaseBlock.ORIGIN + (plot[1] as Vector2i)
			var b: Dictionary = w.get_building_at(corner.x, corner.y)
			exact = exact and b.get("def_id", "") == plot[0] and b.get("theme", "") == theme and b.get("origin", Vector2i.ZERO) == corner
			if b.is_empty():
				footprint = false
				continue
			var lot: Dictionary = w.lot_subdivider.get_lot_at(corner.x, corner.y)
			footprint = footprint and w.lot_subdivider.lot_touches_road(lot, w.road_graph)
			power = power and bool(b.get("has_power", false)) and bool(b.get("has_water", false))
			distinct[b["id"]] = true
		check.call(exact and distinct.size() == 10, "Showcase %s: exact definitions, positions and theme" % theme)
		check.call(footprint and power, "Showcase %s: every lot has frontage and utilities" % theme)
		var park: Vector2i = ShowcaseBlock.ORIGIN + ShowcaseBlock.PARK
		check.call(w.services.tile_to_service[park.y * w.width + park.x] >= 0, "Showcase %s: real park service" % theme)
		var clear_groves: bool = w.wide.forest_count == ShowcaseBlock.GROVES.size()
		for offset: Vector2i in ShowcaseBlock.GROVES:
			var tile: Vector2i = ShowcaseBlock.ORIGIN + offset
			clear_groves = clear_groves and w.wide.is_forest(tile) and not w.road_graph.has_road(tile) and w.get_building_at(tile.x, tile.y).is_empty()
		check.call(clear_groves, "Showcase %s: six planted grove tiles, no overlaps" % theme)
	var shots: Array[Dictionary] = ShowcaseBlock.shots(8.0)
	var distances: Array[float] = []
	var times: Array[float] = []
	for shot: Dictionary in shots:
		distances.append(float(shot["dist"]))
		times.append(float(shot["time"]))
	check.call(shots.size() == 11 and distances.count(25.0) == 2 and distances.has(60.0) and distances.has(150.0) and distances.has(320.0) and times.has(0.04), "Showcase: street details, close/reverse, normal, far, evening and night cameras")
	check.call(is_equal_approx(float(shots[1]["yaw"]) - float(shots[0]["yaw"]), 180.0), "Showcase: opposite close camera for all-side review")
	var street: Dictionary = shots[8]
	var focus: Vector3 = street["focus"]
	check.call(street["name"] == "block_street_level" and is_equal_approx(focus.y, 4.1) and is_zero_approx(float(street["pitch"])), "Showcase: an eye-level view on the street axis")
	var close: ArrayMesh = ShowcaseBuilding.build(true)
	var mid: ArrayMesh = ShowcaseBuilding.build(false)
	var bounds: AABB = close.get_aabb()
	check.call(close.get_surface_count() == 1 and bounds.size.x < 24.0 and bounds.size.z < 24.0, "Apartment geometry stays within one surface and its three-tile lot")
	check.call(bounds.size.y < 35.0 and close.surface_get_array_len(0) < 27000 and mid.surface_get_array_len(0) < 250, "Apartment stays within the full and mid geometry budgets")
	var detail_vertices: PackedVector3Array = close.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var detail_colors: PackedColorArray = close.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var detail_uvs: PackedVector2Array = close.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var pane_corners: Dictionary = {}
	var pane_uvs_local: bool = true
	var bed_vertices: int = 0
	var entry_clear: bool = true
	var planted_sides: Dictionary = {}
	var plants_within_beds: bool = true
	var front_wall: float = ShowcaseBuilding.DEPTH * 0.5
	for i: int in range(detail_vertices.size()):
		var point: Vector3 = detail_vertices[i]
		# ArrayMesh stores colors at byte precision.
		if absf(detail_colors[i].a - BuildingMeshOps.MAT_GLASS) < 1.0 / 255.0:
			var uv: Vector2 = detail_uvs[i]
			pane_uvs_local = pane_uvs_local and (uv.x == 0.0 or uv.x == 1.0) and (uv.y == 0.0 or uv.y == 1.0)
			pane_corners[uv] = true
		if point.z > front_wall + 0.5 and point.y > 0.16 and point.y < 0.8:
			planted_sides[signf(point.x)] = true
			plants_within_beds = plants_within_beds and absf(point.x) > 1.65 \
				and absf(point.x) < 9.05 and point.z < front_wall + 3.09
		if not is_equal_approx(detail_colors[i].a, BuildingMeshOps.MAT_LAWN):
			continue
		bed_vertices += 1
		entry_clear = entry_clear and absf(point.x) > 1.2 and point.z < 12.0
	check.call(bed_vertices > 0 and entry_clear, "Apartment entry beds stop short of the lot edge and leave the footway clear")
	check.call(plants_within_beds and planted_sides.has(-1.0) and planted_sides.has(1.0),
		"Raised planting stays inside both beds and leaves the apartment path clear")
	check.call(pane_uvs_local and pane_corners.size() == 4, "Apartment glass uses local pane corners for sash and blind shading")
	var tree: ArrayMesh = ShowcaseTree.build()
	var crown: AABB = tree.get_aabb()
	check.call(tree.get_surface_count() == 1 and tree.surface_get_array_len(0) < 9000
		and is_zero_approx(crown.position.y) and crown.size.y < 8.0, "Maple has one surface, a grounded trunk and fewer than 3,000 triangles")
	var car: ArrayMesh = ShowcaseCar.build()
	var car_bounds: AABB = car.get_aabb()
	check.call(car.get_surface_count() == 1 and is_zero_approx(car_bounds.position.y)
		and car_bounds.size.z > 4.0 and car_bounds.size.z < 4.3 and car_bounds.size.y < 1.6, "Hatchback keeps a grounded, compact single-surface envelope")
	var car_arrays: Array = car.surface_get_arrays(0)
	var car_vertices: PackedVector3Array = car_arrays[Mesh.ARRAY_VERTEX]
	var car_normals: PackedVector3Array = car_arrays[Mesh.ARRAY_NORMAL]
	var car_parts: PackedVector2Array = car_arrays[Mesh.ARRAY_TEX_UV2]
	var deepest_intake: float = -INF
	var windshield_center: float = INF
	var windshield_edge: float = INF
	var rounded_rear_corners: Dictionary = {}
	for i: int in range(car_vertices.size()):
		var vertex: Vector3 = car_vertices[i]
		if car_parts[i].x == float(VehicleModels.Part.DARK) and vertex.z < -2.0 and vertex.y < 0.36:
			deepest_intake = maxf(deepest_intake, vertex.z)
		if car_parts[i].x == float(VehicleModels.Part.GLASS) and vertex.z < -0.6:
			if is_zero_approx(vertex.x):
				windshield_center = minf(windshield_center, vertex.z)
			elif absf(vertex.x) > 0.6:
				windshield_edge = minf(windshield_edge, vertex.z)
		if car_parts[i].x == float(VehicleModels.Part.PAINT) and vertex.z > 2.03:
			var normal: Vector3 = car_normals[i]
			if normal.z > 0.1 and absf(normal.x) > 0.14:
				rounded_rear_corners[signf(normal.x)] = true
	check.call(deepest_intake > car_bounds.position.z + 0.03, "Hatchback has a dark lower inlet recessed behind the bumper")
	check.call(is_finite(windshield_edge) and windshield_center < windshield_edge - 0.04,
		"Hatchback windshield bows forward between its outer edges")
	check.call(rounded_rear_corners.size() == 2, "Hatchback rear bumper closes both corners with outward-facing bevels")
