class_name RoadGhost
extends MeshInstance3D
## The road you are about to build, drawn over the land in its real width and shape: a smooth strip with bright kerbs, round ends,
## and a ring wherever it meets a road that is already there.

const LIFT: float = 0.55
const EDGE_W: float = 0.42
const STEPS: int = 4 ## pieces per tile along the strip
const CAP_SEGMENTS: int = 16
const JOIN_COLOR: Color = Color(1.0, 0.93, 0.55, 0.95)

var shown_tiles: int = 0 ## 0 while hidden
var joins: Array[Vector2i] = [] ## where the new road meets an old one
var path: PackedVector2Array = PackedVector2Array() ## the centre line, in metres
var _world: SimWorld
var _st: SurfaceTool
var _bridge: bool = false


func _init() -> void:
	name = "RoadGhost"
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.render_priority = 2
	# Trees and roofs in the way are cleared or passed over, so the shape is always in full view.
	mat.no_depth_test = true
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func clear() -> void:
	visible = false
	shown_tiles = 0
	joins.clear()
	path = PackedVector2Array()


## `tiles` run in drawing order. `offsets` (tile to offset in tiles) is the true line of a road drawn at an angle or with a bend.
## `closed` joins the two ends, for a roundabout.
func show_road(world: SimWorld, tiles: Array[Vector2i], road_type: String, color: Color, level: int = RoadGraph.LEVEL_GROUND, offsets: Dictionary = {}, closed: bool = false) -> void:
	clear()
	if tiles.is_empty():
		return
	_world = world
	_bridge = level == RoadGraph.LEVEL_BRIDGE
	var ts: float = world.terrain.tile_size
	var half: float = StreetEdges.half_width(road_type, ts)
	shown_tiles = tiles.size()
	path = _centre_line(tiles, offsets, closed, ts)
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body: Color = Color(color.r, color.g, color.b, 0.34)
	var edge: Color = Color(color.r, color.g, color.b, 0.95)
	var paint: Color = Color(1.0, 1.0, 1.0, 0.75)
	if path.size() == 1:
		_disc(path[0], half, body, 0.0)
		_ring(path[0], half, edge, 0.02)
	else:
		var sides: PackedVector2Array = _sides(path, closed)
		for i: int in range(path.size() - 1):
			_strip(i, sides, -half, half, body, 0.0)
			_strip(i, sides, half - EDGE_W * 0.5, half + EDGE_W * 0.5, edge, 0.03)
			_strip(i, sides, -half - EDGE_W * 0.5, -half + EDGE_W * 0.5, edge, 0.03)
			if level == RoadGraph.LEVEL_TUNNEL:
				if i % STEPS < 2:
					_strip(i, sides, -0.5, 0.5, edge, 0.04)
			elif i % STEPS < 2:
				_strip(i, sides, -0.12, 0.12, paint, 0.04)
		if not closed:
			for end: int in [0, path.size() - 1]:
				_disc(path[end], half, body, -0.01)
				_ring(path[end], half, edge, 0.05)
	for t: Vector2i in tiles:
		if _meets_road(t, tiles):
			joins.append(t)
			var at: Vector2 = (Vector2(t) + Vector2(0.5, 0.5)) * ts
			_ring(at, half + 0.9, JOIN_COLOR, 0.08)
			_disc(at, 0.7, JOIN_COLOR, 0.09)
	mesh = _st.commit()
	_st = null
	visible = true


## A join is where the new strip first touches the old network, crosses it, or leaves it.
func _meets_road(t: Vector2i, tiles: Array[Vector2i]) -> bool:
	var rg: RoadGraph = _world.road_graph
	if rg.has_road(t):
		# Along an old road only its two ends are worth a ring.
		var i: int = tiles.find(t)
		return i == 0 or i == tiles.size() - 1 or not rg.has_road(tiles[i - 1]) or not rg.has_road(tiles[i + 1])
	var at: int = tiles.find(t)
	if at != 0 and at != tiles.size() - 1:
		return false
	for d: Vector2i in RoadGraph.DIRS:
		if rg.has_road(t + d) and not tiles.has(t + d):
			return true
	return false


## Smooths the staircase of tiles the same way the built road is smoothed, then runs a spline through it.
func _centre_line(tiles: Array[Vector2i], offsets: Dictionary, closed: bool, ts: float) -> PackedVector2Array:
	var n: int = tiles.size()
	var centres: PackedVector2Array = PackedVector2Array()
	for t: Vector2i in tiles:
		centres.append((Vector2(t) + Vector2(0.5, 0.5) + (offsets.get(t, Vector2.ZERO) as Vector2)) * ts)
	if n < 2:
		return centres
	var smooth: PackedVector2Array = centres.duplicate()
	if offsets.is_empty():
		for i: int in range(n):
			var radius: int = 2 if closed else mini(2, mini(i, n - 1 - i))
			var sum: Vector2 = Vector2.ZERO
			var weight: float = 0.0
			for k: int in range(-radius, radius + 1):
				var w: float = float(radius + 1 - absi(k))
				sum += centres[posmod(i + k, n)] * w
				weight += w
			smooth[i] = sum / weight
	var out: PackedVector2Array = PackedVector2Array()
	var last: int = n if closed else n - 1
	for i: int in range(last):
		var p0: Vector2 = smooth[posmod(i - 1, n) if closed else maxi(0, i - 1)]
		var p1: Vector2 = smooth[i]
		var p2: Vector2 = smooth[(i + 1) % n]
		var p3: Vector2 = smooth[(i + 2) % n if closed else mini(n - 1, i + 2)]
		for s: int in range(STEPS):
			out.append(p1.cubic_interpolate(p2, p0, p3, float(s) / float(STEPS)))
	out.append(smooth[0] if closed else smooth[n - 1])
	return out


## The unit vector to the side of each point of the line.
func _sides(line: PackedVector2Array, closed: bool) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = line.size()
	for i: int in range(n):
		var behind: Vector2 = line[maxi(0, i - 1)]
		var ahead: Vector2 = line[mini(n - 1, i + 1)]
		if closed and (i == 0 or i == n - 1):
			behind = line[n - 2]
			ahead = line[1]
		out.append((ahead - behind).normalized().orthogonal())
	return out


func _strip(i: int, sides: PackedVector2Array, from: float, to: float, col: Color, lift: float) -> void:
	var a: Vector3 = _at(path[i] + sides[i] * from, lift)
	var b: Vector3 = _at(path[i] + sides[i] * to, lift)
	var c: Vector3 = _at(path[i + 1] + sides[i + 1] * to, lift)
	var d: Vector3 = _at(path[i + 1] + sides[i + 1] * from, lift)
	for v: Vector3 in [a, b, c, a, c, d]:
		_st.set_color(col)
		_st.add_vertex(v)


func _disc(at: Vector2, radius: float, col: Color, lift: float) -> void:
	for i: int in range(CAP_SEGMENTS):
		var a: float = TAU * float(i) / float(CAP_SEGMENTS)
		var b: float = TAU * float(i + 1) / float(CAP_SEGMENTS)
		for p: Vector2 in [at, at + Vector2(cos(a), sin(a)) * radius, at + Vector2(cos(b), sin(b)) * radius]:
			_st.set_color(col)
			_st.add_vertex(_at(p, lift))


func _ring(at: Vector2, radius: float, col: Color, lift: float) -> void:
	for i: int in range(CAP_SEGMENTS * 2):
		var a: Vector2 = Vector2.from_angle(TAU * float(i) / float(CAP_SEGMENTS * 2))
		var b: Vector2 = Vector2.from_angle(TAU * float(i + 1) / float(CAP_SEGMENTS * 2))
		var inner: float = radius - EDGE_W * 0.5
		var outer: float = radius + EDGE_W * 0.5
		for p: Vector2 in [at + a * inner, at + a * outer, at + b * outer, at + a * inner, at + b * outer, at + b * inner]:
			_st.set_color(col)
			_st.add_vertex(_at(p, lift))


## A point of the strip, on the land below it; a bridge is shown at deck height over water and dips.
func _at(p: Vector2, lift: float) -> Vector3:
	var terrain: TerrainMap = _world.terrain
	var ts: float = terrain.tile_size
	var tile: Vector2i = Vector2i(clampi(floori(p.x / ts), 0, _world.width - 1), clampi(floori(p.y / ts), 0, _world.height - 1))
	var y: float = maxf(terrain.tile_to_world(tile.x, tile.y).y, terrain.sea_level)
	if _bridge and terrain.is_water_tile(tile.x, tile.y):
		y = terrain.sea_level + RoadMeshBuilder.LOW_DECK_M
	return Vector3(p.x, y + LIFT + lift, p.y)
