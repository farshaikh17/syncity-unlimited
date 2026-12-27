class_name RoundaboutMesh
extends RefCounted
## Draws a roundabout as a true circle, although its tiles form a staircase. Cars follow the same circle (see CarSampler).

const STEPS: int = 72
const FLARE: float = 0.9 ## the mouth of each arm opens by this much on both sides
const PAVEMENT: float = 1.0


## The roundabout a ring tile belongs to, as (centre x, centre y, radius) in tiles, or (0, 0, 0) when there is none.
static func circle_at(extras: RoadExtras, t: Vector2i) -> Vector3i:
	if not extras.roundabout.has(t):
		return Vector3i.ZERO
	for entry_v: Variant in extras.centers:
		var c: Vector2i = (entry_v as Dictionary)["c"] as Vector2i
		var r: int = int((entry_v as Dictionary)["r"])
		if absf(Vector2(t - c).length() - float(r)) < 1.1:
			return Vector3i(c.x, c.y, r)
	return Vector3i.ZERO


## The point on the circle that belongs to a ring tile, in metres.
static func on_circle(circle: Vector3i, t: Vector2i, tile_size: float) -> Vector2:
	return (Vector2(circle.x, circle.y) + Vector2(0.5, 0.5) + Vector2(t - Vector2i(circle.x, circle.y)).normalized() * float(circle.z)) * tile_size


## Every arm of the roundabout: the ring tile it leaves from and its direction.
static func arms(rg: RoadGraph, ring: Array[Vector2i]) -> Array[Array]:
	var out: Array[Array] = []
	for t: Vector2i in ring:
		var mask: int = rg.get_neighbor_mask(t)
		for i: int in range(4):
			if (mask & (1 << i)) != 0 and not rg.extras.roundabout.has(t + RoadGraph.DIRS[i]):
				out.append([t, RoadGraph.DIRS[i]])
	return out


static func emit(b: RoadMeshBuilder, st: SurfaceTool, c: Vector2i, radius: int, ts: float) -> void:
	var rg: RoadGraph = b.sim_world.road_graph
	var ring: Array[Vector2i] = RoadShapes.ring(c, radius, Rect2i(0, 0, b.sim_world.width, b.sim_world.height))
	if ring.is_empty():
		return
	for t: Vector2i in ring:
		if not rg.has_road(t):
			return
	var r_type: String = rg.get_road_type(ring[0])
	var half: float = StreetEdges.half_width(r_type, ts)
	var mid: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * ts
	var r: float = float(radius) * ts
	var asphalt: Color = RoadMeshBuilder.ASPHALT.get(r_type, RoadMeshBuilder.ASPHALT["street"]) as Color
	var nowhere: Vector2i = RoadMeshBuilder.NOT_A_TILE

	var at: PackedVector2Array = PackedVector2Array()
	var side: PackedVector2Array = PackedVector2Array()
	var inward: PackedVector2Array = PackedVector2Array()
	for i: int in range(STEPS + 1):
		side.append(Vector2.from_angle(TAU * float(i) / float(STEPS)))
		inward.append(-side[i])
		at.append(mid + side[i] * r)
	var inside: PackedVector2Array = PackedVector2Array()
	var grass: PackedVector2Array = PackedVector2Array()
	for i: int in range(STEPS + 1):
		inside.append(side[i] * (r - half))
		grass.append(side[i] * (r - half - 1.1))
	# The island: a kerb, a paved rim and lawn, a little higher than the road.
	b._emit_edge(st, nowhere, mid, inside, grass, r_type, false)
	for i: int in range(STEPS):
		b._ribbon_seg(st, nowhere, at, inward, i, half + 0.1, StreetEdges.ROAD_TOP, asphalt, 0.0, half)

	var mouths: Array[Array] = []
	for arm: Array in arms(rg, ring):
		var t: Vector2i = arm[0] as Vector2i
		var out: Vector2 = Vector2(arm[1] as Vector2i)
		var across: Vector2 = Vector2(-out.y, out.x)
		var from: Vector2 = (Vector2(t) + Vector2(0.5, 0.5)) * ts - mid
		var edge: float = from.dot(out) + ts * 0.5
		var lane: float = from.dot(across)
		var width: float = minf(half, StreetEdges.half_width(rg.get_road_type(t + (arm[1] as Vector2i)), ts))
		mouths.append([out, across, lane, width])
		var near: float = sqrt(maxf(r * r - lane * lane, 0.0))
		if near < edge:
			var a: Vector2 = mid + out * near + across * lane
			var e: Vector2 = mid + out * edge + across * lane
			b._ribbon_seg(st, nowhere, PackedVector2Array([a, e]), PackedVector2Array([across, across]), 0, width + FLARE, StreetEdges.ROAD_TOP - 0.01, asphalt)
		for s: float in [-1.0, 1.0]:
			var wide: float = lane + s * (width + FLARE)
			var start: float = sqrt(maxf(pow(r + half, 2.0) - wide * wide, 0.0))
			if start < edge - 0.05:
				var kerb: PackedVector2Array = PackedVector2Array([out * start + across * wide, out * edge + across * (lane + s * width)])
				var rim: PackedVector2Array = PackedVector2Array([out * start + across * (wide + s * 0.4), out * edge + across * (lane + s * ts * 0.5)])
				b._emit_edge(st, nowhere, mid, kerb, rim, "road", false)

	# Give-way lines where each arm meets the circle (traffic keeps left, so on the arm's `across` side)
	for m: Array in mouths:
		var out: Vector2 = m[0] as Vector2
		var across: Vector2 = m[1] as Vector2
		var lane: float = float(m[2])
		var width: float = float(m[3])
		var mouth_mid: float = lane + width * 0.5
		var line_at: float = sqrt(maxf(pow(r + half, 2.0) - mouth_mid * mouth_mid, 0.0)) + 0.35
		var x: float = 0.25
		while x + 0.5 <= width:
			var from: Vector2 = mid + out * line_at + across * (lane + x)
			b._ribbon_seg(st, nowhere, PackedVector2Array([from, from + across * 0.5]), PackedVector2Array([-out, -out]), 0, 0.18, 0.235, RoadMeshBuilder.PAINT)
			x += 0.9

	# The pavement round the outside, open where an arm comes in
	for i: int in range(STEPS):
		var k0: Vector2 = side[i] * (r + half)
		var k1: Vector2 = side[i + 1] * (r + half)
		var open: bool = false
		for m: Array in mouths:
			var p: Vector2 = (k0 + k1) * 0.5
			if p.dot(m[0] as Vector2) > 0.0 and absf(p.dot(m[1] as Vector2) - float(m[2])) < float(m[3]) + FLARE:
				open = true
		if not open:
			b._emit_edge(st, nowhere, mid, PackedVector2Array([k0, k1]), PackedVector2Array([k0 + side[i] * PAVEMENT, k1 + side[i + 1] * PAVEMENT]), "road", false)

	var y: float = b._sample_y(c, mid.x, mid.y, false)
	b._add_disc(st, mid.x, y + 0.40, mid.y, r - half - 1.0, 40, RoadMeshBuilder.VERGE)
	b._add_disc(st, mid.x, y + 0.46, mid.y, (r - half) * 0.38, 20, RoadMeshBuilder.VERGE.darkened(0.18))
	# Arrows that show which way round it goes
	for i: int in range(0, ring.size(), 4):
		var flow: int = rg.get_one_way(ring[i])
		if flow < 0:
			continue
		var d: Vector2 = Vector2(ring[i] - c).normalized()
		var ahead: Vector2 = Vector2(-d.y, d.x)
		if ahead.dot(Vector2(RoadGraph.DIRS[flow])) < 0.0:
			ahead = -ahead
		b._emit_arrow(st, nowhere, mid.x + d.x * r, mid.y + d.y * r, ahead, false)
