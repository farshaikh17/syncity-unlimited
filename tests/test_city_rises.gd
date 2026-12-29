class_name TestCityRises
extends RefCounted
## The city grows from small houses to towers by itself as the land gets better (job 9), and what it builds has an approved model.


static func run(assert_fn: Callable) -> void:
	_rises(assert_fn)
	_every_step_has_a_model(assert_fn)


## One street of land zoned for towers. Only the worth of the land changes; nothing is built by hand. Demand is held up so that the
## test is about the land alone, and there is enough power and water.
static func _rises(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	var bus: CommandBus = world.command_bus
	bus.place_road(Vector2i(4, 20), Vector2i(50, 20), "avenue")
	for x: int in [4, 30]:
		bus.place_service(Vector2i(x, 22), "coal_plant")
	for x: int in [8, 12, 16, 20]:
		bus.place_service(Vector2i(x, 22), "water_tower")
	bus.zone_area(Rect2i(10, 16, 30, 4), Zones.Type.RESIDENTIAL_HIGH)
	world.utilities.recompute(world)

	var heights: Array[float] = []
	var tallest: Array[int] = []
	for worth: float in [70.0, 120.0, 200.0]:
		for month: int in range(10):
			for y: int in range(world.height):
				for x: int in range(world.width):
					world.desirability_r_layer.set_value(x, y, worth)
			world.demand_model.recompute(world.buildings, world.tuning)
			world.demand_model.demand_by_cat_tier[Zones.Category.RESIDENTIAL] = [50.0, 50.0, 50.0]
			GrowthSystem.grow_month(world)
		var total: float = 0.0
		var densest: int = 0
		for b_v: Variant in world.buildings.values():
			total += float((b_v as Dictionary).get("height_m", 0.0))
			densest = maxi(densest, int((b_v as Dictionary)["density"]))
		heights.append(total / float(maxi(1, world.buildings.size())))
		tallest.append(densest)
	assert_fn.call(not world.buildings.is_empty() and tallest[0] == 1 and tallest[2] == 3, "City rises: poor land has houses only, good land has towers %s" % str(tallest))
	assert_fn.call(heights[0] < heights[1] and heights[1] < heights[2] and heights[2] > heights[0] * 3.0, "City rises: the street gets taller as the land gets better (%.1f, %.1f, %.1f m)" % [heights[0], heights[1], heights[2]])


## Every home, shop and office the city can choose to build has an approved owner model for its density and wealth.
static func _every_step_has_a_model(assert_fn: Callable) -> void:
	var registry: BuildingRegistry = BuildingRegistry.new()
	var missing: Array[String] = []
	var checked: int = 0
	for def_v: Variant in registry.definitions.values():
		var def: Dictionary = def_v as Dictionary
		var cat: int = int(def["zone_cat"])
		if cat != Zones.Category.RESIDENTIAL and cat != Zones.Category.COMMERCIAL:
			continue
		checked += 1
		var rows: Array[Dictionary] = OwnerBuildingTable.candidates(cat, int(def.get("density", 1)), int(def.get("tier", 1)), DemandModel.kind_of(def, cat), false)
		if rows.is_empty():
			missing.append(str(def["id"]))
	assert_fn.call(checked > 10 and missing.is_empty(), "City rises: every home, shop and office has an approved model (%d checked, without one: %s)" % [checked, str(missing)])
