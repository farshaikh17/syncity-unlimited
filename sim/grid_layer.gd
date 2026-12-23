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
## The fine rows are added onto what the coarse layer already holds, row by row from the left (big maps spend real time here).
func downsample_rows(out: GridLayer, factor: int, cy_start: int, cy_end: int) -> void:
	var cw: int = out.width
	var sums: PackedFloat32Array = out.raw_floats()
	var floats: bool = data_type == DataType.FLOAT
	for cy: int in range(cy_start, cy_end):
		var y_from: int = cy * factor
		var y_to: int = mini(height, y_from + factor)
		if y_from >= y_to:
			continue
		for cx: int in range(cw):
			var x_from: int = cx * factor
			var x_to: int = mini(width, x_from + factor)
			var cidx: int = cy * cw + cx
			var count: int = (x_to - x_from) * (y_to - y_from)
			if count <= 0:
				continue
			for y: int in range(y_from, y_to):
				var row_off: int = y * width
				for x: int in range(x_from, x_to):
					# Added into the 32-bit cell one tile at a time: the rounding must stay as it always was.
					sums[cidx] += _floats[row_off + x] if floats else float(_bytes[row_off + x])
			sums[cidx] /= float(count)


func blend_diffuse(alpha: float = 0.5, decay: float = 0.0) -> void:
	if data_type != DataType.FLOAT:
		blur(1)
		return
	var next_floats: PackedFloat32Array = PackedFloat32Array()
	next_floats.resize(width * height)
	var src: PackedFloat32Array = _floats
	var keep: float = 1.0 - alpha
	var scale: float = 1.0 - decay
	var w: int = width
	for y: int in range(height):
		var edge_row: bool = y == 0 or y == height - 1
		var row: int = y * w
		for x: int in range(w):
			var idx: int = row + x
			var avg: float
			if edge_row or x == 0 or x == w - 1:
				avg = _sample_box_3x3(x, y)
			else:
				# The same nine cells in the same order as _sample_box_3x3, written out.
				var up: int = idx - w
				var down: int = idx + w
				avg = (src[up - 1] + src[up] + src[up + 1] + src[idx - 1] + src[idx] + src[idx + 1] + src[down - 1] + src[down] + src[down + 1]) / 9.0
			next_floats[idx] = clampf((src[idx] * keep + avg * alpha) * scale, 0.0, 255.0)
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
	# Which two coarse columns each tile lies between, and how far along: the same for every row.
	var left: PackedInt32Array = PackedInt32Array()
	var right: PackedInt32Array = PackedInt32Array()
	var along: PackedFloat64Array = PackedFloat64Array()
	left.resize(width)
	right.resize(width)
	along.resize(width)
	for x: int in range(width):
		var fx: float = (float(x) + 0.5) / float(factor) - 0.5
		left[x] = clampi(floori(fx), 0, cw - 1)
		right[x] = mini(left[x] + 1, cw - 1)
		along[x] = clampf(fx - float(left[x]), 0.0, 1.0)
	for y: int in range(ys, ye):
		var fy: float = (float(y) + 0.5) / float(factor) - 0.5
		var y0: int = clampi(floori(fy), 0, ch - 1)
		var y1: int = mini(y0 + 1, ch - 1)
		var ty: float = clampf(fy - float(y0), 0.0, 1.0)
		var row_off: int = y * width
		var top: int = y0 * cw
		var bottom: int = y1 * cw
		var x: int = 0
		while x < width:
			var x0: int = left[x]
			var x1: int = right[x]
			var v00: float = cf[top + x0]
			var v10: float = cf[top + x1]
			var v01: float = cf[bottom + x0]
			var v11: float = cf[bottom + x1]
			var end: int = x + 1
			while end < width and left[end] == x0:
				end += 1
			if v00 == v10 and v00 == v01 and v00 == v11:
				# Open country is one value all over: no blending needed.
				for i: int in range(row_off + x, row_off + end):
					_floats[i] = v00
			else:
				for k: int in range(x, end):
					var tx: float = along[k]
					_floats[row_off + k] = lerpf(lerpf(v00, v10, tx), lerpf(v01, v11, tx), ty)
			x = end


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
