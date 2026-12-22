class_name LandmarkGenerator
extends RefCounted
## Original procedural landmark meshes for services, parks, power plants, water infrastructure, and power pylons.


static func build_service_mesh(cat: String, lw: float, ld: float, variant: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sf: float = float(variant) * 0.17
	match cat:
		"police":
			_police_station(st, lw, ld, sf)
		"fire":
			_fire_station(st, lw, ld, sf)
		"health":
			_health_clinic(st, lw, ld, sf)
		"education":
			_elementary_school(st, lw, ld, sf)
		"park":
			_city_park(st, lw, ld, variant, sf)
		_:
			BuildingMeshOps.add_box(st, Vector3(0.0, 4.0, 0.0), Vector3(lw * 0.8, 8.0, ld * 0.8), Color(0.66, 0.64, 0.60), BuildingMeshOps.MAT_STONE, 0.45, sf, BuildingMeshOps.MAT_ROOF)
	return st.commit()


static func build_utility_mesh(uid: String, lw: float, ld: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match uid:
		"coal_plant":
			_coal_plant(st, lw, ld)
		"gas_plant":
			_gas_plant(st, lw, ld)
		"wind_turbine":
			_wind_turbine_tower(st)
		"water_tower":
			_water_tower(st)
		"water_pump":
			_water_pump(st, lw, ld)
		_:
			BuildingMeshOps.add_box(st, Vector3(0.0, 3.0, 0.0), Vector3(lw * 0.7, 6.0, ld * 0.7), Color(0.55, 0.56, 0.58), BuildingMeshOps.MAT_STONE, 1.0, 0.2, BuildingMeshOps.MAT_ROOF)
	return st.commit()


static func build_turbine_rotor_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white: Color = Color(0.86, 0.87, 0.88)
	var red: Color = Color(0.76, 0.22, 0.18)
	BuildingMeshOps.add_oct_prism(st, Vector3(0.0, -0.55, -0.3), 0.58, 1.1, 8, white, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	for i: int in range(3):
		var ang: float = float(i) * (TAU / 3.0)
		var dir: Vector3 = Vector3(sin(ang), cos(ang), 0.0)
		var perp: Vector3 = Vector3(cos(ang), -sin(ang), 0.0)
		_add_blade(st, dir, perp, 8.8, white, red)
	return st.commit()


static func build_pylon_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel: Color = Color(0.32, 0.34, 0.37)
	# Tapered 4-leg dark galvanized steel lattice tower (10.2m tall)
	var h: float = 10.2
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_strut(st, Vector3(sx * 0.92, 0.0, sz * 0.92), Vector3(sx * 0.24, h, sz * 0.24), 0.13, steel)
	for ly: float in [2.6, 5.4, 8.0]:
		var t: float = ly / h
		var w: float = lerpf(0.92, 0.24, t) * 2.0
		BuildingMeshOps.add_box(st, Vector3(0.0, ly, w * 0.5), Vector3(w, 0.10, 0.10), steel, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
		BuildingMeshOps.add_box(st, Vector3(0.0, ly, -w * 0.5), Vector3(w, 0.10, 0.10), steel, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
		BuildingMeshOps.add_box(st, Vector3(w * 0.5, ly, 0.0), Vector3(0.10, 0.10, w), steel, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
		BuildingMeshOps.add_box(st, Vector3(-w * 0.5, ly, 0.0), Vector3(0.10, 0.10, w), steel, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	# Twin cross-arms + insulators
	BuildingMeshOps.add_box(st, Vector3(0.0, 8.3, 0.0), Vector3(3.8, 0.16, 0.18), steel, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	BuildingMeshOps.add_box(st, Vector3(0.0, 9.8, 0.0), Vector3(2.8, 0.14, 0.16), steel, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	for ix: float in [-1.75, 1.75]:
		BuildingMeshOps.add_box(st, Vector3(ix, 8.05, 0.0), Vector3(0.14, 0.40, 0.14), Color(0.72, 0.74, 0.76), BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	for ix2: float in [-1.25, 1.25]:
		BuildingMeshOps.add_box(st, Vector3(ix2, 9.56, 0.0), Vector3(0.14, 0.36, 0.14), Color(0.72, 0.74, 0.76), BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	return st.commit()


static func build_street_pole_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood: Color = Color(0.30, 0.25, 0.20)
	var steel: Color = Color(0.28, 0.30, 0.32)
	BuildingMeshOps.add_oct_prism(st, Vector3.ZERO, 0.13, 8.2, 6, wood, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	BuildingMeshOps.add_box(st, Vector3(0.0, 7.65, 0.0), Vector3(1.9, 0.12, 0.14), wood.darkened(0.1), BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	for ix: float in [-0.82, 0.0, 0.82]:
		BuildingMeshOps.add_box(st, Vector3(ix, 7.82, 0.0), Vector3(0.10, 0.22, 0.10), steel.lightened(0.25), BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	return st.commit()


static func _police_station(st: SurfaceTool, lw: float, ld: float, sf: float) -> void:
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.09, 0.0), lw, ld, Color(0.54, 0.52, 0.48), BuildingMeshOps.MAT_STONE, 0.45, sf)
	var bw: float = lw * 0.76
	var bd: float = ld * 0.56
	var bz: float = -ld * 0.12
	var stone: Color = Color(0.76, 0.74, 0.69)
	var blue: Color = Color(0.16, 0.32, 0.56)
	BuildingMeshOps.add_box(st, Vector3(0.0, 4.2, bz), Vector3(bw, 8.4, bd), stone, BuildingMeshOps.MAT_STONE, 0.45, sf, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_parapet_roof(st, Vector3(0.0, 8.4, bz), bw, bd, Color(0.42, 0.43, 0.45), blue, 0.85, 0.45, sf)
	# Entry portico & blue fascia stripe + lit sign
	BuildingMeshOps.add_box(st, Vector3(0.0, 3.6, bz + bd * 0.5 + 1.0), Vector3(bw * 0.54, 0.55, 2.0), blue, BuildingMeshOps.MAT_TRIM, 0.45, sf)
	BuildingMeshOps.add_box(st, Vector3(0.0, 3.92, bz + bd * 0.5 + 1.98), Vector3(bw * 0.42, 0.44, 0.14), Color(0.32, 0.62, 0.96), BuildingMeshOps.MAT_SIGN, 0.45, sf)
	for sx: float in [-bw * 0.22, bw * 0.22]:
		BuildingMeshOps.add_box(st, Vector3(sx, 1.7, bz + bd * 0.5 + 1.7), Vector3(0.32, 3.4, 0.32), stone.lightened(0.08), BuildingMeshOps.MAT_STONE, 0.45, sf)
	# Side garage bay + parked patrol cars
	BuildingMeshOps.add_box(st, Vector3(-lw * 0.26, 2.4, ld * 0.24), Vector3(0.16, 4.8, 0.16), Color(0.68, 0.70, 0.72), BuildingMeshOps.MAT_TRIM, 0.45, sf)
	BuildingMeshOps.add_box(st, Vector3(-lw * 0.26 + 0.65, 4.3, ld * 0.24), Vector3(1.2, 0.75, 0.08), blue, BuildingMeshOps.MAT_TRIM, 0.45, sf)
	for cx: float in [-2.8, 2.8]:
		BuildingMeshOps.add_mini_car(st, Vector3(cx, 0.10, ld * 0.30), Color(0.14, 0.18, 0.26), sf)
		BuildingMeshOps.add_box(st, Vector3(cx, 1.40, ld * 0.30 - 0.1), Vector3(0.92, 0.16, 0.26), Color(0.24, 0.52, 0.96), BuildingMeshOps.MAT_SIGN, 0.45, sf)


static func _fire_station(st: SurfaceTool, lw: float, ld: float, sf: float) -> void:
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.09, 0.0), lw, ld, Color(0.42, 0.41, 0.39), BuildingMeshOps.MAT_STONE, 0.45, sf)
	var bw: float = lw * 0.80
	var bd: float = ld * 0.54
	var bz: float = -ld * 0.14
	var brick: Color = Color(0.68, 0.26, 0.22)
	var red_door: Color = Color(0.76, 0.18, 0.15)
	BuildingMeshOps.add_box(st, Vector3(0.0, 3.8, bz), Vector3(bw, 7.6, bd), brick, BuildingMeshOps.MAT_BRICK, 0.45, sf, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_parapet_roof(st, Vector3(0.0, 7.6, bz), bw, bd, Color(0.38, 0.39, 0.40), Color(0.78, 0.74, 0.68), 0.75, 0.45, sf)
	# Classic corner hose-drying tower
	BuildingMeshOps.add_box(st, Vector3(bw * 0.36, 7.2, bz - bd * 0.18), Vector3(3.0, 14.4, 3.0), brick.darkened(0.05), BuildingMeshOps.MAT_BRICK, 0.45, sf, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_hip_roof(st, Vector3(bw * 0.36, 14.4, bz - bd * 0.18), 3.1, 3.1, 1.5, Color(0.30, 0.32, 0.35), 0.45, sf, 0.2)
	# Twin red apparatus bay doors
	for dx: float in [-bw * 0.24, bw * 0.12]:
		BuildingMeshOps.add_box(st, Vector3(dx, 2.0, bz + bd * 0.5 + 0.08), Vector3(3.1, 3.8, 0.14), red_door, BuildingMeshOps.MAT_TRIM, 0.45, sf)
		BuildingMeshOps.add_box(st, Vector3(dx, 3.1, bz + bd * 0.5 + 0.16), Vector3(2.5, 0.7, 0.04), Color(0.18, 0.24, 0.30), BuildingMeshOps.MAT_TRIM, 0.45, sf)
	# Red fire engine parked on front apron
	BuildingMeshOps.add_box(st, Vector3(-bw * 0.24, 1.15, ld * 0.28), Vector3(2.35, 2.1, 5.4), red_door, BuildingMeshOps.MAT_TRIM, 0.45, sf, BuildingMeshOps.MAT_TRIM)
	BuildingMeshOps.add_box(st, Vector3(-bw * 0.24, 1.55, ld * 0.28 + 1.85), Vector3(2.15, 1.1, 1.3), Color(0.84, 0.84, 0.86), BuildingMeshOps.MAT_TRIM, 0.45, sf)
	BuildingMeshOps.add_box(st, Vector3(-bw * 0.24, 2.30, ld * 0.28 - 0.5), Vector3(0.45, 0.22, 3.6), Color(0.74, 0.76, 0.78), BuildingMeshOps.MAT_TRIM, 0.45, sf)


static func _health_clinic(st: SurfaceTool, lw: float, ld: float, sf: float) -> void:
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.09, 0.0), lw, ld, Color(0.56, 0.55, 0.52), BuildingMeshOps.MAT_STONE, 0.45, sf)
	var bw: float = lw * 0.78
	var bd: float = ld * 0.58
	var bz: float = -ld * 0.10
	var white_wall: Color = Color(0.84, 0.85, 0.84)
	var teal: Color = Color(0.20, 0.52, 0.56)
	BuildingMeshOps.add_box(st, Vector3(0.0, 4.4, bz), Vector3(bw, 8.8, bd), white_wall, BuildingMeshOps.MAT_STONE, 0.45, sf, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(st, Vector3(0.0, 8.95, bz), Vector3(bw + 0.3, 0.48, bd + 0.3), teal, BuildingMeshOps.MAT_TRIM, 0.45, sf, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(st, Vector3(0.0, 9.75, bz - 0.4), Vector3(bw * 0.42, 1.5, bd * 0.42), Color(0.68, 0.70, 0.72), BuildingMeshOps.MAT_TRIM, 0.45, sf, BuildingMeshOps.MAT_ROOF)
	# Red cross medical emblem on front parapet
	var cz_f: float = bz + bd * 0.5 + 0.16
	BuildingMeshOps.add_box(st, Vector3(0.0, 7.6, cz_f), Vector3(0.62, 1.9, 0.14), Color(0.84, 0.18, 0.18), BuildingMeshOps.MAT_SIGN, 0.45, sf)
	BuildingMeshOps.add_box(st, Vector3(0.0, 7.6, cz_f), Vector3(1.9, 0.62, 0.14), Color(0.84, 0.18, 0.18), BuildingMeshOps.MAT_SIGN, 0.45, sf)
	# Covered ambulance bay canopy + parked ambulance
	BuildingMeshOps.add_box(st, Vector3(bw * 0.22, 3.2, ld * 0.26), Vector3(4.8, 0.28, 3.8), white_wall, BuildingMeshOps.MAT_TRIM, 0.45, sf, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(st, Vector3(bw * 0.22 + 2.1, 1.6, ld * 0.26 + 1.6), Vector3(0.24, 3.2, 0.24), teal, BuildingMeshOps.MAT_TRIM, 0.45, sf)
	BuildingMeshOps.add_box(st, Vector3(bw * 0.22, 1.15, ld * 0.26), Vector3(2.15, 2.05, 4.5), Color(0.90, 0.90, 0.88), BuildingMeshOps.MAT_TRIM, 0.45, sf, BuildingMeshOps.MAT_TRIM)
	BuildingMeshOps.add_box(st, Vector3(bw * 0.22, 1.25, ld * 0.26), Vector3(2.22, 0.26, 4.2), Color(0.82, 0.20, 0.18), BuildingMeshOps.MAT_TRIM, 0.45, sf)
	BuildingMeshOps.add_mini_tree(st, Vector3(-lw * 0.36, 0.09, ld * 0.30), 3.6, Color(0.26, 0.38, 0.16), sf)


static func _elementary_school(st: SurfaceTool, lw: float, ld: float, sf: float) -> void:
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.09, 0.0), lw, ld, Color(0.30, 0.39, 0.17), BuildingMeshOps.MAT_LAWN, 0.0, sf)
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.11, ld * 0.22), lw * 0.82, ld * 0.36, Color(0.54, 0.52, 0.47), BuildingMeshOps.MAT_STONE, 0.0, sf)
	var brick: Color = Color(0.74, 0.39, 0.26)
	var cream: Color = Color(0.82, 0.78, 0.68)
	var roof: Color = Color(0.34, 0.38, 0.44)
	# Main classroom wing + side wing (L-shape)
	BuildingMeshOps.add_box(st, Vector3(-1.2, 3.6, -ld * 0.22), Vector3(lw * 0.66, 7.2, 5.8), brick, BuildingMeshOps.MAT_BRICK, 0.0, sf, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_gable_roof(st, Vector3(-1.2, 7.2, -ld * 0.22), lw * 0.66, 5.8, 2.2, roof, cream, BuildingMeshOps.MAT_WALL, 0.0, sf)
	BuildingMeshOps.add_box(st, Vector3(lw * 0.26, 3.6, 0.4), Vector3(4.6, 7.2, ld * 0.52), brick, BuildingMeshOps.MAT_BRICK, 0.0, sf, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_hip_roof(st, Vector3(lw * 0.26, 7.2, 0.4), 4.6, ld * 0.52, 1.8, roof, 0.0, sf)
	# Clock cupola & flagpole
	BuildingMeshOps.add_box(st, Vector3(-1.2, 9.8, -ld * 0.22), Vector3(1.8, 2.2, 1.8), cream, BuildingMeshOps.MAT_TRIM, 0.0, sf)
	BuildingMeshOps.add_hip_roof(st, Vector3(-1.2, 10.9, -ld * 0.22), 1.9, 1.9, 1.3, roof, 0.0, sf, 0.1)
	BuildingMeshOps.add_box(st, Vector3(lw * 0.05, 3.4, ld * 0.38), Vector3(0.14, 6.8, 0.14), Color(0.70, 0.72, 0.74), BuildingMeshOps.MAT_TRIM, 0.0, sf)
	BuildingMeshOps.add_box(st, Vector3(lw * 0.05 + 0.65, 6.2, ld * 0.38), Vector3(1.2, 0.75, 0.08), Color(0.84, 0.64, 0.18), BuildingMeshOps.MAT_TRIM, 0.0, sf)
	# Playground court + bright play structure
	BuildingMeshOps.add_flat_slab(st, Vector3(-lw * 0.22, 0.13, ld * 0.20), 5.6, 4.4, Color(0.26, 0.46, 0.56), BuildingMeshOps.MAT_TRIM, 0.0, sf)
	BuildingMeshOps.add_box(st, Vector3(-lw * 0.28, 1.1, ld * 0.22), Vector3(1.6, 1.8, 1.6), Color(0.82, 0.54, 0.16), BuildingMeshOps.MAT_TRIM, 0.0, sf)
	BuildingMeshOps.add_box(st, Vector3(-lw * 0.16, 0.9, ld * 0.22), Vector3(2.2, 0.12, 0.6), Color(0.82, 0.24, 0.22), BuildingMeshOps.MAT_TRIM, 0.0, sf)


static func _city_park(st: SurfaceTool, lw: float, ld: float, variant: int, sf: float) -> void:
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.09, 0.0), lw, ld, Color(0.27, 0.37, 0.15), BuildingMeshOps.MAT_LAWN, 0.0, sf)
	# Stone cross-paths
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.11, 0.0), 1.3, ld, Color(0.56, 0.53, 0.47), BuildingMeshOps.MAT_STONE, 0.0, sf)
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.11, 0.0), lw, 1.3, Color(0.56, 0.53, 0.47), BuildingMeshOps.MAT_STONE, 0.0, sf)
	if variant % 2 == 0:
		# Pond / fountain plaza
		BuildingMeshOps.add_oct_prism(st, Vector3(0.0, 0.11, 0.0), 2.1, 0.24, 8, Color(0.58, 0.56, 0.52), BuildingMeshOps.MAT_STONE, 0.0, sf)
		BuildingMeshOps.add_oct_prism(st, Vector3(0.0, 0.22, 0.0), 1.7, 0.16, 8, Color(0.18, 0.44, 0.58), BuildingMeshOps.MAT_GLASS, 0.85, sf)
		BuildingMeshOps.add_oct_prism(st, Vector3(0.0, 0.34, 0.0), 0.34, 0.72, 6, Color(0.64, 0.62, 0.58), BuildingMeshOps.MAT_STONE, 0.0, sf)
	else:
		# Mini playground swing + benches
		BuildingMeshOps.add_flat_slab(st, Vector3(-1.4, 0.12, 1.4), 2.8, 2.6, Color(0.64, 0.52, 0.36), BuildingMeshOps.MAT_TRIM, 0.0, sf)
		BuildingMeshOps.add_box(st, Vector3(-1.4, 1.2, 1.4), Vector3(1.8, 0.14, 0.14), Color(0.80, 0.24, 0.22), BuildingMeshOps.MAT_TRIM, 0.0, sf)
		BuildingMeshOps.add_box(st, Vector3(-2.2, 0.6, 1.4), Vector3(0.14, 1.2, 0.14), Color(0.32, 0.34, 0.36), BuildingMeshOps.MAT_TRIM, 0.0, sf)
		BuildingMeshOps.add_box(st, Vector3(-0.6, 0.6, 1.4), Vector3(0.14, 1.2, 0.14), Color(0.32, 0.34, 0.36), BuildingMeshOps.MAT_TRIM, 0.0, sf)
	# Park lamp post + benches + lush corner trees
	BuildingMeshOps.add_oct_prism(st, Vector3(1.9, 0.09, -1.7), 0.09, 3.2, 6, Color(0.20, 0.22, 0.24), BuildingMeshOps.MAT_TRIM, 0.0, sf)
	BuildingMeshOps.add_box(st, Vector3(1.9, 3.35, -1.7), Vector3(0.42, 0.34, 0.42), Color(1.0, 0.88, 0.62), BuildingMeshOps.MAT_SIGN, 0.0, sf)
	BuildingMeshOps.add_box(st, Vector3(2.1, 0.36, 1.4), Vector3(1.4, 0.36, 0.46), Color(0.42, 0.28, 0.18), BuildingMeshOps.MAT_TRIM, 0.0, sf)
	BuildingMeshOps.add_box(st, Vector3(-2.1, 0.36, -1.5), Vector3(1.4, 0.36, 0.46), Color(0.42, 0.28, 0.18), BuildingMeshOps.MAT_TRIM, 0.0, sf)
	BuildingMeshOps.add_mini_tree(st, Vector3(2.6, 0.09, -2.5), 5.2, Color(0.24, 0.36, 0.14), sf)
	BuildingMeshOps.add_mini_tree(st, Vector3(-2.6, 0.09, 2.5), 4.4, Color(0.28, 0.39, 0.16), sf)


static func _coal_plant(st: SurfaceTool, lw: float, ld: float) -> void:
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.09, 0.0), lw * 1.06, ld * 1.06, Color(0.32, 0.30, 0.28), BuildingMeshOps.MAT_STONE, 1.0, 0.1)
	# Heavy brick boiler house & turbine hall with steel band girders
	BuildingMeshOps.add_box(st, Vector3(-1.4, 5.2, -1.6), Vector3(9.4, 10.4, 8.2), Color(0.48, 0.36, 0.30), BuildingMeshOps.MAT_BRICK, 1.0, 0.1, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(st, Vector3(-1.4, 8.0, -1.6), Vector3(9.6, 0.35, 8.4), Color(0.28, 0.30, 0.32), BuildingMeshOps.MAT_TRIM, 1.0, 0.1)
	BuildingMeshOps.add_box(st, Vector3(3.4, 3.2, 2.2), Vector3(5.6, 6.4, 5.6), Color(0.46, 0.47, 0.48), BuildingMeshOps.MAT_STONE, 1.0, 0.1, BuildingMeshOps.MAT_ROOF)
	# Twin tall concrete smokestacks with red warning bands & night aviation beacons
	for sx: float in [-3.4, 0.8]:
		BuildingMeshOps.add_oct_prism(st, Vector3(sx, 0.1, -4.4), 1.35, 22.0, 10, Color(0.56, 0.54, 0.50), BuildingMeshOps.MAT_STONE, 1.0, 0.1)
		BuildingMeshOps.add_oct_prism(st, Vector3(sx, 19.8, -4.4), 1.42, 1.6, 10, Color(0.76, 0.24, 0.18), BuildingMeshOps.MAT_TRIM, 1.0, 0.1)
		BuildingMeshOps.add_box(st, Vector3(sx, 22.35, -4.4), Vector3(0.45, 0.45, 0.45), Color(0.95, 0.20, 0.16), BuildingMeshOps.MAT_SIGN, 1.0, 0.1)
	# Dark coal pile & sloped conveyor chute + transformer block
	BuildingMeshOps.add_oct_prism(st, Vector3(-4.2, 0.09, 4.4), 2.8, 2.4, 7, Color(0.14, 0.14, 0.15), BuildingMeshOps.MAT_ROOF, 1.0, 0.1)
	_add_strut(st, Vector3(-3.8, 1.6, 4.0), Vector3(-1.8, 6.8, -0.5), 0.72, Color(0.36, 0.37, 0.39))
	BuildingMeshOps.add_box(st, Vector3(4.2, 1.5, -3.4), Vector3(3.0, 2.8, 3.0), Color(0.52, 0.54, 0.56), BuildingMeshOps.MAT_TRIM, 1.0, 0.1)
	BuildingMeshOps.add_oct_prism(st, Vector3(3.5, 2.9, -3.4), 0.24, 1.6, 6, Color(0.76, 0.78, 0.80), BuildingMeshOps.MAT_TRIM, 1.0, 0.1)
	BuildingMeshOps.add_oct_prism(st, Vector3(4.9, 2.9, -3.4), 0.24, 1.6, 6, Color(0.76, 0.78, 0.80), BuildingMeshOps.MAT_TRIM, 1.0, 0.1)


static func _gas_plant(st: SurfaceTool, lw: float, ld: float) -> void:
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.09, 0.0), lw * 1.06, ld * 1.06, Color(0.38, 0.39, 0.40), BuildingMeshOps.MAT_STONE, 1.0, 0.3)
	BuildingMeshOps.add_box(st, Vector3(-1.6, 3.6, -1.0), Vector3(8.6, 7.2, 7.4), Color(0.58, 0.60, 0.62), BuildingMeshOps.MAT_STONE, 1.0, 0.3, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_box(st, Vector3(-1.6, 4.4, -1.0), Vector3(8.8, 0.32, 7.6), Color(0.32, 0.34, 0.36), BuildingMeshOps.MAT_TRIM, 1.0, 0.3)
	BuildingMeshOps.add_box(st, Vector3(-1.6, 7.35, -1.0), Vector3(8.8, 0.45, 7.6), Color(0.24, 0.44, 0.56), BuildingMeshOps.MAT_TRIM, 1.0, 0.3, BuildingMeshOps.MAT_ROOF)
	# Twin clean steel exhaust stacks + beacons
	for sx: float in [-3.8, 0.2]:
		BuildingMeshOps.add_oct_prism(st, Vector3(sx, 7.2, -3.2), 0.78, 9.5, 8, Color(0.68, 0.70, 0.72), BuildingMeshOps.MAT_TRIM, 1.0, 0.3)
		BuildingMeshOps.add_box(st, Vector3(sx, 16.95, -3.2), Vector3(0.35, 0.35, 0.35), Color(0.95, 0.20, 0.16), BuildingMeshOps.MAT_SIGN, 1.0, 0.3)
	# Cylindrical silver gas storage tank + pipes
	BuildingMeshOps.add_oct_prism(st, Vector3(4.2, 0.09, 2.2), 2.4, 5.8, 12, Color(0.74, 0.76, 0.78), BuildingMeshOps.MAT_TRIM, 1.0, 0.3)
	BuildingMeshOps.add_box(st, Vector3(1.2, 1.4, 2.2), Vector3(4.2, 0.5, 0.5), Color(0.80, 0.64, 0.18), BuildingMeshOps.MAT_TRIM, 1.0, 0.3)


static func _wind_turbine_tower(st: SurfaceTool) -> void:
	BuildingMeshOps.add_oct_prism(st, Vector3.ZERO, 2.2, 0.5, 8, Color(0.54, 0.54, 0.52), BuildingMeshOps.MAT_STONE, 0.0, 0.0)
	BuildingMeshOps.add_oct_prism(st, Vector3(0.0, 0.4, 0.0), 0.75, 11.0, 10, Color(0.84, 0.85, 0.86), BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	BuildingMeshOps.add_oct_prism(st, Vector3(0.0, 11.0, 0.0), 0.50, 11.0, 10, Color(0.86, 0.87, 0.88), BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	BuildingMeshOps.add_box(st, Vector3(0.0, 22.0, -0.5), Vector3(1.15, 1.25, 2.7), Color(0.86, 0.87, 0.88), BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	BuildingMeshOps.add_box(st, Vector3(0.0, 22.85, -1.2), Vector3(0.34, 0.36, 0.34), Color(0.95, 0.20, 0.16), BuildingMeshOps.MAT_SIGN, 0.0, 0.0)


static func _water_tower(st: SurfaceTool) -> void:
	var steel: Color = Color(0.42, 0.46, 0.50)
	var tank: Color = Color(0.68, 0.78, 0.84)
	BuildingMeshOps.add_oct_prism(st, Vector3.ZERO, 2.8, 0.45, 8, Color(0.52, 0.51, 0.49), BuildingMeshOps.MAT_STONE, 0.0, 0.0)
	for sx: float in [-1.5, 1.5]:
		for sz: float in [-1.5, 1.5]:
			_add_strut(st, Vector3(sx, 0.4, sz), Vector3(sx * 0.72, 10.6, sz * 0.72), 0.24, steel)
	BuildingMeshOps.add_oct_prism(st, Vector3(0.0, 0.4, 0.0), 0.48, 10.6, 8, steel.lightened(0.08), BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	BuildingMeshOps.add_oct_prism(st, Vector3(0.0, 10.4, 0.0), 2.7, 0.35, 10, steel, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	BuildingMeshOps.add_oct_prism(st, Vector3(0.0, 10.75, 0.0), 2.45, 4.6, 12, tank, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	BuildingMeshOps.add_oct_prism(st, Vector3(0.0, 12.6, 0.0), 2.50, 0.65, 12, Color(0.22, 0.46, 0.68), BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	BuildingMeshOps.add_oct_prism(st, Vector3(0.0, 15.35, 0.0), 2.15, 0.85, 12, tank.lightened(0.05), BuildingMeshOps.MAT_ROOF, 0.0, 0.0)
	BuildingMeshOps.add_oct_prism(st, Vector3(0.0, 16.20, 0.0), 1.15, 0.65, 10, tank.lightened(0.05), BuildingMeshOps.MAT_ROOF, 0.0, 0.0)


static func _water_pump(st: SurfaceTool, lw: float, ld: float) -> void:
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.09, 0.0), lw, ld, Color(0.50, 0.50, 0.48), BuildingMeshOps.MAT_STONE, 0.45, 0.4)
	BuildingMeshOps.add_box(st, Vector3(-2.6, 2.7, -1.8), Vector3(6.8, 5.4, 6.2), Color(0.68, 0.46, 0.36), BuildingMeshOps.MAT_BRICK, 0.45, 0.4, BuildingMeshOps.MAT_ROOF)
	BuildingMeshOps.add_parapet_roof(st, Vector3(-2.6, 5.4, -1.8), 6.8, 6.2, Color(0.40, 0.42, 0.44), Color(0.76, 0.74, 0.70), 0.5, 0.45, 0.4)
	# Twin blue filtration settling basins + intake pipes
	BuildingMeshOps.add_oct_prism(st, Vector3(3.4, 0.1, -2.0), 2.3, 1.4, 10, Color(0.54, 0.54, 0.52), BuildingMeshOps.MAT_STONE, 0.45, 0.4)
	BuildingMeshOps.add_oct_prism(st, Vector3(3.4, 1.2, -2.0), 1.95, 0.35, 10, Color(0.18, 0.50, 0.68), BuildingMeshOps.MAT_GLASS, 0.85, 0.4)
	BuildingMeshOps.add_oct_prism(st, Vector3(3.4, 0.1, 3.0), 2.3, 1.4, 10, Color(0.54, 0.54, 0.52), BuildingMeshOps.MAT_STONE, 0.45, 0.4)
	BuildingMeshOps.add_oct_prism(st, Vector3(3.4, 1.2, 3.0), 1.95, 0.35, 10, Color(0.18, 0.50, 0.68), BuildingMeshOps.MAT_GLASS, 0.85, 0.4)
	BuildingMeshOps.add_box(st, Vector3(-2.0, 1.1, 4.4), Vector3(0.65, 0.65, 5.2), Color(0.24, 0.48, 0.66), BuildingMeshOps.MAT_TRIM, 0.45, 0.4)
	BuildingMeshOps.add_box(st, Vector3(-0.6, 1.1, 4.4), Vector3(0.65, 0.65, 5.2), Color(0.24, 0.48, 0.66), BuildingMeshOps.MAT_TRIM, 0.45, 0.4)


static func _add_strut(st: SurfaceTool, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var dir: Vector3 = b - a
	var len_m: float = dir.length()
	if len_m < 0.05:
		return
	var u: Vector3 = dir / len_m
	var ref: Vector3 = Vector3.RIGHT if absf(u.dot(Vector3.UP)) > 0.9 else Vector3.UP
	var r: Vector3 = u.cross(ref).normalized() * (w * 0.5)
	var f: Vector3 = r.cross(u).normalized() * (w * 0.5)
	var p0: Vector3 = a - r - f
	var p1: Vector3 = a + r - f
	var p2: Vector3 = a + r + f
	var p3: Vector3 = a - r + f
	var q0: Vector3 = b - r - f
	var q1: Vector3 = b + r - f
	var q2: Vector3 = b + r + f
	var q3: Vector3 = b - r + f
	var c: Color = Color(col.r, col.g, col.b, BuildingMeshOps.MAT_TRIM)
	BuildingMeshOps._quad(st, p0, q0, q1, p1, Vector2.ZERO, Vector2(0.0, len_m), Vector2(w, len_m), Vector2(w, 0.0), c, Vector2.ZERO, -f.normalized())
	BuildingMeshOps._quad(st, p2, q2, q3, p3, Vector2.ZERO, Vector2(0.0, len_m), Vector2(w, len_m), Vector2(w, 0.0), c, Vector2.ZERO, f.normalized())
	BuildingMeshOps._quad(st, p1, q1, q2, p2, Vector2.ZERO, Vector2(0.0, len_m), Vector2(w, len_m), Vector2(w, 0.0), c, Vector2.ZERO, r.normalized())
	BuildingMeshOps._quad(st, p3, q3, q0, p0, Vector2.ZERO, Vector2(0.0, len_m), Vector2(w, len_m), Vector2(w, 0.0), c, Vector2.ZERO, -r.normalized())


static func _add_blade(st: SurfaceTool, dir: Vector3, perp: Vector3, length_m: float, white: Color, red: Color) -> void:
	var a0: Vector3 = dir * 0.4 + perp * 0.24
	var a1: Vector3 = dir * 0.4 - perp * 0.24
	var m0: Vector3 = dir * (length_m * 0.72) + perp * 0.14
	var m1: Vector3 = dir * (length_m * 0.72) - perp * 0.14
	var t0: Vector3 = dir * length_m + perp * 0.06
	var t1: Vector3 = dir * length_m - perp * 0.06
	var cw: Color = Color(white.r, white.g, white.b, BuildingMeshOps.MAT_TRIM)
	var cr: Color = Color(red.r, red.g, red.b, BuildingMeshOps.MAT_TRIM)
	var zf: Vector3 = Vector3(0.0, 0.0, 0.12)
	var zb: Vector3 = Vector3(0.0, 0.0, -0.12)
	BuildingMeshOps._quad(st, a1 + zf, m1 + zf, m0 + zf, a0 + zf, Vector2.ZERO, Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), cw, Vector2.ZERO, Vector3(0.0, 0.0, 1.0))
	BuildingMeshOps._quad(st, a0 + zb, m0 + zb, m1 + zb, a1 + zb, Vector2.ZERO, Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), cw, Vector2.ZERO, Vector3(0.0, 0.0, -1.0))
	BuildingMeshOps._quad(st, m1 + zf, t1 + zf, t0 + zf, m0 + zf, Vector2.ZERO, Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), cr, Vector2.ZERO, Vector3(0.0, 0.0, 1.0))
	BuildingMeshOps._quad(st, m0 + zb, t0 + zb, t1 + zb, m1 + zb, Vector2.ZERO, Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), cr, Vector2.ZERO, Vector3(0.0, 0.0, -1.0))
