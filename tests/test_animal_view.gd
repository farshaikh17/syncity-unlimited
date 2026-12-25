class_name TestAnimalView
extends RefCounted

## Unit tests for AnimalView: roaming farm and park animals, capped, near homes,
## off on Low quality.

static func run(assert_fn: Callable) -> void:
	_test_spawn_near_homes(assert_fn)
	_test_cap_respected(assert_fn)
	_test_stay_near_home(assert_fn)
	_test_off_on_low(assert_fn)


static func _world_with_homes() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 40, 40)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	# Inject a park and a farm directly (placement needs roads / deposits).
	world.services.service_buildings[1] = {
		"id": 1,
		"def_id": "park",
		"category": "park",
		"origin": Vector2i(8, 8),
		"size": Vector2i(1, 1),
	}
	world.utilities.utility_buildings[2] = {
		"id": 2,
		"def_id": "farm_estate",
		"origin": Vector2i(11, 11),
		"size": Vector2i(3, 3),
	}
	return world


static func _test_spawn_near_homes(assert_fn: Callable) -> void:
	var world: SimWorld = _world_with_homes()
	var view: AnimalView = AnimalView.new()
	view.setup(world)
	for step: int in range(600):
		view._process(0.1)
	assert_fn.call(view._animals.size() > 0, "Animals spawn near farms and parks (%d)" % view._animals.size())
	world.free()


static func _test_cap_respected(assert_fn: Callable) -> void:
	var world: SimWorld = _world_with_homes()
	var view: AnimalView = AnimalView.new()
	view.setup(world)
	for step: int in range(600):
		view._process(0.1)
	assert_fn.call(view._animals.size() <= AnimalView.MAX_ANIMALS, "Animal count stays within the cap (%d of %d)" % [view._animals.size(), AnimalView.MAX_ANIMALS])
	world.free()


static func _test_stay_near_home(assert_fn: Callable) -> void:
	var world: SimWorld = _world_with_homes()
	var view: AnimalView = AnimalView.new()
	view.setup(world)
	for step: int in range(600):
		view._process(0.1)
	var limit: float = AnimalView.WANDER_RADIUS_TILES * world.terrain.tile_size * 2.0
	for u: Dictionary in view._animals:
		var home: Vector2i = u["home"] as Vector2i
		var pos: Vector3 = u["pos"] as Vector3
		var home_pos: Vector3 = world.terrain.tile_to_world(home.x, home.y)
		assert_fn.call(pos.distance_to(home_pos) < limit, "Animal stays near its home (%.1f m < %.1f m)" % [pos.distance_to(home_pos), limit])
	world.free()


static func _test_off_on_low(assert_fn: Callable) -> void:
	var world: SimWorld = _world_with_homes()
	var settings: GameSettings = GameSettings.new()
	settings.quality_preset = GameSettings.QualityPreset.LOW
	var view: AnimalView = AnimalView.new()
	view.setup(world, settings)
	assert_fn.call(not view._enabled, "Animals are off on Low quality")
	for step: int in range(200):
		view._process(0.1)
	assert_fn.call(view._animals.size() == 0, "No animals spawn on Low quality (%d)" % view._animals.size())
	world.free()
