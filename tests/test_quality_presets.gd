class_name TestQualityPresets
extends RefCounted
## V3-102: the four graphics settings are named Low to Very high, and each one really changes something.


static func run(check: Callable) -> void:
	check.call(SpeedTest.PRESETS == (["Low", "Medium", "High", "Very high"] as Array[String]), "Presets: named Low to Very high")
	var keys: Array[String] = ["render_scale", "msaa_mode", "tree_lod_scale", "building_lod_full", "building_lod_cull", "shadow_map_size", "shadow_filter",
			"shadow_distance_scale", "shadow_splits", "ssao_enabled", "ssao_half_res", "shadows_enabled", "reflections_enabled", "glow_enabled"]
	var s: GameSettings = GameSettings.new()
	var last: Array = []
	for preset: int in range(4):
		s.apply_preset(preset as GameSettings.QualityPreset)
		var now: Array = keys.map(func(k: String) -> Variant: return s.get(k))
		check.call(now != last and int(s.quality_preset) == preset, "Presets: %s applies" % SpeedTest.PRESETS[preset])
		last = now
