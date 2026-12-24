extends SceneTree
## Builds a residential sample city through the command bus and saves it,
## so it can be rebuilt after any change to saving. Part of V3-801.
## Run: godot --headless --path . --script res://tools/sample_city.gd [-- <save path>]

const ORIGIN: Vector2i = Vector2i(20, 20)

var world: SimWorld

func _init() -> void:
	world = SimWorld.new(42, 256, 256)
	world.terrain.heights.fill(2.0)
	world.milestones.unlock_all()

	# Main road spine
	world.command_bus.place_road(ORIGIN, ORIGIN + Vector2i(64, 0), "road")
	world.command_bus.place_road(ORIGIN + Vector2i(32, 0), ORIGIN + Vector2i(32, 48), "road")

	# Power and water
	world.command_bus.place_service(ORIGIN + Vector2i(10, 8), "wind_turbine")
	world.command_bus.place_service(ORIGIN + Vector2i(12, 8), "water_tower")

	# Residential zones along the roads
	world.command_bus.zone_area(Rect2i(2, 2, 28, 6), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(34, 2, 28, 6), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(2, 10, 28, 6), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(34, 10, 28, 6), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(2, 18, 28, 6), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(34, 18, 28, 6), Zones.Type.RESIDENTIAL_LOW)

	# Run some months so buildings grow
	world.tick(120)  # 4 months

	# Save the city
	var save_args: PackedStringArray = OS.get_cmdline_user_args()
	var path: String = save_args[0] if save_args.size() > 0 else "user://sample_residential.city"
	SaveFiles.ensure_dir()
	var ok: bool = SaveLoad.save_to_file(world, path)
	if ok:
		print("Saved sample residential city to ", path)
	else:
		printerr("Failed to save sample residential city to ", path)
	quit(0)
