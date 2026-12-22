class_name MinHeap
extends RefCounted
## A binary heap of values ordered by a float key, so shortest-path searches find the nearest open node without scanning the list.

var _keys: PackedFloat64Array = PackedFloat64Array()
var _vals: Array = []


func is_empty() -> bool:
	return _keys.is_empty()


func size() -> int:
	return _keys.size()


func clear() -> void:
	_keys.clear()
	_vals.clear()


func push(key: float, value: Variant) -> void:
	_keys.append(key)
	_vals.append(value)
	var i: int = _keys.size() - 1
	while i > 0:
		var parent: int = (i - 1) >> 1
		if _keys[parent] <= _keys[i]:
			break
		_swap(i, parent)
		i = parent


func peek_key() -> float:
	return _keys[0] if not _keys.is_empty() else INF


## Removes the smallest key and returns its value. Read peek_key() first when the key is needed too.
func pop() -> Variant:
	var top: Variant = _vals[0]
	var last: int = _keys.size() - 1
	_keys[0] = _keys[last]
	_vals[0] = _vals[last]
	_keys.resize(last)
	_vals.resize(last)
	var i: int = 0
	while true:
		var l: int = i * 2 + 1
		var r: int = l + 1
		var m: int = i
		if l < last and _keys[l] < _keys[m]:
			m = l
		if r < last and _keys[r] < _keys[m]:
			m = r
		if m == i:
			break
		_swap(i, m)
		i = m
	return top


func _swap(a: int, b: int) -> void:
	var k: float = _keys[a]
	_keys[a] = _keys[b]
	_keys[b] = k
	var v: Variant = _vals[a]
	_vals[a] = _vals[b]
	_vals[b] = v
