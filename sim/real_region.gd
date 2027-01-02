class_name RealRegion
extends RefCounted
## A landscape made from real height and map data (Copernicus DEM GLO-30, OpenStreetMap; see assets/CREDITS.md). One file of
## heights (assets/maps/<id>.bin, the same SCMP format as MumbaiLand) and one of routes, landmarks and sources
## (data/regions/<id>.json). The whole square region (RegionLayout.TILES tiles a side) is a window on that data. RegionNatural
## puts its city lands, routes and trees on top of it, so the region map and the city on a plot are cut from the same ground.
## Pure simulation.

const TILES: int = RegionLayout.TILES

static var _cache: Dictionary = {}

var id: String = ""
var meta: Dictionary = {}
## Inner size of the data, in samples.
var size: Vector2i = Vector2i.ZERO
var _step: int = 4
var _pad: Vector2i = Vector2i.ZERO
var _outer_size: Vector2i = Vector2i.ZERO
var _inner: PackedInt32Array = PackedInt32Array()
var _outer: PackedInt32Array = PackedInt32Array()
## The square window on the data that fills the region, in data samples: a position and one side.
var _window_pos: Vector2 = Vector2.ZERO
var _window_side: float = 1.0
## Mumbai's route file is already in region tiles of the old Mumbai map.
var _routes_in_region_tiles: bool = false


static func shared(p_id: String) -> RealRegion:
	if not _cache.has(p_id):
		_cache[p_id] = RealRegion.new(p_id)
	return _cache[p_id] as RealRegion


func _init(p_id: String) -> void:
	id = p_id
	var meta_file: FileAccess = FileAccess.open("res://data/regions/%s.json" % id, FileAccess.READ)
	if meta_file != null:
		var parsed: Variant = JSON.parse_string(meta_file.get_as_text())
		if parsed is Dictionary:
			meta = parsed as Dictionary
	# Mumbai's heights are the file the first Mumbai map already uses (byte for byte the same).
	var file_id: String = "mumbai" if id == "mumbai_coast_hills" else id
	var data: PackedByteArray = FileAccess.get_file_as_bytes("res://assets/maps/%s.bin" % file_id)
	if data.size() < 36 or data.slice(0, 4).get_string_from_ascii() != "SCMP":
		push_error("The map data of region %s is missing." % id)
		return
	size = Vector2i(data.decode_u32(4), data.decode_u32(8))
	_step = maxi(1, data.decode_u32(12))
	_pad = Vector2i(data.decode_u32(16), data.decode_u32(20))
	_outer_size = Vector2i(data.decode_u32(24), data.decode_u32(28))
	var body: PackedByteArray = data.slice(36).decompress(data.decode_u32(32), FileAccess.COMPRESSION_DEFLATE)
	var inner_count: int = (size.x + 1) * (size.y + 1)
	_inner = MumbaiLand._unpack(body, 0, size.x + 1, size.y + 1)
	_outer = MumbaiLand._unpack(body, inner_count * 2, _outer_size.x, _outer_size.y)
	var side: float = float(maxi(size.x, size.y))
	_window_side = side
	_window_pos = Vector2(float(size.x) * 0.5 - side * 0.5, float(size.y) * 0.5 - side * 0.5)
	_routes_in_region_tiles = false


func is_loaded() -> bool:
	return not _inner.is_empty() and size.x > 0 and size.y > 0


## Height in metres at a position of the data, in samples (fractions allowed). Beyond the data the country is mirrored.
func data_height(x: float, y: float) -> float:
	if _inner.is_empty():
		return 2.0
	if x >= 0.0 and y >= 0.0 and x <= float(size.x) - 0.001 and y <= float(size.y) - 0.001:
		var i: int = int(x)
		var j: int = int(y)
		var u: float = x - float(i)
		var v: float = y - float(j)
		var stride: int = size.x + 1
		var at: int = j * stride + i
		return lerpf(lerpf(_inner[at], _inner[at + 1], u), lerpf(_inner[at + stride], _inner[at + stride + 1], u), v) * 0.01
	var ox: float = pingpong((x + float(_pad.x)) / float(_step), float(_outer_size.x) - 1.001)
	var oy: float = pingpong((y + float(_pad.y)) / float(_step), float(_outer_size.y) - 1.001)
	var k: int = int(oy) * _outer_size.x + int(ox)
	var fx: float = ox - floorf(ox)
	var fy: float = oy - floorf(oy)
	return lerpf(lerpf(_outer[k], _outer[k + 1], fx), lerpf(_outer[k + _outer_size.x], _outer[k + _outer_size.x + 1], fx), fy) * 0.01


## Region tile to a position in the data.
func to_data(p: Vector2) -> Vector2:
	return _window_pos + p / float(TILES) * _window_side


func from_data(p: Vector2) -> Vector2:
	return (p - _window_pos) / _window_side * float(TILES)


## Height in metres of the corner at region tile (gx, gy).
func height(gx: float, gy: float) -> float:
	var d: Vector2 = to_data(Vector2(gx, gy))
	return data_height(d.x, d.y)


func name_of() -> String:
	return str(meta.get("name", id))


func climate() -> String:
	return str(meta.get("climate", "temperate"))


func sources() -> Array:
	return meta.get("sources", []) as Array


## Roads and railways in the format of RegionNatural.routes: [{"kind": "road"|"rail", "pts": PackedVector2Array in region
## tiles, "plot": -1, "name": String, "tunnels": []}]. Only the big lines are kept: motorways and trunk roads, main railways.
## They are cut to the part inside the region, smoothed and given a point every few tiles.
func routes(max_roads: int = 10, max_rails: int = 6) -> Array[Dictionary]:
	var list: Array = meta.get("routes", []) as Array
	var file_routes: Array = list
	if file_routes.is_empty():
		var extra: FileAccess = FileAccess.open("res://data/regions/%s_routes_landmarks.json" % id.trim_suffix("_coast_hills"), FileAccess.READ)
		if extra != null:
			var parsed: Variant = JSON.parse_string(extra.get_as_text())
			if parsed is Dictionary:
				file_routes = (parsed as Dictionary).get("routes", []) as Array
				_routes_in_region_tiles = true
	var roads: Array[Dictionary] = []
	var rails: Array[Dictionary] = []
	for r_v: Variant in file_routes:
		var r: Dictionary = r_v as Dictionary
		var kind: String = "rail" if str(r.get("kind", "road")) == "rail" else "road"
		var raw: Array = r.get("pts", []) as Array
		if raw.size() < 4:
			continue
		var pts: PackedVector2Array = PackedVector2Array()
		for p_v: Variant in raw:
			var p: Array = p_v as Array
			var at: Vector2 = Vector2(float(p[0]), float(p[1]))
			if _routes_in_region_tiles:
				# The old Mumbai map: region tiles centred on x 512, 1.25 data samples to a tile.
				at = from_data(Vector2((at.x - 512.0) * 1.25 + 256.0, at.y * 1.25))
			else:
				at = from_data(at)
			pts.append(at)
		pts = _clip(pts)
		if pts.size() < 4:
			continue
		var length: float = 0.0
		for i: int in range(1, pts.size()):
			length += pts[i].distance_to(pts[i - 1])
		if length < 120.0:
			continue
		var subtype: String = str(r.get("subtype", ""))
		if subtype == "subway" or subtype == "monorail" or bool(r.get("tunnel", false)) and length < 400.0:
			continue
		var weight: float = length
		if kind == "road" and not (subtype in ["motorway", "trunk", ""]):
			weight *= 0.5
		var entry: Dictionary = {"kind": kind, "pts": pts, "plot": -1, "name": str(r.get("name", "")), "weight": weight}
		if kind == "road":
			roads.append(entry)
		else:
			rails.append(entry)
	var out: Array[Dictionary] = []
	for group: Array in [[roads, max_roads], [rails, max_rails]]:
		var items: Array[Dictionary] = []
		items.assign(group[0])
		items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["weight"]) > float(b["weight"]))
		for i: int in range(mini(items.size(), int(group[1]))):
			var e: Dictionary = items[i]
			e.erase("weight")
			var smooth: PackedVector2Array = RegionNatural._resample(RegionNatural._chaikin(e["pts"] as PackedVector2Array, 2), float(RegionNatural.FINE))
			e["pts"] = smooth
			var none: Array[Vector2i] = []
			e["tunnels"] = none
			out.append(e)
	return out


## The longest stretch of a line that lies inside the region (with a small margin).
static func _clip(pts: PackedVector2Array) -> PackedVector2Array:
	var best: PackedVector2Array = PackedVector2Array()
	var run: PackedVector2Array = PackedVector2Array()
	var lo: float = 4.0
	var hi: float = float(TILES) - 4.0
	for p: Vector2 in pts:
		if p.x >= lo and p.y >= lo and p.x <= hi and p.y <= hi:
			run.append(p)
		else:
			if run.size() > best.size():
				best = run
			run = PackedVector2Array()
	if run.size() > best.size():
		best = run
	return best


## Landmarks in region tiles: [{"name", "category", "pos": Vector2}].
func landmarks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var list: Array = meta.get("landmarks", []) as Array
	if list.is_empty():
		var extra: FileAccess = FileAccess.open("res://data/regions/%s_routes_landmarks.json" % id.trim_suffix("_coast_hills"), FileAccess.READ)
		if extra != null:
			var parsed: Variant = JSON.parse_string(extra.get_as_text())
			if parsed is Dictionary:
				list = (parsed as Dictionary).get("landmarks", []) as Array
	for l_v: Variant in list:
		var l: Dictionary = l_v as Dictionary
		var t: Variant = l.get("tile", null)
		if not (t is Array) or (t as Array).size() < 2:
			continue
		var at: Vector2 = Vector2(float((t as Array)[0]), float((t as Array)[1]))
		at = from_data(Vector2((at.x - 512.0) * 1.25 + 256.0, at.y * 1.25)) if _routes_in_region_tiles else from_data(at)
		if at.x < 0.0 or at.y < 0.0 or at.x > float(TILES) or at.y > float(TILES):
			continue
		out.append({"name": str(l.get("name", "")), "category": str(l.get("category", "")), "pos": at})
	return out
