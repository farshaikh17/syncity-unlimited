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
	# Low and Medium must render below full resolution so they stay faster than High/Very high.
	# Regressions here silently slow Low/Medium (see PR 614/615/627/631 and playtest fault S1).
	s.apply_preset(GameSettings.QualityPreset.LOW)
	check.call(is_equal_approx(float(s.get("render_scale")), 0.6), "Presets: Low render scale stays at 0.6")
	s.apply_preset(GameSettings.QualityPreset.MEDIUM)
	check.call(is_equal_approx(float(s.get("render_scale")), 0.67), "Presets: Medium render scale stays at 0.67")
	s.apply_preset(GameSettings.QualityPreset.HIGH)
	check.call(is_equal_approx(float(s.get("render_scale")), 1.0), "Presets: High render scale stays at 1.0")
	s.apply_preset(GameSettings.QualityPreset.ULTRA)
	check.call(is_equal_approx(float(s.get("render_scale")), 1.0), "Presets: Very high render scale stays at 1.0")
