extends RefCounted
## V3-140 to V3-144: the title screen town, the spring start, the sounds and the warning about a building out of reach.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.begin_in_spring()
	assert_fn.call(world.tick_count == 3 * world.ticks_per_month and not TerrainTools.is_founded(world), "A new city opens in April and its land is still free to shape")
	assert_fn.call(UiTheme.date_text(world.month_count) == "Apr, Year 1", "The date on screen says April, like the season")
	var back: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(back.start_tick == world.start_tick and back.tick_count == world.tick_count, "The day a city opened on is saved")

	var town: SimWorld = (load("res://scripts/main.gd") as GDScript).call("load_showcase") as SimWorld
	assert_fn.call(town != null and town.demand_model.pop_total > 5000 and town.wide.weather.snow_cover == 0.0, "The title screen has a built town without snow")

	for sound_name: String in Sfx.NAMES:
		if sound_name != "siren":
			var stream: AudioStreamWAV = Sfx.make_stream(sound_name)
			assert_fn.call(stream.data.size() > 2000, "Sound '%s' is made" % sound_name)

	var rig: CameraRig = CameraRig.new()
	var tc: ToolController = ToolController.new()
	tc.setup(back, rig)
	var told: Array[String] = []
	tc.left_unconnected.connect(func(title: String, _text: String) -> void: told.append(title))
	back.terrain.heights.fill(12.0) # Keep this connection check on a site without flood risk.
	tc.tool_state.service_id = "wind_turbine"
	tc.tool_state.set_mode(ToolState.Mode.UTILITY)
	tc.tool_state.update_hover(Vector2i(20, 20))
	tc.tool_state.begin_drag(Vector2i(20, 20))
	tc._commit_drag()
	assert_fn.call(told.size() == 1, "A plant placed away from any road says it is not connected")
	tc.free()
	rig.free()
