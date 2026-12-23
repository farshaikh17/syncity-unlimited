extends RefCounted
## V3-134: one small, repeatable material study using actual generated city buildings.

static func run(check: Callable) -> void:
	var material_script: GDScript = load("res://game/buildinggen/material_detail.gd") as GDScript if ResourceLoader.exists("res://game/buildinggen/material_detail.gd") else null
	var sample_script: GDScript = load("res://tools/material_sample.gd") as GDScript if ResourceLoader.exists("res://tools/material_sample.gd") else null
	check.call(material_script != null, "Original packed material detail is available")
	check.call(sample_script != null, "Five-building material sample can be reproduced")
	if material_script == null or sample_script == null:
		return
	var atlas: Image = material_script.call("make_image") as Image
	check.call(atlas.get_size() == Vector2i(256, 256) and atlas.has_mipmaps(), "Shared 256px material detail has mipmaps")
	check.call(atlas.get_data() == (material_script.call("make_image") as Image).get_data(), "Material detail is deterministic")
	var low: Vector4 = Vector4.ONE
	var high: Vector4 = Vector4.ZERO
	for y: int in range(256):
		for x: int in range(256):
			var c: Color = atlas.get_pixel(x, y)
			var v := Vector4(c.r, c.g, c.b, c.a)
			low = low.min(v)
			high = high.max(v)
	check.call((high - low).x > 0.2 and (high - low).y > 0.2 and (high - low).z > 0.2 and (high - low).w > 0.2, "Each packed material channel contains actual tonal detail")
	# At playing distance the fine grain averages away. Demand measurable
	# broad-scale variation, not just individual contrasting texture pixels.
	var broad_low := Vector4.ONE
	var broad_high := Vector4.ZERO
	for by: int in range(8):
		for bx: int in range(8):
			var total := Vector4.ZERO
			for y: int in range(32):
				for x: int in range(32):
					var c: Color = atlas.get_pixel(bx * 32 + x, by * 32 + y)
					total += Vector4(c.r, c.g, c.b, c.a)
			var m: Vector4 = total / 1024.0
			broad_low = broad_low.min(m)
			broad_high = broad_high.max(m)
	var broad: Vector4 = broad_high - broad_low
	check.call(broad.x > 0.25 and broad.y > 0.30 and broad.z > 0.32, "Render, masonry and roofs retain broad material variation (%s)" % str(broad))
	check.call(sample_script.has_method("review_views"), "Review includes close front/rear and normal playing zoom instead of distant-only shots")
	if sample_script.has_method("review_views"):
		var views: Array = sample_script.call("review_views")
		var close_count: int = 0
		var middle_count: int = 0
		var street_count: int = 0
		var front: bool = false
		var rear: bool = false
		for v: Dictionary in views:
			if float(v["distance"]) <= 60.0:
				close_count += 1
				front = front or float(v["yaw"]) < 90.0
				rear = rear or float(v["yaw"]) > 180.0
			if float(v["distance"]) <= 25.0 and float(v.get("height", 8.0)) <= 5.0:
				street_count += 1
			if float(v["distance"]) >= 100.0 and float(v["distance"]) <= 350.0:
				middle_count += 1
		check.call(close_count >= 4 and middle_count >= 2 and front and rear, "Both ends of the block get close front/rear views and two playing-zoom views")
		check.call(street_count >= 2, "Two actual street-height material detail cameras")
	check.call(material_script.call("get_texture") == material_script.call("get_texture"), "Building materials share a single texture instance")
	var world: SimWorld = sample_script.call("build") as SimWorld
	check.call(world.buildings.size() == 5, "Sample contains exactly five buildings")
	var kinds: Array[String] = []
	for b: Dictionary in world.buildings.values():
		kinds.append(str(b["kind"]))
	for kind: String in ["home", "flats", "shops", "offices", "manufacturing"]:
		check.call(kinds.has(kind), "Sample includes " + kind)
	var view: BuildingView = BuildingView.new()
	view.setup(world)
	view.flush_dirty_chunks()
	var batches: int = view.get_multimesh_batch_count()
	var count: int = view.get_rendered_instance_count()
	material_script.call("enable_preview", view.get_facade_material(), true)
	material_script.call("enable_preview", view.get_abandoned_facade_material(), true)
	view.flush_dirty_chunks()
	check.call(count == 5 and count == view.get_rendered_instance_count() and batches == view.get_multimesh_batch_count(), "Material preview does not change the five buildings or their mesh batching")
	view.free()
