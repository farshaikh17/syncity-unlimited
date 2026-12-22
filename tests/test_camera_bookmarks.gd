class_name TestCameraBookmarks
extends RefCounted
## Saved camera places: save, move away, come back.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.terrain.heights.fill(2.0)
	var holder: Node3D = Node3D.new()
	var rig: CameraRig = CameraRig.new()
	holder.add_child(rig)
	rig._ready()
	rig.configure(512.0, 512.0, {}, world.terrain)
	rig.start_at(Vector3(200.0, 0.0, 300.0), 200.0)
	var marks: CameraBookmarks = CameraBookmarks.new()
	holder.add_child(marks)
	marks.setup(rig, 987654)
	marks.slots = {}
	var said: Array[String] = []
	marks.message.connect(func(t: String) -> void: said.append(t))

	marks.go_to_slot(0)
	assert_fn.call(said.size() == 1 and "Nothing saved" in said[0], "An empty camera place says so")
	var saved: Dictionary = rig.get_view()
	marks.save_slot(0)
	assert_fn.call(said.size() == 2 and "Saved" in said[1], "Saving a camera place says so")

	rig.look_at_point(Vector3(60.0, 0.0, 60.0), 400.0)
	for i: int in range(200):
		rig._process(0.05)
	assert_fn.call(absf(rig.position.x - 60.0) < 1.0, "The camera moved away")
	marks.go_to_slot(0)
	for i: int in range(200):
		rig._process(0.05)
	assert_fn.call(absf(rig.position.x - float(saved["x"])) < 1.0 and absf(rig.position.z - float(saved["z"])) < 1.0, "The saved place brings the camera back")
	assert_fn.call(absf(rig._goal_zoom - float(saved["zoom"])) < 0.01, "The saved zoom comes back too")

	var again: CameraBookmarks = CameraBookmarks.new()
	holder.add_child(again)
	again.setup(rig, 987654)
	assert_fn.call(again.slots.has("0"), "Saved places are still there when the city is opened again")
	again.slots = {}
	again._store()
	holder.free()
