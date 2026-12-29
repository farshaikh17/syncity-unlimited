extends RefCounted
## Tests that ResourceView displays deposits while the cheat deposit brush is active,
## filters to the active brush kind to avoid unnecessary instances/lag, and hides when cleared.


static func run(assert_true: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.deposits.ensure()
	# Clear generated deposits so counts are exact.
	for k: String in ResourceSystem.KINDS:
		var blank: PackedByteArray = PackedByteArray()
		blank.resize(32 * 32)
		world.deposits.layers[k] = blank
	world.deposits.paint("coal", Vector2i(10, 10), 1, 150.0)
	world.deposits.paint("oil", Vector2i(20, 20), 1, 150.0)

	var state: Dictionary = {"brush": ""}
	var view: ResourceView = ResourceView.new()
	view.setup(world)
	view.brush_kind = func() -> String: return str(state["brush"])

	view._process(0.5)
	assert_true.call(not view._shown, "ResourceView stays hidden when no brush or extractor tool is active")
	assert_true.call(view._mmi.multimesh.instance_count == 0, "ResourceView has 0 instances when hidden")

	state["brush"] = "coal"
	view._process(0.5)
	assert_true.call(view._shown, "ResourceView shows when coal brush is held")
	var coal_count: int = 0
	var coal_arr: PackedByteArray = world.deposits.layers["coal"] as PackedByteArray
	for i: int in range(coal_arr.size()):
		if coal_arr[i] > 0:
			coal_count += 1
	assert_true.call(view._mmi.multimesh.instance_count == coal_count and coal_count > 0,
		"ResourceView displays only coal deposit tiles while coal brush is held (%d == %d)" % [view._mmi.multimesh.instance_count, coal_count])

	state["brush"] = "oil"
	view._process(0.5)
	var oil_count: int = 0
	var oil_arr: PackedByteArray = world.deposits.layers["oil"] as PackedByteArray
	for i: int in range(oil_arr.size()):
		if oil_arr[i] > 0:
			oil_count += 1
	assert_true.call(view._mmi.multimesh.instance_count == oil_count and oil_count > 0,
		"ResourceView switches to oil deposit tiles while oil brush is held (%d == %d)" % [view._mmi.multimesh.instance_count, oil_count])

	state["brush"] = ""
	view._process(0.5)
	assert_true.call(not view._shown and view._mmi.multimesh.instance_count == 0,
		"ResourceView hides again when brush is put away")

	view.free()
