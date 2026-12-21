class_name GridLayer
extends RefCounted
## Typed 2D simulation layer backed by PackedFloat32Array or PackedByteArray.

enum DataType { FLOAT, BYTE }

var width: int
var height: int
var data_type: DataType
var _floats: PackedFloat32Array = PackedFloat32Array()
var _bytes: PackedByteArray = PackedByteArray()


func _init(p_width: int = 256, p_height: int = 256, p_type: DataType = DataType.FLOAT, default_value: float = 0.0) -> void:
	width = maxi(1, p_width)
	height = maxi(1, p_height)
	data_type = p_type
	var total: int = width * height
	if data_type == DataType.BYTE:
		_bytes.resize(total)
	else:
		_floats.resize(total)
	fill(default_value)


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and x < width and y >= 0 and y < height


func get_value(x: int, y: int) -> float:
	if not in_bounds(x, y):
		push_error("GridLayer.get_value out of bounds: (%d, %d)" % [x, y])
		return 0.0
	var idx: int = y * width + x
	return float(_bytes[idx]) if data_type == DataType.BYTE else _floats[idx]


func set_value(x: int, y: int, value: float) -> void:
	if not in_bounds(x, y):
		push_error("GridLayer.set_value out of bounds: (%d, %d)" % [x, y])
		return
	var idx: int = y * width + x
	if data_type == DataType.BYTE:
		_bytes[idx] = clampi(roundi(value), 0, 255)
	else:
		_floats[idx] = value


func fill(value: float) -> void:
	if data_type == DataType.BYTE:
		_bytes.fill(clampi(roundi(value), 0, 255))
	else:
		_floats.fill(value)


func blur(passes: int = 1) -> void:
	for _pass_idx: int in range(maxi(0, passes)):
		if data_type == DataType.BYTE:
			var next_bytes: PackedByteArray = PackedByteArray()
			next_bytes.resize(width * height)
			for y: int in range(height):
				for x: int in range(width):
					next_bytes[y * width + x] = clampi(roundi(_sample_box_3x3(x, y)), 0, 255)
			_bytes = next_bytes
		else:
			var next_floats: PackedFloat32Array = PackedFloat32Array()
			next_floats.resize(width * height)
			for y: int in range(height):
				for x: int in range(width):
					next_floats[y * width + x] = _sample_box_3x3(x, y)
			_floats = next_floats


func to_bytes() -> PackedByteArray:
	return _bytes if data_type == DataType.BYTE else _floats.to_byte_array()


func _sample_box_3x3(cx: int, cy: int) -> float:
	var sum: float = 0.0
	var count: int = 0
	for y: int in range(maxi(0, cy - 1), mini(height - 1, cy + 1) + 1):
		var row_offset: int = y * width
		for x: int in range(maxi(0, cx - 1), mini(width - 1, cx + 1) + 1):
			var idx: int = row_offset + x
			sum += float(_bytes[idx]) if data_type == DataType.BYTE else _floats[idx]
			count += 1
	return sum / float(count) if count > 0 else 0.0
