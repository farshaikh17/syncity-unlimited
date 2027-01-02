class_name TransportLandmarks
extends RefCounted
## Meshes for the airport and the seaport. Same rules as LandmarkBuilder: +Z is the street front, meters.

const LB := preload("res://game/buildinggen/landmark_builder.gd")
const OPS := preload("res://game/buildinggen/building_mesh_ops.gd")
const TRIM: float = OPS.MAT_TRIM
const STONE: float = OPS.MAT_STONE
const ROOF: float = OPS.MAT_ROOF
const GLASS: float = OPS.MAT_GLASS
const SIGN: float = OPS.MAT_SIGN
const TARMAC: Color = Color(0.27, 0.28, 0.30)
const QUAY: Color = Color(0.55, 0.55, 0.53)


## Returns false when this file has no model for def_id.
static func build(st: SurfaceTool, def_id: String, w: float, d: float) -> bool:
	match def_id:
		"airport":
			_airport(st, w, d)
		"seaport":
			_seaport(st, w, d)
		"passenger_station":
			_passenger_station(st, w, d, 0)
		"freight_hub":
			_passenger_station(st, w, d, 1)
		"grand_station":
			_passenger_station(st, w, d, 2)
		"ferry_terminal":
			_ferry_terminal(st, w, d, 0)
		"car_ferry":
			_ferry_terminal(st, w, d, 1)
		"harbour":
			_ferry_terminal(st, w, d, 2)
		"cruise_port":
			_ferry_terminal(st, w, d, 3)
		_:
			return false
	return true


static func _airport(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, TARMAC, STONE)
	# Runway along the back with centre dashes
	OPS.add_box(st, Vector3(0.0, 0.2, -d * 0.30), Vector3(w * 0.94, 0.15, d * 0.16), Color(0.18, 0.18, 0.20), STONE, 1.0, 0.2)
	for i: int in range(9):
		var x: float = lerpf(-0.42, 0.42, float(i) / 8.0) * w
		OPS.add_box(st, Vector3(x, 0.32, -d * 0.30), Vector3(w * 0.05, 0.05, 0.5), LB.WHITE, TRIM, 1.0, 0.2)
	# Terminal with glass front and a low control tower
	OPS.add_box(st, Vector3(-w * 0.12, 3.0, d * 0.12), Vector3(w * 0.52, 6.0, d * 0.20), Color(0.78, 0.78, 0.76), STONE, 0.9, 0.4, ROOF)
	OPS.add_box(st, Vector3(-w * 0.12, 2.6, d * 0.225), Vector3(w * 0.48, 4.0, 0.3), Color(0.45, 0.62, 0.70), GLASS, 0.5, 0.3)
	LB.add_frustum(st, Vector3(w * 0.22, 0.0, d * 0.10), 1.6, 1.2, 14.0, 12, LB.WHITE, TRIM, false)
	LB.add_frustum(st, Vector3(w * 0.22, 14.0, d * 0.10), 2.8, 3.4, 2.6, 12, Color(0.40, 0.58, 0.66), GLASS, false)
	LB.add_frustum(st, Vector3(w * 0.22, 16.6, d * 0.10), 3.6, 0.5, 0.8, 12, LB.WHITE, TRIM)
	# Two parked planes on the apron
	for px: float in [-0.30, 0.10]:
		_plane(st, Vector3(px * w, 0.2, -d * 0.06), 1.0)


## A small airliner: body, wings and tail, nose to +X.
static func _plane(st: SurfaceTool, p: Vector3, s: float) -> void:
	OPS.add_box(st, p + Vector3(0.0, 1.5 * s, 0.0), Vector3(9.0, 1.7, 1.7) * s, LB.WHITE, TRIM, 1.0, 0.2)
	OPS.add_box(st, p + Vector3(0.5 * s, 1.3 * s, 0.0), Vector3(2.0, 0.2, 9.0) * s, Color(0.80, 0.80, 0.82), TRIM, 1.0, 0.2)
	OPS.add_box(st, p + Vector3(-4.2 * s, 2.6 * s, 0.0), Vector3(1.2, 2.2, 0.2) * s, Color(0.72, 0.20, 0.16), TRIM, 1.0, 0.2)
	OPS.add_box(st, p + Vector3(-4.2 * s, 1.8 * s, 0.0), Vector3(1.0, 0.15, 3.4) * s, Color(0.80, 0.80, 0.82), TRIM, 1.0, 0.2)


static func _seaport(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, QUAY, STONE)
	# Container stacks in colour rows
	var cols: Array[Color] = [Color(0.70, 0.22, 0.16), Color(0.20, 0.38, 0.62), Color(0.84, 0.62, 0.18), Color(0.24, 0.50, 0.34)]
	for row: int in range(3):
		for i: int in range(5):
			var stack: int = 1 + (row + i) % 3
			for level: int in range(stack):
				OPS.add_box(st, Vector3(lerpf(-0.36, 0.36, float(i) / 4.0) * w, 1.25 + 2.5 * float(level), lerpf(-0.12, 0.28, float(row) / 2.0) * d),
					Vector3(w * 0.10, 2.4, d * 0.09), cols[(row * 2 + i + level) % cols.size()], TRIM, 1.0, 0.2 + float(i) * 0.1)
	# Two gantry cranes at the quay edge
	for cx: float in [-0.25, 0.25]:
		for sx: float in [-1.0, 1.0]:
			LB.add_beam(st, Vector3(cx * w + sx * 3.0, 0.0, -d * 0.40), Vector3(cx * w + sx * 3.0, 17.0, -d * 0.40), 0.7, LB.STEEL)
		LB.add_beam(st, Vector3(cx * w, 17.0, -d * 0.46), Vector3(cx * w, 17.0, -d * 0.04), 1.0, Color(0.80, 0.30, 0.16))
		OPS.add_box(st, Vector3(cx * w, 15.5, -d * 0.20), Vector3(1.6, 1.6, 1.6), LB.DARK, TRIM, 1.0, 0.2)
	# Harbour office
	OPS.add_box(st, Vector3(w * 0.34, 2.5, d * 0.38), Vector3(w * 0.18, 5.0, d * 0.14), Color(0.82, 0.80, 0.74), STONE, 0.9, 0.4, ROOF)


static func _passenger_station(st: SurfaceTool, w: float, d: float, level: int) -> void:
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	# Track bed along rear
	OPS.add_box(st, Vector3(0.0, 0.1, -d * 0.30), Vector3(w * 0.96, 0.12, d * 0.24), Color(0.22, 0.22, 0.24), STONE)
	# Parallel steel rails
	for rz: float in [-0.36, -0.32, -0.26, -0.22]:
		OPS.add_box(st, Vector3(0.0, 0.22, rz * d), Vector3(w * 0.94, 0.08, 0.25), LB.STEEL, TRIM)
	# Raised passenger platform
	OPS.add_box(st, Vector3(0.0, 0.45, -d * 0.15), Vector3(w * 0.88, 0.5, d * 0.10), LB.CONCRETE, STONE)
	# Platform shelter canopy
	for cx: float in [-0.32, -0.12, 0.12, 0.32]:
		LB.add_beam(st, Vector3(cx * w, 0.45, -d * 0.15), Vector3(cx * w, 4.2, -d * 0.15), 0.3, LB.STEEL)
	OPS.add_box(st, Vector3(0.0, 4.3, -d * 0.15), Vector3(w * 0.82, 0.2, d * 0.14), Color(0.35, 0.42, 0.48), ROOF)
	# Station concourse hall
	var hall_h: float = 7.5 if level < 2 else 11.0
	OPS.add_box(st, Vector3(0.0, hall_h * 0.5, d * 0.14), Vector3(w * 0.56, hall_h, d * 0.32), Color(0.72, 0.44, 0.36), LB.BRICK, 0.9, 0.4, ROOF)
	# Arched glass portal and clock
	OPS.add_box(st, Vector3(0.0, hall_h * 0.45, d * 0.305), Vector3(w * 0.32, hall_h * 0.65, 0.3), Color(0.35, 0.55, 0.68), GLASS, 0.6, 0.3)
	LB.add_frustum(st, Vector3(0.0, hall_h * 0.85, d * 0.31), 0.9, 0.9, 0.25, 8, LB.WHITE, TRIM)
	if level >= 1:
		# Freight siding, cargo shed and crane
		OPS.add_box(st, Vector3(-w * 0.36, 2.5, d * 0.12), Vector3(w * 0.22, 5.0, d * 0.28), Color(0.48, 0.50, 0.52), STONE, 0.9, 0.3, ROOF)
		OPS.add_box(st, Vector3(-w * 0.36, 0.6, -d * 0.10), Vector3(w * 0.18, 0.9, d * 0.12), Color(0.68, 0.42, 0.22), TRIM)
		LB.add_beam(st, Vector3(-w * 0.36, 0.0, -d * 0.22), Vector3(-w * 0.36, 6.5, -d * 0.22), 0.4, Color(0.85, 0.65, 0.15))
		LB.add_beam(st, Vector3(-w * 0.42, 6.5, -d * 0.22), Vector3(-w * 0.28, 6.5, -d * 0.22), 0.4, Color(0.85, 0.65, 0.15))
	if level >= 2:
		# Grand station wing and grand tower
		OPS.add_box(st, Vector3(w * 0.36, 3.5, d * 0.12), Vector3(w * 0.22, 7.0, d * 0.28), Color(0.74, 0.72, 0.68), STONE, 0.9, 0.3, ROOF)
		LB.add_frustum(st, Vector3(0.0, hall_h, d * 0.14), 2.4, 1.8, 6.0, 8, Color(0.74, 0.72, 0.68), STONE)
		LB.add_frustum(st, Vector3(0.0, hall_h + 6.0, d * 0.14), 1.8, 0.2, 3.0, 8, Color(0.30, 0.48, 0.42), ROOF)


static func _ferry_terminal(st: SurfaceTool, w: float, d: float, level: int) -> void:
	LB._slab(st, w, d, QUAY, STONE)
	# Pier walkway extending forward
	OPS.add_box(st, Vector3(0.0, 0.3, -d * 0.22), Vector3(w * 0.35, 0.35, d * 0.36), Color(0.50, 0.42, 0.34), LB.STONE)
	for pz: float in [-0.38, -0.26, -0.14]:
		LB.add_beam(st, Vector3(-w * 0.18, 0.0, pz * d), Vector3(-w * 0.18, 1.2, pz * d), 0.3, Color(0.28, 0.22, 0.18))
		LB.add_beam(st, Vector3(w * 0.18, 0.0, pz * d), Vector3(w * 0.18, 1.2, pz * d), 0.3, Color(0.28, 0.22, 0.18))
	# Terminal passenger building
	OPS.add_box(st, Vector3(0.0, 2.5, d * 0.18), Vector3(w * 0.62, 5.0, d * 0.34), Color(0.85, 0.86, 0.88), STONE, 0.9, 0.4, ROOF)
	OPS.add_box(st, Vector3(0.0, 2.4, d * 0.005), Vector3(w * 0.56, 3.4, 0.3), Color(0.38, 0.60, 0.72), GLASS, 0.6, 0.3)
	OPS.add_box(st, Vector3(0.0, 5.15, d * 0.16), Vector3(w * 0.68, 0.35, d * 0.40), Color(0.24, 0.46, 0.60), ROOF)
	# Small ferry at dock
	OPS.add_box(st, Vector3(w * 0.28, 0.7, -d * 0.24), Vector3(w * 0.18, 1.2, d * 0.32), LB.WHITE, TRIM)
	OPS.add_box(st, Vector3(w * 0.28, 1.7, -d * 0.24), Vector3(w * 0.12, 0.9, d * 0.18), Color(0.20, 0.40, 0.60), TRIM)
	if level >= 1:
		# Car ferry vehicle slipway & toll barrier
		OPS.add_box(st, Vector3(-w * 0.28, 0.25, -d * 0.20), Vector3(w * 0.24, 0.25, d * 0.38), ASPHALT, STONE)
		OPS.add_box(st, Vector3(-w * 0.28, 0.39, -d * 0.20), Vector3(0.2, 0.04, d * 0.32), LB.WHITE, TRIM)
		OPS.add_box(st, Vector3(-w * 0.14, 1.2, -d * 0.04), Vector3(1.5, 2.2, 1.5), Color(0.70, 0.72, 0.75), TRIM)
	if level >= 2:
		# Cargo crane & container stacks
		LB.add_beam(st, Vector3(-w * 0.32, 0.0, -d * 0.25), Vector3(-w * 0.32, 12.0, -d * 0.25), 0.6, Color(0.85, 0.35, 0.20))
		LB.add_beam(st, Vector3(-w * 0.32, 12.0, -d * 0.40), Vector3(-w * 0.32, 12.0, -d * 0.05), 0.7, Color(0.85, 0.35, 0.20))
		OPS.add_box(st, Vector3(-w * 0.30, 1.0, d * 0.25), Vector3(w * 0.20, 1.8, d * 0.16), Color(0.18, 0.45, 0.75), TRIM)
		OPS.add_box(st, Vector3(-w * 0.30, 2.6, d * 0.25), Vector3(w * 0.18, 1.5, d * 0.14), Color(0.75, 0.25, 0.18), TRIM)
	if level >= 3:
		# Luxury cruise port terminal upper tier & skybridge
		OPS.add_box(st, Vector3(0.0, 7.0, d * 0.22), Vector3(w * 0.72, 4.0, d * 0.24), Color(0.90, 0.92, 0.95), STONE, 0.9, 0.4, ROOF)
		LB.add_frustum(st, Vector3(0.0, 9.1, d * 0.22), 2.2, 1.4, 2.0, 8, Color(0.40, 0.65, 0.78), GLASS)
		OPS.add_box(st, Vector3(w * 0.26, 4.5, -d * 0.10), Vector3(w * 0.15, 2.0, d * 0.32), Color(0.82, 0.85, 0.88), TRIM)
		LB.add_beam(st, Vector3(w * 0.26, 0.0, -d * 0.24), Vector3(w * 0.26, 3.5, -d * 0.24), 0.5, LB.STEEL)
