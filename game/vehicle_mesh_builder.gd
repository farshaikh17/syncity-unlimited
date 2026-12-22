class_name VehicleMeshBuilder
extends RefCounted
## Builds 8 distinct real-scale vehicle meshes (facing -Z for Basis.looking_at) with paint/glass/tire/lamp part IDs.

const PART_PAINT: float = 0.00
const PART_GLASS: float = 0.35
const PART_TIRE: float = 0.65
const PART_TRIM: float = 0.85
const PART_HEADLIGHT: float = 0.95
const PART_TAILLIGHT: float = 1.00

const TYPE_NAMES: Array[String] = [
	"sedan", "hatchback", "suv", "pickup", "van", "box_truck", "bus", "sports"
]


static func build_all() -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	for t: String in TYPE_NAMES:
		out.append(build_type(t))
	return out


static func build_type(kind: String) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white: Color = Color(1.0, 1.0, 1.0)
	var tire: Color = Color(0.11, 0.11, 0.12)
	var cargo: Color = Color(0.84, 0.83, 0.80)
	var dark: Color = Color(0.20, 0.21, 0.23)

	match kind:
		"sedan":
			_body_and_cabin(st, 1.80, 0.66, 4.30, 1.56, 0.56, 2.15, 0.15, white)
			_wheels(st, 0.84, 1.32, 0.32, tire)
			_lights(st, 0.62, 0.58, 2.16, 2.16)
		"hatchback":
			_body_and_cabin(st, 1.74, 0.66, 3.85, 1.54, 0.58, 2.35, 0.40, white)
			_wheels(st, 0.82, 1.18, 0.31, tire)
			_lights(st, 0.58, 0.58, 1.94, 1.94)
		"suv":
			_body_and_cabin(st, 1.96, 0.80, 4.60, 1.76, 0.72, 2.95, 0.42, white)
			_wheels(st, 0.92, 1.44, 0.38, tire)
			_lights(st, 0.68, 0.70, 2.32, 2.32)
		"pickup":
			BuildingMeshOps.add_box(st, Vector3(0.0, 0.72, 0.0), Vector3(1.94, 0.78, 5.05), white, PART_PAINT, 0.0, 0.0)
			BuildingMeshOps.add_box(st, Vector3(0.0, 1.44, -0.45), Vector3(1.74, 0.68, 1.75), white, PART_PAINT, 0.0, 0.0)
			BuildingMeshOps.add_box(st, Vector3(0.0, 1.42, -0.45), Vector3(1.78, 0.46, 1.50), Color(0.1, 0.1, 0.1), PART_GLASS, 0.0, 0.0)
			BuildingMeshOps.add_box(st, Vector3(0.0, 0.98, 1.50), Vector3(1.66, 0.30, 1.90), dark, PART_TIRE, 0.0, 0.0)
			_wheels(st, 0.92, 1.62, 0.38, tire)
			_lights(st, 0.68, 0.72, 2.54, 2.54)
		"van":
			BuildingMeshOps.add_box(st, Vector3(0.0, 1.15, 0.0), Vector3(1.96, 1.68, 4.85), white, PART_PAINT, 0.0, 0.0)
			BuildingMeshOps.add_box(st, Vector3(0.0, 1.46, -1.62), Vector3(1.76, 0.62, 1.55), Color(0.1, 0.1, 0.1), PART_GLASS, 0.0, 0.0)
			_wheels(st, 0.92, 1.52, 0.36, tire)
			_lights(st, 0.68, 0.68, 2.44, 2.44)
		"box_truck":
			BuildingMeshOps.add_box(st, Vector3(0.0, 0.98, -2.05), Vector3(2.12, 1.38, 2.05), white, PART_PAINT, 0.0, 0.0)
			BuildingMeshOps.add_box(st, Vector3(0.0, 1.30, -2.42), Vector3(1.94, 0.64, 1.25), Color(0.1, 0.1, 0.1), PART_GLASS, 0.0, 0.0)
			BuildingMeshOps.add_box(st, Vector3(0.0, 1.80, 1.05), Vector3(2.26, 2.48, 4.25), cargo, PART_TRIM, 0.0, 0.0)
			_wheels(st, 1.02, 2.05, 0.42, tire)
			_lights(st, 0.76, 0.72, 3.09, 3.19)
		"bus":
			BuildingMeshOps.add_box(st, Vector3(0.0, 1.55, 0.0), Vector3(2.46, 2.45, 9.80), white, PART_PAINT, 0.0, 0.0)
			BuildingMeshOps.add_box(st, Vector3(0.0, 1.92, 0.0), Vector3(2.50, 0.88, 9.10), Color(0.1, 0.1, 0.1), PART_GLASS, 0.0, 0.0)
			BuildingMeshOps.add_box(st, Vector3(0.0, 2.86, 0.2), Vector3(1.65, 0.22, 5.80), cargo, PART_TRIM, 0.0, 0.0)
			_wheels(st, 1.15, 3.05, 0.46, tire)
			_lights(st, 0.86, 0.78, 4.92, 4.92)
		_: # sports
			_body_and_cabin(st, 1.88, 0.56, 4.20, 1.48, 0.44, 1.75, 0.28, white)
			BuildingMeshOps.add_box(st, Vector3(0.0, 0.94, 1.95), Vector3(1.76, 0.08, 0.28), white, PART_PAINT, 0.0, 0.0)
			_wheels(st, 0.88, 1.32, 0.31, tire)
			_lights(st, 0.66, 0.48, 2.11, 2.11)
	return st.commit()


static func _body_and_cabin(st: SurfaceTool, bw: float, bh: float, bl: float, cw: float, ch: float, cl: float, c_z: float, white: Color) -> void:
	var by: float = 0.32 + bh * 0.5
	BuildingMeshOps.add_box(st, Vector3(0.0, by, 0.0), Vector3(bw, bh, bl), white, PART_PAINT, 0.0, 0.0)
	var cy: float = 0.32 + bh + ch * 0.5
	BuildingMeshOps.add_box(st, Vector3(0.0, cy, c_z), Vector3(cw, ch, cl), white, PART_PAINT, 0.0, 0.0)
	BuildingMeshOps.add_box(st, Vector3(0.0, cy - 0.04, c_z), Vector3(cw + 0.04, ch * 0.68, cl * 0.86), Color(0.1, 0.1, 0.1), PART_GLASS, 0.0, 0.0)


static func _wheels(st: SurfaceTool, x_off: float, z_off: float, r: float, col: Color) -> void:
	for sx: float in [-x_off, x_off]:
		for sz: float in [-z_off, z_off]:
			BuildingMeshOps.add_box(st, Vector3(sx, r, sz), Vector3(0.24, r * 1.95, r * 1.95), col, PART_TIRE, 0.0, 0.0)


static func _lights(st: SurfaceTool, x_off: float, y: float, z_front: float, z_rear: float) -> void:
	for sx: float in [-x_off, x_off]:
		# Front (-Z) headlights, Rear (+Z) taillights
		BuildingMeshOps.add_box(st, Vector3(sx, y, -z_front), Vector3(0.32, 0.16, 0.08), Color(1.0, 0.95, 0.78), PART_HEADLIGHT, 0.0, 0.0)
		BuildingMeshOps.add_box(st, Vector3(sx, y, z_rear), Vector3(0.36, 0.16, 0.08), Color(0.95, 0.18, 0.14), PART_TAILLIGHT, 0.0, 0.0)
