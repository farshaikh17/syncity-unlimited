class_name TestOCBuildableLand
extends RefCounted
## V3-829 every map type gives buildable land: new worlds made from several seeds and sizes all
## have tiles that are not water and not too steep, and a road can be placed on them.

static func run(assert_fn: Callable) -> void:
	var seeds: Array[int] = [1, 7, 42, 123, 999, 2024, 31415]
	var sizes: Array[int] = [64, 128, 192]
	for seed: int in seeds:
		for size: int in sizes:
			var world: SimWorld = SimWorld.new(seed, size, size)
			var buildable: int = 0
			for y: int in range(world.height):
				for x: int in range(world.width):
					if not world.terrain.is_water_tile(x, y) and not world.terrain.is_too_steep(x, y):
						buildable += 1
			assert_fn.call(buildable > 0, "Buildable land: seed %d size %d has buildable tiles (%d)" % [seed, size, buildable])
			# A short road can be placed on that buildable land.
			var placed: bool = false
			for y: int in range(2, world.height - 3, 4):
				for x: int in range(2, world.width - 5, 4):
					if world.command_bus.place_road(Vector2i(x, y), Vector2i(x + 3, y), "street"):
						placed = true
						break
				if placed:
					break
			assert_fn.call(placed, "Buildable land: seed %d size %d a road can be placed" % [seed, size])
