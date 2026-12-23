class_name MumbaiLand
extends RefCounted
## The land of Mumbai, all of Salsette with the old island city, at about 1:6, with the country around it (V3-501). Made by
## tools/maps/make_mumbai.py from the Copernicus DEM; see assets/CREDITS.md for the notice it must carry. Pure simulation.

const PATH: String = "res://assets/maps/mumbai.bin"

static var _shared: MumbaiLand

var size: Vector2i
var _step: int
var _pad: Vector2i
var _outer_size: Vector2i
var _inner: PackedInt32Array
var _outer: PackedInt32Array


static func shared() -> MumbaiLand:
	if _shared == null:
		_shared = MumbaiLand.new()
	return _shared


func _init() -> void:
	var data: PackedByteArray = FileAccess.get_file_as_bytes(PATH)
	if data.size() < 36 or data.slice(0, 4).get_string_from_ascii() != "SCMP":
		push_error("The Mumbai map data is missing: " + PATH)
		return
	size = Vector2i(data.decode_u32(4), data.decode_u32(8))
	_step = data.decode_u32(12)
	_pad = Vector2i(data.decode_u32(16), data.decode_u32(20))
	_outer_size = Vector2i(data.decode_u32(24), data.decode_u32(28))
	var body: PackedByteArray = data.slice(36).decompress(data.decode_u32(32), FileAccess.COMPRESSION_DEFLATE)
	var inner_count: int = (size.x + 1) * (size.y + 1)
	_inner = _unpack(body, 0, size.x + 1, size.y + 1)
	_outer = _unpack(body, inner_count * 2, _outer_size.x, _outer_size.y)


## Each number is stored as its difference from the one to its left, in centimetres.
static func _unpack(body: PackedByteArray, at: int, w: int, h: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(w * h)
	for y: int in range(h):
		var v: int = 0
		for x: int in range(w):
			v += body.decode_s16(at + (y * w + x) * 2)
			out[y * w + x] = v
	return out


func height(gx: int, gy: int) -> float:
	if _inner.is_empty():
		return 2.0
	if gx >= 0 and gy >= 0 and gx <= size.x and gy <= size.y:
		return _inner[gy * (size.x + 1) + gx] * 0.01
	# Past the data the country is mirrored, so it never smears into stripes.
	var x: float = pingpong(float(gx + _pad.x) / _step, _outer_size.x - 1.001)
	var y: float = pingpong(float(gy + _pad.y) / _step, _outer_size.y - 1.001)
	var i: int = int(y) * _outer_size.x + int(x)
	var fx: float = x - floorf(x)
	return lerpf(lerpf(_outer[i], _outer[i + 1], fx), lerpf(_outer[i + _outer_size.x], _outer[i + _outer_size.x + 1], fx), y - floorf(y)) * 0.01


func fill(terrain: TerrainMap, origin: Vector2i) -> void:
	var stride: int = terrain.width + 1
	for cy: int in range(terrain.height + 1):
		for cx: int in range(terrain.width + 1):
			terrain.heights[cy * stride + cx] = height(origin.x + cx, origin.y + cy)
