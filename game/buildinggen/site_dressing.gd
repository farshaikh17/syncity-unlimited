class_name SiteDressing
extends RefCounted
## The edge of a public or industrial lot: fences, hedges, gates, lamps and planting, so a building sits on a site of its
## own and not loose on the grass. Everything stays in the outermost metre of the lot. +Z is the street front.

const LB := preload("res://game/buildinggen/landmark_builder.gd")
const OPS := preload("res://game/buildinggen/building_mesh_ops.gd")

## Plants, works, mines and factories get a wire fence with a gate.
const WORKS: Array[String] = ["coal_plant", "gas_plant", "oil_plant", "waste_plant", "nuclear_plant", "fusion_plant", "sky_well", "water_pump",
	"water_works", "deep_wells", "water_treatment", "landfill", "recycling_center", "coal_mine", "oil_well", "ore_mine", "steel_mill",
	"plastics_plant", "electronics_factory", "fuel_refinery", "chip_factory", "food_plant", "trade_depot", "research_institute"]
## Public buildings get a hedge at the back and sides, and lamps and shrubs; the front stays open to the street.
const CIVIC: Array[String] = ["police_station", "police_hq", "fire_station", "fire_hq", "health_clinic", "hospital", "elementary_school",
	"library", "high_school", "college", "university", "mayor_house", "city_hall", "museum", "opera_house", "visitor_centre", "farmers_market"]

const GATE_M: float = 5.0
const POST_M: float = 2.4
const WIRE: Color = Color(0.52, 0.54, 0.55)
const PIER: Color = Color(0.64, 0.62, 0.58)
const HEDGE: Color = Color(0.22, 0.33, 0.13)


static func dress(st: SurfaceTool, def_id: String, w: float, d: float) -> void:
	if OPS.rough:
		return # too small to see in the far views
	if WORKS.has(def_id):
		_fence(st, w, d)
	elif CIVIC.has(def_id):
		_hedge(st, w, d)


static func _fence(st: SurfaceTool, w: float, d: float) -> void:
	var hx: float = w * 0.5 - 0.3
	var hz: float = d * 0.5 - 0.3
	var gate: float = minf(GATE_M, w * 0.4) * 0.5
	_run(st, Vector2(-hx, -hz), Vector2(hx, -hz))
	_run(st, Vector2(-hx, -hz), Vector2(-hx, hz))
	_run(st, Vector2(hx, -hz), Vector2(hx, hz))
	_run(st, Vector2(-hx, hz), Vector2(-gate, hz))
	_run(st, Vector2(gate, hz), Vector2(hx, hz))
	for sx: float in [-gate, gate]:
		OPS.add_box(st, Vector3(sx, 1.0, hz), Vector3(0.45, 1.9, 0.45), PIER, OPS.MAT_STONE, 1.0, 0.2)
		OPS.add_box(st, Vector3(sx, 2.05, hz), Vector3(0.3, 0.2, 0.3), Color(1.0, 0.82, 0.48), OPS.MAT_SIGN, 1.0, 0.2)
	# Floodlight masts in the back corners, which light up at night
	for sx: float in [-hx + 0.25, hx - 0.25]:
		var foot: Vector3 = Vector3(sx, 0.1, -hz + 0.25)
		LB.add_frustum(st, foot, 0.12, 0.07, 7.5, 6, WIRE, OPS.MAT_TRIM, false)
		OPS.add_box(st, foot + Vector3(0.0, 7.7, 0.0), Vector3(1.1, 0.45, 0.3), LB.DARK, OPS.MAT_TRIM, 1.0, 0.2)
		for k: float in [-0.3, 0.3]:
			OPS.add_box(st, foot + Vector3(k, 7.7, 0.18), Vector3(0.36, 0.3, 0.08), Color(1.0, 0.92, 0.70), OPS.MAT_SIGN, 1.0, 0.2)


static func _run(st: SurfaceTool, a: Vector2, b: Vector2) -> void:
	var length: float = a.distance_to(b)
	if length < 0.5:
		return
	var posts: int = maxi(1, ceili(length / POST_M))
	for i: int in range(posts + 1):
		var p: Vector2 = a.lerp(b, float(i) / float(posts))
		OPS.add_box(st, Vector3(p.x, 0.75, p.y), Vector3(0.12, 1.4, 0.12), WIRE.darkened(0.2), OPS.MAT_TRIM, 1.0, 0.2)
	for y: float in [0.65, 1.3]:
		LB.add_beam(st, Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), 0.07, WIRE)


static func _hedge(st: SurfaceTool, w: float, d: float) -> void:
	var hx: float = w * 0.5 - 0.35
	var hz: float = d * 0.5 - 0.35
	OPS.add_box(st, Vector3(0.0, 0.45, -hz), Vector3(hx * 2.0, 0.75, 0.5), HEDGE, OPS.MAT_LAWN, 1.0, 0.4)
	for sx: float in [-hx, hx]:
		OPS.add_box(st, Vector3(sx, 0.45, -0.6), Vector3(0.5, 0.75, hz * 2.0 - 1.6), HEDGE, OPS.MAT_LAWN, 1.0, 0.4)
		# A lamp and a clipped shrub at each front corner
		var p: Vector3 = Vector3(sx, 0.1, hz)
		LB.add_frustum(st, p, 0.09, 0.07, 3.2, 6, LB.DARK, OPS.MAT_TRIM, false)
		OPS.add_box(st, p + Vector3(0.0, 3.35, 0.0), Vector3(0.4, 0.3, 0.4), Color(1.0, 0.86, 0.55), OPS.MAT_SIGN, 1.0, 0.2)
		OPS.add_oct_prism(st, Vector3(sx - signf(sx) * 1.1, 0.1, hz - 0.2), 0.45, 0.8, 7, HEDGE.lightened(0.08), OPS.MAT_LAWN, 1.0, 0.6)
