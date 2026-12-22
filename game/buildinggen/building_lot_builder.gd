class_name BuildingLotBuilder
extends RefCounted
## Builds designed road-facing lots (+Z = street front): lawn/plaza, paths, driveways, parked cars, fences/hedges, sheds, pools, bins, trees.

const CAR_COLORS: Array[Color] = [
	Color(0.56, 0.22, 0.20),
	Color(0.22, 0.34, 0.50),
	Color(0.68, 0.69, 0.70),
	Color(0.24, 0.26, 0.28),
	Color(0.32, 0.42, 0.32),
	Color(0.68, 0.58, 0.40),
]


static func add_residential_lot(st: SurfaceTool, lw: float, ld: float, house_w: float, _house_d: float, tier: int, rng: RandomNumberGenerator, seed_f: float, abandoned: bool, garage_side: float = 1.0) -> void:
	var lawn_col: Color = Color(0.26, 0.27, 0.13) if abandoned else Color(0.27, 0.35, 0.14)
	var pave_col: Color = Color(0.52, 0.50, 0.46)
	var fence_col: Color = Color(0.46, 0.37, 0.27) if rng.randf() < 0.55 else Color(0.20, 0.29, 0.12)
	var fence_mat: float = BuildingMeshOps.MAT_TRIM if fence_col.r > 0.3 else BuildingMeshOps.MAT_LAWN

	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.08, 0.0), lw, ld, lawn_col, BuildingMeshOps.MAT_LAWN, 0.0, seed_f)
	BuildingMeshOps.add_flat_slab(st, Vector3(-garage_side * 0.6, 0.11, ld * 0.5 - 2.0), 1.35, 4.0, pave_col, BuildingMeshOps.MAT_STONE, 0.0, seed_f)

	if lw >= 12.0:
		var drv_x: float = garage_side * (lw * 0.5 - 2.2)
		BuildingMeshOps.add_flat_slab(st, Vector3(drv_x, 0.11, ld * 0.22), 2.85, ld * 0.56, Color(0.36, 0.35, 0.34), BuildingMeshOps.MAT_STONE, 0.0, seed_f)
		if not abandoned and rng.randf() < 0.52:
			var cc: Color = CAR_COLORS[rng.randi_range(0, CAR_COLORS.size() - 1)]
			BuildingMeshOps.add_mini_car(st, Vector3(drv_x, 0.09, ld * 0.28), cc, seed_f)

	var fx: float = lw * 0.5 - 0.18
	var fz: float = ld * 0.5 - 0.18
	var fh: float = 1.05
	BuildingMeshOps.add_box(st, Vector3(0.0, fh * 0.5, -fz), Vector3(lw - 0.2, fh, 0.20), fence_col, fence_mat, 0.0, seed_f)
	BuildingMeshOps.add_box(st, Vector3(-fx, fh * 0.5, -ld * 0.12), Vector3(0.20, fh, ld * 0.72), fence_col, fence_mat, 0.0, seed_f)
	BuildingMeshOps.add_box(st, Vector3(fx, fh * 0.5, -ld * 0.12), Vector3(0.20, fh, ld * 0.72), fence_col, fence_mat, 0.0, seed_f)

	if ld >= 12.0 and not abandoned:
		if tier >= 3 and lw >= 12.0:
			BuildingMeshOps.add_flat_slab(st, Vector3(-1.2 * garage_side, 0.09, -ld * 0.32), 4.6, 2.8, pave_col.lightened(0.06), BuildingMeshOps.MAT_STONE, 0.0, seed_f)
			BuildingMeshOps.add_flat_slab(st, Vector3(-1.2 * garage_side, 0.11, -ld * 0.32), 3.7, 2.0, Color(0.18, 0.48, 0.62), BuildingMeshOps.MAT_GLASS, 0.0, seed_f)
		elif rng.randf() < 0.65:
			var shed_x: float = -garage_side * lw * 0.30
			BuildingMeshOps.add_box(st, Vector3(shed_x, 1.02, -ld * 0.34), Vector3(2.2, 2.0, 1.9), Color(0.44, 0.35, 0.26), BuildingMeshOps.MAT_TRIM, 0.0, seed_f, BuildingMeshOps.MAT_ROOF)
			BuildingMeshOps.add_gable_roof(st, Vector3(shed_x, 2.02, -ld * 0.34), 2.2, 1.9, 0.65, Color(0.42, 0.38, 0.34), Color(0.44, 0.35, 0.26), BuildingMeshOps.MAT_TRIM, 0.0, seed_f, 0.15)
	var t_x: float = -garage_side * lw * 0.37
	if absf(t_x) > house_w * 0.42:
		BuildingMeshOps.add_mini_tree(st, Vector3(t_x, 0.04, -ld * 0.24), rng.randf_range(3.8, 5.4), Color(0.24, 0.35, 0.14), seed_f)
	if not abandoned and rng.randf() < 0.72:
		var ft_x: float = -garage_side * lw * 0.32
		BuildingMeshOps.add_oct_prism(st, Vector3(ft_x, 0.04, ld * 0.34), 0.72, 0.82, 6, Color(0.22, 0.33, 0.13), BuildingMeshOps.MAT_LAWN, 0.0, seed_f)
	BuildingMeshOps.add_box(st, Vector3(-garage_side * (lw * 0.42), 0.42, ld * 0.12), Vector3(0.55, 0.84, 0.55), Color(0.20, 0.27, 0.23), BuildingMeshOps.MAT_TRIM, 0.0, seed_f)


static func add_shop_lot(st: SurfaceTool, lw: float, ld: float, parking: bool, seed_f: float) -> void:
	var pave: Color = Color(0.53, 0.51, 0.48) if not parking else Color(0.29, 0.29, 0.28)
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.09, 0.0), lw, ld, pave, BuildingMeshOps.MAT_STONE, 0.45, seed_f)
	if parking:
		var n_stalls: int = maxi(2, int(lw / 3.2))
		for i: int in range(n_stalls):
			var px: float = -lw * 0.42 + float(i) * (lw * 0.84 / float(maxi(1, n_stalls - 1)))
			BuildingMeshOps.add_flat_slab(st, Vector3(px, 0.12, ld * 0.30), 0.12, 3.2, Color(0.84, 0.82, 0.76), BuildingMeshOps.MAT_TRIM, 0.45, seed_f)
		if n_stalls >= 3:
			BuildingMeshOps.add_mini_car(st, Vector3(-lw * 0.22, 0.12, ld * 0.28), CAR_COLORS[int(seed_f * 100.0) % CAR_COLORS.size()], seed_f)


static func add_office_plaza(st: SurfaceTool, lw: float, ld: float, seed_f: float) -> void:
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.09, 0.0), lw, ld, Color(0.56, 0.54, 0.50), BuildingMeshOps.MAT_STONE, 0.85, seed_f)
	for sx: float in [-1.0, 1.0]:
		var px: float = sx * (lw * 0.36)
		var pz: float = ld * 0.38
		BuildingMeshOps.add_box(st, Vector3(px, 0.32, pz), Vector3(2.4, 0.64, 1.8), Color(0.44, 0.42, 0.38), BuildingMeshOps.MAT_STONE, 0.85, seed_f)
		BuildingMeshOps.add_box(st, Vector3(px, 0.68, pz), Vector3(2.0, 0.12, 1.4), Color(0.24, 0.34, 0.14), BuildingMeshOps.MAT_LAWN, 0.85, seed_f)
		BuildingMeshOps.add_mini_tree(st, Vector3(px, 0.65, pz), 3.6, Color(0.25, 0.36, 0.15), seed_f)


static func add_industrial_yard(st: SurfaceTool, lw: float, ld: float, seed_f: float) -> void:
	BuildingMeshOps.add_flat_slab(st, Vector3(0.0, 0.08, 0.0), lw, ld, Color(0.34, 0.33, 0.31), BuildingMeshOps.MAT_STONE, 1.0, seed_f)
	BuildingMeshOps.add_box(st, Vector3(0.0, 0.6, -ld * 0.48), Vector3(lw - 0.2, 1.2, 0.16), Color(0.40, 0.40, 0.38), BuildingMeshOps.MAT_TRIM, 1.0, seed_f)


static func build_scaffolding_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel: Color = Color(0.62, 0.64, 0.66)
	var plank: Color = Color(0.68, 0.50, 0.26)
	var crane: Color = Color(0.84, 0.62, 0.16)
	for sx: float in [-0.45, 0.45]:
		for sz: float in [-0.45, 0.45]:
			BuildingMeshOps.add_box(st, Vector3(sx, 0.5, sz), Vector3(0.05, 1.0, 0.05), steel, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	for ly: float in [0.33, 0.66, 0.96]:
		BuildingMeshOps.add_box(st, Vector3(0.0, ly, 0.45), Vector3(0.95, 0.04, 0.08), plank, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
		BuildingMeshOps.add_box(st, Vector3(0.0, ly, -0.45), Vector3(0.95, 0.04, 0.08), plank, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
		BuildingMeshOps.add_box(st, Vector3(0.45, ly, 0.0), Vector3(0.08, 0.04, 0.95), plank, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
		BuildingMeshOps.add_box(st, Vector3(-0.45, ly, 0.0), Vector3(0.08, 0.04, 0.95), plank, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	# Compact rooftop jib crane
	BuildingMeshOps.add_box(st, Vector3(0.28, 0.72, -0.25), Vector3(0.07, 1.44, 0.07), crane, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	BuildingMeshOps.add_box(st, Vector3(0.05, 1.42, -0.25), Vector3(0.92, 0.06, 0.06), crane, BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	return st.commit()
