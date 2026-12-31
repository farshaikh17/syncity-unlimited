class_name TestLodSwaps
extends RefCounted
## Buildings change between near, mid and far without flickering, and a far view stays cheap.


static func run(assert_fn: Callable) -> void:
	print("--- TestLodSwaps ---")
	var layer: OwnerBuildingLayer = OwnerBuildingLayer.new()
	var parts: Array = []
	for i: int in range(600):
		var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(float(i % 30) * 9.0, 0.0, float(i / 30) * 9.0))
		parts.append({"id": "Street_Row_0%d" % (1 + i % 5), "xf": xf, "col": Color.WHITE, "bid": i})
	layer.set_chunk_parts(Vector2i(0, 0), parts)
	layer.commit()
	var down: Vector3 = Vector3(0, -1, 0.001).normalized()
	# The camera hovers: a step of 3 m back and forth, which used to swap the buildings at the limits every time.
	layer.refresh(Vector3(120.0, 30.0, 90.0), down)
	layer.refresh(Vector3(123.0, 30.0, 90.0), down)
	var settled: Dictionary = _levels(layer)
	var changes: int = 0
	for k: int in range(10):
		layer.refresh(Vector3(120.0 if k % 2 == 0 else 123.0, 30.0, 90.0), down)
		var now: Dictionary = _levels(layer)
		for key: Variant in now:
			if now[key] != settled.get(key, ""):
				changes += 1
		changes += maxi(0, settled.size() - now.size())
		settled = now
	assert_fn.call(not settled.is_empty() and changes == 0, "A camera hovering on the spot swaps no building (%d swaps)" % changes)
	var lod: Dictionary = OwnerBuildingTable.lod()
	assert_fn.call(float(layer.stats["near_tris"]) <= float(lod["near_tri_budget"]) and float(layer.stats["mid_tris"]) <= float(lod["mid_tri_budget"]), "Triangle budgets still hold")
	# Moving far enough does change the levels, and the detail follows the camera.
	layer.refresh(Vector3(240.0, 30.0, 150.0), down)
	var moved: Dictionary = _levels(layer)
	assert_fn.call(moved.keys() != settled.keys(), "Detail follows the camera when it really moves")
	layer.refresh(Vector3(130.0, 700.0, 90.0), down)
	assert_fn.call(int(layer.stats["near"]) == 0 and int(layer.stats["mid"]) == 0 and int(layer.stats["far"]) == 600, "From high up every building is the cheap box")
	layer.free()


## Which buildings are drawn in detail, and how: "slot:part" -> "near" or "mid".
static func _levels(layer: OwnerBuildingLayer) -> Dictionary:
	var out: Dictionary = {}
	for si: int in range(layer._slot_list.size()):
		for level: String in ["near", "mid"]:
			for pi: int in layer._slot_list[si][level + "_list"] as PackedInt32Array:
				out["%d:%d" % [si, pi]] = level
	return out
