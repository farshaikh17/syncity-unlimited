class_name LevelParts
extends RefCounted
## The part that grows with a public building's upgrade level: a tower at a back corner of its plot. It gains a floor a level
## up to FLOORS, then roof equipment, and stops changing at STOPS_AT, so level 100 draws as cheaply as level 20.

const WIDTH: float = 4.6
const BASE_M: float = 8.0
const FLOOR_M: float = 2.6
const FLOORS: int = 8
const STOPS_AT: int = 20
const COLOURS: Dictionary = {
	"police": Color(0.13, 0.25, 0.52), "fire": Color(0.66, 0.16, 0.12),
	"health": Color(0.80, 0.18, 0.18), "education": Color(0.86, 0.62, 0.12),
}

static var _cache: Dictionary = {}


static func height(level: int) -> float:
	return BASE_M + FLOOR_M * float(mini(level, FLOORS))


static func mesh(category: String, level: int) -> ArrayMesh:
	var key: Array = [category, mini(level, STOPS_AT)]
	if not _cache.has(key):
		_cache[key] = _build(category, key[1] as int)
	return _cache[key] as ArrayMesh


static func _build(category: String, level: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var accent: Color = COLOURS.get(category, LandmarkBuilder.STEEL) as Color
	var top: float = height(level)
	LandmarkBuilder.add_beam(st, Vector3(0.0, 0.0, 0.0), Vector3(0.0, BASE_M, 0.0), WIDTH, LandmarkBuilder.CONCRETE, LandmarkBuilder.STONE)
	for i: int in range(mini(level, FLOORS)):
		var y: float = BASE_M + FLOOR_M * float(i)
		LandmarkBuilder.add_beam(st, Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.45, 0.0), WIDTH + 0.3, accent, LandmarkBuilder.TRIM)
		LandmarkBuilder.add_beam(st, Vector3(0.0, y + 0.45, 0.0), Vector3(0.0, y + FLOOR_M, 0.0), WIDTH - 0.2, LandmarkBuilder.WHITE, LandmarkBuilder.GLASS)
	LandmarkBuilder.add_beam(st, Vector3(0.0, top, 0.0), Vector3(0.0, top + 0.4, 0.0), WIDTH + 0.4, accent, LandmarkBuilder.TRIM)
	var roof: float = top + 0.4
	if level > FLOORS: # level 9: a radio mast with a light
		LandmarkBuilder.add_frustum(st, Vector3(-1.4, roof, -1.4), 0.22, 0.08, 6.0, 5, LandmarkBuilder.STEEL, LandmarkBuilder.TRIM)
		LandmarkBuilder.add_beam(st, Vector3(-1.4, roof + 6.0, -1.4), Vector3(-1.4, roof + 6.5, -1.4), 0.5, Color(0.95, 0.2, 0.15), LandmarkBuilder.SIGN)
	if level > 12: # level 13: a landing pad
		LandmarkBuilder.add_frustum(st, Vector3(0.6, roof + 0.6, 0.6), 2.9, 2.9, 0.3, 10, LandmarkBuilder.DARK, LandmarkBuilder.STONE)
		LandmarkBuilder.add_beam(st, Vector3(0.6, roof, 0.6), Vector3(0.6, roof + 0.6, 0.6), 0.6, LandmarkBuilder.STEEL)
		LandmarkBuilder.add_beam(st, Vector3(-0.5, roof + 0.95, 0.6), Vector3(1.7, roof + 0.95, 0.6), 0.4, LandmarkBuilder.WHITE, LandmarkBuilder.SIGN)
	if level > 16: # level 17: a tall beacon in the service's colour
		LandmarkBuilder.add_frustum(st, Vector3(1.6, roof + 0.9, -1.6), 0.55, 0.0, 7.0, 6, accent, LandmarkBuilder.SIGN)
	return st.commit()
