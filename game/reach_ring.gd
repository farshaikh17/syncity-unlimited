class_name ReachRing
extends MeshInstance3D
## The circle a station, school or hospital reaches, drawn on the land while placing or selecting it.

const WIDTH: float = 3.0
const LIFT: float = 1.2
const STEPS: int = 96
const COLORS: Dictionary = {
	"police": Color(0.35, 0.55, 1.0, 0.9),
	"fire": Color(1.0, 0.45, 0.25, 0.9),
	"health": Color(0.3, 0.9, 0.55, 0.9),
	"education": Color(1.0, 0.85, 0.3, 0.9),
}

var shown_tiles: int = 0 # 0 while hidden
var _mat: StandardMaterial3D


func _init() -> void:
	name = "ReachRing"
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func clear() -> void:
	visible = false
	shown_tiles = 0


## Draws the circle for a building of this size at origin. Other kinds of building have no circle.
func show_for(world: SimWorld, origin: Vector2i, size: Vector2i, category: String, radius_tiles: int) -> void:
	if not COLORS.has(category):
		clear()
		return
	shown_tiles = ServicesSystem.reach(radius_tiles, world.budget.get_funding(category))
	_mat.albedo_color = COLORS[category] as Color
	var corner: Vector3 = world.terrain.tile_to_world(origin.x, origin.y)
	var step: float = world.terrain.tile_to_world(origin.x + 1, origin.y).x - corner.x
	var mid: Vector2 = Vector2(corner.x, corner.z) + Vector2(size - Vector2i.ONE) * step * 0.5
	# Measured from the walls, the same way the coverage is.
	var half: Vector2 = Vector2(size - Vector2i.ONE) * step * 0.5
	var verts: PackedVector3Array = PackedVector3Array()
	for i: int in range(STEPS + 1):
		var dir: Vector2 = Vector2.from_angle(TAU * float(i) / float(STEPS))
		var edge: Vector2 = mid + half * Vector2(signf(dir.x), signf(dir.y))
		for off: float in [0.0, WIDTH]:
			var at: Vector2 = edge + dir * (float(shown_tiles) * step - off)
			var t: Vector2i = origin + Vector2i(roundi((at.x - corner.x) / step), roundi((at.y - corner.z) / step))
			t = t.clamp(Vector2i.ZERO, Vector2i(world.width - 1, world.height - 1))
			verts.append(Vector3(at.x, maxf(world.terrain.tile_to_world(t.x, t.y).y, world.terrain.sea_level) + LIFT, at.y))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var built: ArrayMesh = ArrayMesh.new()
	built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	mesh = built
	visible = true
