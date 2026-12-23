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


func from_bytes(bytes: PackedByteArray) -> void:
	if data_type == DataType.BYTE:
		_bytes = bytes.duplicate()
		_bytes.resize(width * height)
	else:
		_floats = bytes.to_float32_array()
		_floats.resize(width * height)


func raw_floats() -> PackedFloat32Array:
	return _floats


func raw_bytes() -> PackedByteArray:
	return _bytes


func downsample_mean(factor: int = 4) -> GridLayer:
	var out: GridLayer = new_coarse(factor)
	downsample_rows(out, factor, 0, out.height)
	return out


## An empty layer in which one tile stands for factor x factor tiles of this one.
func new_coarse(factor: int = 4) -> GridLayer:
	return GridLayer.new(ceili(float(width) / float(factor)), ceili(float(height) / float(factor)), DataType.FLOAT, 0.0)


## Fills rows cy_start to cy_end of a coarse layer with the mean of this layer's tiles, so the work can be spread over several steps.
func downsample_rows(out: GridLayer, factor: int, cy_start: int, cy_end: int) -> void:
	var cw: int = out.width
	var sums: PackedFloat32Array = out.raw_floats()
	var counts: PackedInt32Array = PackedInt32Array()
	counts.resize(cw * out.height)
	counts.fill(0)
	for y: int in range(cy_start * factor, mini(height, cy_end * factor)):
		var cy: int = y / factor
		var row_off: int = y * width
		var crow_off: int = cy * cw
		for x: int in range(width):
			var cidx: int = crow_off + (x / factor)
			var val: float = float(_bytes[row_off + x]) if data_type == DataType.BYTE else _floats[row_off + x]
			sums[cidx] += val
			counts[cidx] += 1
	for i: int in range(cy_start * cw, cy_end * cw):
		if counts[i] > 0:
			sums[i] /= float(counts[i])


func blend_diffuse(alpha: float = 0.5, decay: float = 0.0) -> void:
	if data_type != DataType.FLOAT:
		blur(1)
		return
	var next_floats: PackedFloat32Array = PackedFloat32Array()
	next_floats.resize(width * height)
	var keep: float = 1.0 - alpha
	var scale: float = 1.0 - decay
	for y: int in range(height):
		for x: int in range(width):
			var idx: int = y * width + x
			var avg: float = _sample_box_3x3(x, y)
			next_floats[idx] = clampf((_floats[idx] * keep + avg * alpha) * scale, 0.0, 255.0)
	_floats = next_floats


func copy_from_coarse(coarse: GridLayer, factor: int = 4) -> void:
	copy_from_coarse_rows(coarse, factor, 0, height)


func copy_from_coarse_rows(coarse: GridLayer, factor: int, y_start: int, y_end: int) -> void:
	if data_type != DataType.FLOAT:
		return
	var cf: PackedFloat32Array = coarse.raw_floats()
	var cw: int = coarse.width
	var ch: int = coarse.height
	var ys: int = clampi(y_start, 0, height)
	var ye: int = clampi(y_end, ys, height)
	for y: int in range(ys, ye):
		var fy: float = (float(y) + 0.5) / float(factor) - 0.5
		var y0: int = clampi(floori(fy), 0, ch - 1)
		var y1: int = mini(y0 + 1, ch - 1)
		var ty: float = clampf(fy - float(y0), 0.0, 1.0)
		var row_off: int = y * width
		for x: int in range(width):
			var fx: float = (float(x) + 0.5) / float(factor) - 0.5
			var x0: int = clampi(floori(fx), 0, cw - 1)
			var x1: int = mini(x0 + 1, cw - 1)
			var tx: float = clampf(fx - float(x0), 0.0, 1.0)
			var v00: float = cf[y0 * cw + x0]
			var v10: float = cf[y0 * cw + x1]
			var v01: float = cf[y1 * cw + x0]
			var v11: float = cf[y1 * cw + x1]
			_floats[row_off + x] = lerpf(lerpf(v00, v10, tx), lerpf(v01, v11, tx), ty)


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
