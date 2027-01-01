extends RefCounted
## A moving version of a model (<id>_anim) is what the game draws for <id>, and its pieces move.


static func run(assert_true: Callable) -> void:
	var id: String = "farm_barn_01"
	var files: Dictionary = OwnerModels.building_files(id)
	assert_true.call(str(files.get("near", "")).ends_with(id + "_anim_near.glb"), "the moving version of a design is the one drawn")
	var detail: Dictionary = OwnerModels.building_detail(id)
	assert_true.call(detail.has("motion"), "its moving pieces are found")
	if not detail.has("motion"):
		return
	var motion: Dictionary = detail["motion"] as Dictionary
	var parts: Array = motion["parts"] as Array
	assert_true.call(not parts.is_empty(), "it has at least one moving piece")
	var moves: bool = false
	for part_v: Variant in parts:
		var frames: Array = (part_v as Dictionary)["frames"] as Array
		for f: Variant in frames:
			moves = moves or not (f as Transform3D).is_equal_approx(frames[0] as Transform3D)
	assert_true.call(moves, "the pieces are not in the same place in every frame")
	var still: int = OwnerModels.triangle_count(motion["still"] as Mesh)
	for part_v: Variant in parts:
		still += OwnerModels.triangle_count((part_v as Dictionary)["mesh"] as Mesh)
	assert_true.call(still == int(detail["near_tris"]) or absi(still - int(detail["near_tris"])) < 100, "the still body and the pieces make up the whole model")
	var node: MovingParts = MovingParts.new()
	node.setup(motion, "test_moving", true)
	var where: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D(Basis.IDENTITY, Vector3(40, 0, 0))]
	node.set_buildings(where, PackedColorArray([Color.WHITE, Color.WHITE]))
	assert_true.call(node.meshes().size() == parts.size() and node.meshes()[0].multimesh.visible_instance_count == 2, "one group per moving piece, one copy per building")
	node.free()
	_others(assert_true)


## Pause stops people and animals, and scaffolding goes up and comes down again.
static func _others(assert_true: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 40, 40)
	world.terrain.heights.fill(2.0)
	world.services.service_buildings[1] = {"id": 1, "def_id": "park", "category": "park", "origin": Vector2i(30, 30), "size": Vector2i(1, 1)}
	var animals: AnimalView = AnimalView.new()
	animals.setup(world)
	for step: int in range(100):
		animals._process(0.1)
	assert_true.call(not animals._animals.is_empty(), "animals live by a park far from the map's corner")
	var before: Array[Vector3] = []
	for u: Dictionary in animals._animals:
		before.append(u["pos"] as Vector3)
	AnimalView.speed = 0.0
	for step: int in range(50):
		animals._process(0.1)
	var after: Array[Vector3] = []
	for u: Dictionary in animals._animals:
		after.append(u["pos"] as Vector3)
	AnimalView.speed = 1.0
	assert_true.call(before == after, "animals stand still while the game is paused")
	animals.free()
	var walkers: PedestrianView = PedestrianView.new()
	walkers._process(1.0)
	PedestrianView.speed = 0.0
	walkers._process(1.0)
	PedestrianView.speed = 1.0
	assert_true.call(is_equal_approx(walkers._walk_time, 1.0), "people stand still while the game is paused")
	walkers.free()
	assert_true.call(BuildingView.scaffold_share(0.0) == 0.0 and BuildingView.scaffold_share(0.75) == 1.0 and BuildingView.scaffold_share(1.0) == 0.0, "scaffolding goes up and comes down")
