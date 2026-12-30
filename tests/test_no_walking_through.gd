class_name TestNoWalkingThrough
extends RefCounted
## People on a pavement and animals in a field never walk through each other.


static func run(assert_fn: Callable) -> void:
	_people(assert_fn)
	_animals(assert_fn)


static func _people(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(4, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.command_bus.place_road(Vector2i(4, 20), Vector2i(50, 20), "road")
	world.command_bus.place_service(Vector2i(4, 22), "coal_plant")
	world.command_bus.place_service(Vector2i(8, 22), "water_tower")
	world.command_bus.zone_area(Rect2i(10, 16, 30, 4), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.zone_area(Rect2i(10, 21, 30, 4), Zones.Type.RESIDENTIAL_LOW)
	world.tick(200)
	var view: PedestrianView = PedestrianView.new()
	view.setup(world)
	assert_fn.call(view.get_person_count() > 10, "Walkers: the test street has people (%d)" % view.get_person_count())
	var walkers: Array[Array] = []
	for cc: Variant in view._shown:
		var xs: Array = view._shown[cc]["x"]
		for i: int in range(xs.size()):
			walkers.append([xs[i], (view._shown[cc]["k"] as PackedColorArray)[i]])
	var closest: float = INF
	for step: int in range(240): # two minutes, twice a second
		view._walk_time = float(step) * 0.5
		var at: Array[Vector3] = []
		for w: Array in walkers:
			at.append(view.person_position(w[0] as Transform3D, w[1] as Color))
		for i: int in range(at.size()):
			for j: int in range(i + 1, at.size()):
				closest = minf(closest, at[i].distance_to(at[j]))
	assert_fn.call(closest > 0.45, "Walkers: no two people ever come within a shoulder's width (closest %.2f m)" % closest)
	view.free()


static func _animals(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	var view: AnimalView = AnimalView.new()
	view.sim_world = world
	view._ensure_meshes()
	view._rng.seed = 11
	for i: int in range(8):
		var node: MeshInstance3D = MeshInstance3D.new()
		view.add_child(node)
		var pos: Vector3 = world.terrain.tile_to_world(20, 20) + Vector3(float(i % 4) * 5.0, 0.0, float(i / 4) * 5.0)
		view._animals.append({"id": i, "node": node, "home": Vector2i(20, 20), "kind": 0, "pos": pos, "target": world.terrain.tile_to_world(21, 21), "timer": 0.0, "life": 0.0})
	var closest: float = INF
	for step: int in range(600):
		for u: Dictionary in view._animals:
			view._update_animal(u, 0.1)
		for i: int in range(view._animals.size()):
			for j: int in range(i + 1, view._animals.size()):
				var a: Vector3 = view._animals[i]["pos"]
				var b: Vector3 = view._animals[j]["pos"]
				closest = minf(closest, Vector2(a.x - b.x, a.z - b.z).length())
	assert_fn.call(closest >= AnimalView.APART_M - 0.01, "Animals: they keep clear of each other (closest %.2f m)" % closest)
	view.free()
