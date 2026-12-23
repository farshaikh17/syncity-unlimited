class_name PlanView
extends MeshInstance3D
## Shows a plan on the ground: blue for new or changed roads, green for new zones and buildings, purple for
## new lines' stops, red for what would go.

const ROAD := Color(0.2, 0.55, 1.0, 0.75)
const NEW := Color(0.25, 0.85, 0.4, 0.55)
const STOP := Color(0.75, 0.35, 0.95, 0.85)
const GONE := Color(0.95, 0.25, 0.2, 0.7)


func _init() -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func show_plan(real: SimWorld, draft: SimWorld) -> void:
	var tiles: Dictionary = differences(real, draft)
	if tiles.is_empty():
		mesh = null
		return
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ts: float = real.terrain.tile_size
	for t: Vector2i in tiles:
		var y: float = maxf(real.terrain.get_tile_height(t.x, t.y), real.terrain.sea_level) + 0.9
		var a: Vector3 = Vector3(float(t.x) * ts + 0.4, y, float(t.y) * ts + 0.4)
		var s: float = ts - 0.8
		for p: Vector3 in [a, a + Vector3(s, 0, 0), a + Vector3(s, 0, s), a, a + Vector3(s, 0, s), a + Vector3(0, 0, s)]:
			st.set_color(tiles[t] as Color)
			st.add_vertex(p)
	mesh = st.commit()


## Tile -> colour for every tile the plan changes.
static func differences(real: SimWorld, draft: SimWorld) -> Dictionary:
	var out: Dictionary = {}
	var zones: PackedByteArray = real.zone_layer.raw_bytes()
	var planned: PackedByteArray = draft.zone_layer.raw_bytes()
	for i: int in range(zones.size()):
		if zones[i] != planned[i]:
			out[Vector2i(i % real.width, i / real.width)] = NEW if planned[i] != 0 else GONE
	for i: int in range(real.tile_to_building.size()):
		var was: bool = real.tile_to_building[i] >= 0
		var will: bool = draft.tile_to_building[i] >= 0
		if was != will:
			out[Vector2i(i % real.width, i / real.width)] = NEW if will else GONE
	var old_roads: Dictionary = real.road_graph.road_tiles
	var new_roads: Dictionary = draft.road_graph.road_tiles
	for t: Vector2i in new_roads:
		if not old_roads.has(t) or str(old_roads[t]) != str(new_roads[t]):
			out[t] = ROAD
	for t: Vector2i in old_roads:
		if not new_roads.has(t):
			out[t] = GONE
	for id: Variant in draft.transit.lines:
		if not real.transit.lines.has(id):
			for t: Vector2i in (draft.transit.lines[id] as Dictionary)["stops"]:
				out[t] = STOP
	return out
