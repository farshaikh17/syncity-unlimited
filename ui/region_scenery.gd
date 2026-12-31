class_name RegionScenery
extends RefCounted
## What the random region map draws on top of its land: highways and railways with their bridges, city lands, and towns.
## The routes are RegionNatural's own, so they lie exactly where the city view lays them.

const DECK: float = 5.0
const RAMP: float = 30.0
const STREET: float = 17.0

var natural: RegionNatural
## func(x, z) -> float: height of the map's ground or sea at a place.
var surface: Callable


func _init(p_natural: RegionNatural, p_surface: Callable) -> void:
	natural = p_natural
	surface = p_surface


func deck(p: Vector2) -> float:
	var y: float = float(surface.call(p.x, p.y))
	var river: float = natural.river_distance(p.x, p.y)
	if river < RAMP:
		y = maxf(y, DECK * (1.0 - smoothstep(0.0, RAMP, river)))
	return y


## With `bed` above zero the ribbon lies level across, on the highest ground within that far of its middle, so that the
## layers of a road stack in order on a hillside and the ground does not come through them.
func ribbon(pts: PackedVector2Array, width: float, lift: float, colour: Color, offset: float = 0.0, bed: float = 0.0) -> Dictionary:
	var v: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var uv: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var run: float = 0.0
	for k: int in range(pts.size()):
		var dir: Vector2 = (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var side: Vector2 = dir.orthogonal()
		if k > 0:
			run += pts[k].distance_to(pts[k - 1])
		var y: float = deck(pts[k]) + lift
		if bed > 0.0:
			for across: float in [-1.0, -0.5, 0.5, 1.0]:
				var q: Vector2 = pts[k] + side * bed * across
				y = maxf(y, float(surface.call(q.x, q.y)) + lift)
		for sgn: int in [-1, 1]:
			var p: Vector2 = pts[k] + side * (offset + width * 0.5 * sgn)
			v.append(Vector3(p.x, y if bed > 0.0 else maxf(y, float(surface.call(p.x, p.y)) + lift * 0.6), p.y))
			c.append(colour)
			uv.append(Vector2(0.0 if sgn < 0 else 1.0, run / 8.0))
		if k > 0:
			var q: int = (k - 1) * 2
			idx.append_array(PackedInt32Array([q, q + 1, q + 2, q + 1, q + 3, q + 2]))
	return {"v": v, "c": c, "uv": uv, "i": idx}


static func mesh(parts: Array) -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var uv: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	for part: Dictionary in parts:
		var base: int = v.size()
		v.append_array(part["v"])
		c.append_array(part["c"])
		uv.append_array(part["uv"])
		for i: int in (part["i"] as PackedInt32Array):
			idx.append(i + base)
	var out := ArrayMesh.new()
	if v.is_empty():
		return out
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = c
	var up: PackedVector3Array = PackedVector3Array()
	up.resize(v.size())
	up.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = up
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


static func _box_transform(a: Vector3, b: Vector3, thick: float) -> Transform3D:
	var along: Vector3 = b - a
	var length: float = along.length()
	var x: Vector3 = along / length
	var side: Vector3 = x.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.001 else Vector3.RIGHT
	var up: Vector3 = side.cross(x)
	return Transform3D(Basis(x * length, up * thick, side * thick), (a + b) * 0.5)


static func multimesh(boxes: Array[Transform3D], colours: Array[Color], material: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = boxes.size()
	for n: int in range(boxes.size()):
		mm.set_instance_transform(n, boxes[n])
		mm.set_instance_color(n, colours[n])
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.material_override = material
	return out


## Painted steel arches, hangers and piers wherever a route crosses a river.
func bridges() -> MultiMeshInstance3D:
	var boxes: Array[Transform3D] = []
	var colours: Array[Color] = []
	var steel: Color = Color(0.86, 0.36, 0.22)
	var stone: Color = Color(0.74, 0.72, 0.68)
	for r: Dictionary in natural.routes:
		var pts: PackedVector2Array = r["pts"]
		var start: int = -1
		for k: int in range(pts.size() + 1):
			var wet: bool = k < pts.size() and natural.river_distance(pts[k].x, pts[k].y) < 1.0
			if wet and start < 0:
				start = k
			elif not wet and start >= 0:
				var a: int = maxi(start - 2, 0)
				var b: int = mini(k + 1, pts.size() - 1)
				start = -1
				if b - a < 4:
					continue
				var rise: float = clampf((b - a) * 1.1, 8.0, 20.0)
				for off: float in [-4.6, 4.6]:
					var prev_top: Vector3 = Vector3.ZERO
					for i: int in range(a, b + 1):
						var side: Vector2 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal()
						var p: Vector2 = pts[i] + side * off
						var y: float = deck(pts[i]) + 1.6
						var top: Vector3 = Vector3(p.x, y + rise * sin(PI * float(i - a) / float(b - a)), p.y)
						if i > a:
							boxes.append(_box_transform(prev_top, top, 1.3))
							colours.append(steel)
						if (i - a) % 3 == 2 and i < b:
							boxes.append(_box_transform(Vector3(p.x, y, p.y), top, 0.45))
							colours.append(steel)
						prev_top = top
				for i: int in range(a, b + 1, 4):
					var y: float = deck(pts[i])
					boxes.append(_box_transform(Vector3(pts[i].x, -3.0, pts[i].y), Vector3(pts[i].x, y + 0.6, pts[i].y), 3.2))
					colours.append(stone)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.7
	return multimesh(boxes, colours, mat)


## A flat tint and a thin edge showing one city land.
func land(poly: PackedVector2Array, edge: Color, fill: float, width: float) -> Array:
	var ring: PackedVector2Array = PackedVector2Array()
	for k: int in range(poly.size()):
		var a: Vector2 = poly[k]
		var b: Vector2 = poly[(k + 1) % poly.size()]
		var n: int = maxi(1, int(a.distance_to(b) / 6.0))
		for s: int in range(n):
			ring.append(a.lerp(b, float(s) / float(n)))
	ring.append(poly[0])
	var parts: Array = [ribbon(ring, width, 1.8, edge)]
	if fill > 0.0:
		var bounds: Rect2 = Rect2(poly[0], Vector2.ZERO)
		for p: Vector2 in poly:
			bounds = bounds.expand(p)
		var step: float = 12.0
		var v: PackedVector3Array = PackedVector3Array()
		var c: PackedColorArray = PackedColorArray()
		var uv: PackedVector2Array = PackedVector2Array()
		var idx: PackedInt32Array = PackedInt32Array()
		var y: float = bounds.position.y
		while y < bounds.end.y:
			var x: float = bounds.position.x
			while x < bounds.end.x:
				if Geometry2D.is_point_in_polygon(Vector2(x + step * 0.5, y + step * 0.5), poly):
					var q: int = v.size()
					for corner: Vector2 in [Vector2(x, y), Vector2(x + step, y), Vector2(x, y + step), Vector2(x + step, y + step)]:
						v.append(Vector3(corner.x, float(surface.call(corner.x, corner.y)) + 1.2, corner.y))
						c.append(Color(edge.r, edge.g, edge.b, fill))
						uv.append(Vector2.ZERO)
					idx.append_array(PackedInt32Array([q, q + 1, q + 2, q + 1, q + 3, q + 2]))
				x += step
			y += step
		parts.append({"v": v, "c": c, "uv": uv, "i": idx})
	return parts


## Streets and buildings of a town of `pop` people in the middle of a city land. Returns {"streets": parts, "boxes",
## "colours", "centre", "top"}.
func town(poly: PackedVector2Array, pop: int, town_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = town_seed
	var bounds: Rect2 = Rect2(poly[0], Vector2.ZERO)
	for p: Vector2 in poly:
		bounds = bounds.expand(p)
	var centre: Vector2 = bounds.get_center()
	var radius: float = clampf(sqrt(float(pop)) * 1.05, 34.0, minf(bounds.size.x, bounds.size.y) * 0.46)
	var turn: float = rng.randf_range(-0.6, 0.6)
	var streets: Array = []
	var boxes: Array[Transform3D] = []
	var colours: Array[Color] = []
	var top: float = 0.0
	var walls: Array[Color] = [Color(0.66, 0.37, 0.28), Color(0.86, 0.80, 0.66), Color(0.70, 0.70, 0.72), Color(0.92, 0.92, 0.90)]
	var glass: Array[Color] = [Color(0.45, 0.62, 0.76), Color(0.56, 0.68, 0.74), Color(0.90, 0.90, 0.90)]
	var roofs: Array[Color] = [Color(0.66, 0.30, 0.22), Color(0.36, 0.37, 0.42), Color(0.72, 0.66, 0.56)]
	var cells: int = int(radius / STREET) + 1
	for j: int in range(-cells, cells):
		for i: int in range(-cells, cells):
			var local: Vector2 = Vector2(i + 0.5, j + 0.5) * STREET
			var r: float = local.length() / radius
			var at: Vector2 = centre + local.rotated(turn)
			if r > 1.0 or not Geometry2D.is_point_in_polygon(at, poly) or natural.river_distance(at.x, at.y) < STREET:
				continue
			var ground: float = float(surface.call(at.x, at.y))
			if ground < 0.8:
				continue
			var ring: PackedVector2Array = PackedVector2Array()
			for k: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5), Vector2(-0.5, -0.5)]:
				ring.append(centre + (local + k * STREET).rotated(turn))
			for k: int in range(4):
				streets.append(ribbon(PackedVector2Array([ring[k], ring[k + 1]]), 2.6, 0.9, Color(0.22, 0.23, 0.26)))
			if rng.randf() < 0.08:
				continue
			var lots: int = 1
			var foot: float = STREET * 0.6
			var tall: float
			var wall: Color
			var house: bool = false
			if r < 0.36 and pop > 2500:
				tall = rng.randf_range(16.0, 40.0) * (1.15 - r) * clampf(float(pop) / 30000.0, 0.45, 1.2)
				wall = glass[rng.randi() % glass.size()]
			elif r < 0.68 and pop > 900:
				lots = 2
				foot = STREET * 0.3
				tall = rng.randf_range(4.0, 10.0)
				wall = walls[rng.randi() % walls.size()]
			else:
				lots = 3
				foot = STREET * 0.18
				tall = rng.randf_range(2.0, 3.0)
				wall = walls[rng.randi() % walls.size()]
				house = true
			var roof: Color = roofs[rng.randi() % roofs.size()]
			for a: int in range(lots):
				for b: int in range(mini(lots, 2)):
					var off: Vector2 = local + Vector2((a + 0.5) / lots - 0.5, (b + 0.5) / mini(lots, 2) - 0.5) * STREET * 0.74
					var q: Vector2 = centre + off.rotated(turn)
					var basis: Basis = Basis(Vector3.UP, -turn)
					var h: float = tall * rng.randf_range(0.8, 1.15)
					boxes.append(Transform3D(basis.scaled_local(Vector3(foot, h, foot)), Vector3(q.x, ground + h * 0.5, q.y)))
					colours.append(wall)
					var cap: float = 1.2 if house else 0.7
					var over: float = 1.12 if house else 0.55
					boxes.append(Transform3D(basis.scaled_local(Vector3(foot * over, cap, foot * over)), Vector3(q.x, ground + h + cap * 0.5, q.y)))
					colours.append(Color(roof, 0.0))
					top = maxf(top, h)
	return {"streets": streets, "boxes": boxes, "colours": colours, "centre": centre, "top": top}


static var _wall_shader: Shader


## Walls with rows of windows; boxes whose colour has no alpha are roofs.
static func wall_material() -> ShaderMaterial:
	if _wall_shader == null:
		_wall_shader = Shader.new()
		_wall_shader.code = """
shader_type spatial;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 col = pow(COLOR.rgb, vec3(2.2));
	float side = 1.0 - step(0.5, abs(wn.y));
	float across = abs(wn.x) > abs(wn.z) ? wp.z : wp.x;
	vec2 w = fract(vec2(across / 1.7, wp.y / 1.6));
	float pane = step(0.22, w.x) * step(w.x, 0.8) * step(0.25, w.y) * step(w.y, 0.8) * side * COLOR.a;
	ALBEDO = mix(col, col * 0.25 + vec3(0.02, 0.05, 0.09), pane);
	ROUGHNESS = mix(0.85, 0.25, pane);
}
"""
	var m := ShaderMaterial.new()
	m.shader = _wall_shader
	return m
