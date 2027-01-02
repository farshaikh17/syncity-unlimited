class_name TestGraphicsItems
extends RefCounted


static func run(check: Callable) -> void:
	var levels: Array[int] = [0, 1, 2, 3]
	for level: int in levels:
		var s: GameSettings = GameSettings.new()
		s.apply_preset(level as GameSettings.QualityPreset)
		var before: Dictionary = {"ssao": s.ssao_enabled, "shadows": s.shadows_enabled, "size": s.shadow_map_size, "scale": s.render_scale, "msaa": s.msaa_mode, "full": s.building_lod_full, "cull": s.building_lod_cull, "trees": s.tree_lod_scale, "refl": s.reflections_enabled, "glow": s.glow_enabled}
		# Reading every item and writing it back must not change what the level holds.
		for id: String in GraphicsItems.level_items():
			s.set_item(id, s.get_item(id))
		var same: bool = before["ssao"] == s.ssao_enabled and before["shadows"] == s.shadows_enabled and before["size"] == s.shadow_map_size and is_equal_approx(before["scale"], s.render_scale) and before["msaa"] == s.msaa_mode and is_equal_approx(before["full"], s.building_lod_full) and is_equal_approx(before["cull"], s.building_lod_cull) and is_equal_approx(before["trees"], s.tree_lod_scale) and before["refl"] == s.reflections_enabled and before["glow"] == s.glow_enabled
		check.call(same, "Level %d: the items read back the level's own values" % level)
	var s: GameSettings = GameSettings.new()
	s.apply_preset(GameSettings.QualityPreset.HIGH)
	check.call(not s.graphics_custom, "A ready-made level is not Custom")
	s.set_item("window", 2)
	s.set_item("fullscreen", 1)
	check.call(not s.graphics_custom, "Window size and full screen do not turn the level into Custom")
	s.set_item("shadows", 0)
	check.call(s.graphics_custom and not s.shadows_enabled, "Changing shadows turns the level into Custom and takes effect")
	s.set_item("crowd", 0)
	s.set_item("frame_limit", 2)
	s.set_item("weather", 1)
	s.set_item("textures", 0)
	check.call(GraphicsItems.crowd_scale(s.crowd_level) < 0.5 and s.frame_limit == 60 and s.weather_level == 1 and s.texture_level == 0, "New items take effect")
	var path: String = "user://test_graphics_items.json"
	check.call(s.save_to_file(path), "Custom graphics save")
	var loaded: GameSettings = GameSettings.new()
	check.call(loaded.load_from_file(path) and loaded.graphics_custom and not loaded.shadows_enabled and loaded.crowd_level == 0 and loaded.frame_limit == 60 and loaded.weather_level == 1 and loaded.texture_level == 0, "Custom graphics are remembered")
	check.call(loaded.quality_preset == GameSettings.QualityPreset.HIGH, "The level it started from is kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var old: GameSettings = GameSettings.new()
	var legacy: String = "user://test_graphics_old.json"
	var f: FileAccess = FileAccess.open(legacy, FileAccess.WRITE)
	f.store_string('{"graphics_version":2,"quality_preset":1}')
	f.close()
	check.call(old.load_from_file(legacy) and not old.graphics_custom and old.quality_preset == GameSettings.QualityPreset.MEDIUM, "An old settings file still loads as a ready-made level")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy))
	# The page: picking a level, changing an item, putting back.
	var page: GraphicsPage = GraphicsPage.new()
	var live: GameSettings = GameSettings.new()
	live.apply_preset(GameSettings.QualityPreset.MEDIUM)
	page.setup(live)
	var fired: Array[int] = [0]
	page.changed.connect(func() -> void: fired[0] += 1)
	(page.find_child("Pick_trees", true, false) as OptionButton).item_selected.emit(3)
	check.call(live.graphics_custom and is_equal_approx(live.tree_lod_scale, 1.35) and fired[0] == 1, "The page sets one item, switches to Custom and reports the change")
	(page.find_child("LevelHigh", true, false) as Button).pressed.emit()
	check.call(not live.graphics_custom and live.quality_preset == GameSettings.QualityPreset.HIGH, "Picking a level puts the whole level in")
	page._put_back()
	check.call(live.quality_preset == GameSettings.QualityPreset.MEDIUM and not live.graphics_custom, "Put back returns to how it was when the page opened")
	check.call(GraphicsItems.ITEMS.size() >= 15, "Every asked-for item is on the page")
	var all_noted: bool = true
	for def: Dictionary in GraphicsItems.ITEMS:
		if str(def["note"]).length() < 10 or int(def["cost"]) < 0:
			all_noted = false
	check.call(all_noted, "Every item has a plain sentence and a speed cost")
	page.free()
