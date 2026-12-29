class_name TestDoubleClickMove
extends RefCounted
## A double click on the map glides the camera there.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 64, 64)
	var holder: Node3D = Node3D.new()
	var rig: CameraRig = CameraRig.new()
	holder.add_child(rig)
	rig._ready()
	rig.configure(512.0, 512.0, world.tuning.get("camera", {}) as Dictionary, world.terrain)
	var tools: ToolController = ToolController.new()
	tools.sim_world = world
	tools.camera_rig = rig
	var from: Vector3 = rig.position
	tools.move_to_tile(Vector2i(10, 50))
	var there: Vector3 = world.terrain.tile_to_world(10, 50)
	assert_fn.call(rig.position.is_equal_approx(from), "Double click: the camera does not jump")
	for i: int in range(120):
		rig._process(0.05)
	assert_fn.call(Vector2(rig.position.x - there.x, rig.position.z - there.z).length() < 1.0, "Double click: and glides to the clicked tile")
	tools.move_to_tile(Vector2i(-1, -1))
	rig._process(0.05)
	assert_fn.call(Vector2(rig.position.x - there.x, rig.position.z - there.z).length() < 1.0, "Double click: off the map moves nothing")
	tools.free()
	holder.free()
