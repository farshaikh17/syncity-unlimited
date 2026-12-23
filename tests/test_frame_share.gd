extends RefCounted
## Heavy redraws are spread over several frames. The result must be the same as drawing everything at once.


static func run(assert_fn: Callable) -> void:
	FrameShare._taken_frame = -1
	assert_fn.call(FrameShare.claim() and not FrameShare.claim(), "Only one view does heavy work in a frame")
	FrameShare._taken_frame = -1
	var world: SimWorld = ShowcaseBuilder.build_showcase_world()
	_people(assert_fn, world)
	_yards(assert_fn, world)


static func _people(assert_fn: Callable, world: SimWorld) -> void:
	var view: PedestrianView = PedestrianView.new()
	view.setup(world)
	var at_once: int = view.get_person_count()
	var chunks: int = view._shown.size()
	assert_fn.call(at_once > 0 and chunks > 0, "The test town has people on its pavements (%d in %d chunks)" % [at_once, chunks])
	var kept: Node = ((view._shown.values()[0] as Dictionary)["nodes"] as Array)[0] as Node
	view._begin()
	var steps: int = 0
	while view._refreshing and steps < 100000:
		view._advance(0) # a deadline that is always over: the smallest possible steps
		steps += 1
	assert_fn.call(steps > 3 and view.get_person_count() == at_once and view._shown.size() == chunks, "People refreshed in %d small steps are the same people" % steps)
	assert_fn.call(not kept.is_queued_for_deletion(), "A part of town where nothing changed is not drawn again")
	view.free()


static func _yards(assert_fn: Callable, world: SimWorld) -> void:
	var view: YardView = YardView.new()
	view.setup(world, StandardMaterial3D.new())
	var before: Dictionary = _yard_sizes(view)
	view.mark_all()
	var steps: int = 0
	while not (view._dirty.is_empty() and view._job.is_empty()) and steps < 100000:
		view._draw_on(0)
		steps += 1
	assert_fn.call(not before.is_empty() and steps > before.size() and _yard_sizes(view) == before, "Yards drawn in %d small steps are the same yards" % steps)
	view.free()


static func _yard_sizes(view: YardView) -> Dictionary:
	var out: Dictionary = {}
	for c_v: Variant in view._chunks.keys():
		var mesh: ArrayMesh = (view._chunks[c_v] as MeshInstance3D).mesh as ArrayMesh
		out[c_v] = [mesh.surface_get_array_len(0), mesh.get_aabb()]
	return out
