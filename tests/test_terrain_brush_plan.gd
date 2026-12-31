extends RefCounted
## Regression checks for the immutable brush plan, independently of the UI.

static func run(check: Callable) -> void:
	var terrain: TerrainMap = TerrainMap.new(8, 8)
	var tile: Vector2i = Vector2i(3, 3)
	var tiles: Array[Vector2i] = [tile, tile, Vector2i(-1, 0)]
	var original: PackedByteArray = terrain.to_bytes()
	var quote: Dictionary = TerrainBrushPlan.make(terrain, "raise", tiles, 0.5, 8, false)
	check.call(terrain.to_bytes() == original, "Terrain preview never mutates heights")
	check.call(int(quote["cost"]) == 8, "Duplicate and outside tiles do not inflate brush cost")
	check.call(TerrainBrushPlan.apply(terrain, quote), "A fresh preview applies")
	check.call(is_equal_approx(terrain.get_corner_height(3, 3), 2.75), "Strength scales raising")
	check.call(not TerrainBrushPlan.apply(terrain, quote), "A stale preview cannot apply twice")
	check.call(TerrainBrushPlan.apply(terrain, TerrainBrushPlan.inverse(quote)), "Inverse restores a stroke")
	check.call(terrain.to_bytes() == original, "Undo restores exact original heights")
	var lower: Dictionary = TerrainBrushPlan.make(terrain, "lower", tiles, 1.0, 8, true)
	check.call(int(lower["cost"]) == 0 and TerrainBrushPlan.apply(terrain, lower), "Free god-mode lowering")
	check.call(is_equal_approx(terrain.get_corner_height(3, 3), 0.5), "Lowering reduces height")
	var locked: Callable = func(x: int, y: int) -> bool: return x == 3 and y == 3
	var protected: Dictionary = TerrainBrushPlan.make(terrain, "raise", tiles, 1.0, 8, false, locked)
	check.call(not (protected["after"] as Dictionary).has(tile), "Preview excludes protected corners")
	var all_locked: Callable = func(_x: int, _y: int) -> bool: return true
	check.call(not TerrainBrushPlan.apply(terrain, protected, all_locked), "New construction invalidates the plan atomically")
	var no_edit: Dictionary = TerrainBrushPlan.make(terrain, "raise", tiles, 1.0, 8, false, all_locked)
	check.call(int(no_edit["cost"]) == 0 and (no_edit["after"] as Dictionary).is_empty(), "Fully protected brush costs nothing")
	terrain.heights.fill(60.0)
	var river: Dictionary = TerrainBrushPlan.make(terrain, "river", tiles, 1.0, 14, false)
	check.call(TerrainBrushPlan.apply(terrain, river) and terrain.is_water_tile(3, 3), "River cuts through high hills to water level")
	var lake: Dictionary = TerrainBrushPlan.make(terrain, "lake", tiles, 1.0, 14, false)
	check.call((lake["after"] as Dictionary).is_empty() and int(lake["cost"]) == 0, "Already carved water is not charged again")
	terrain.heights.fill(2.0)
	terrain.set_corner_height(3, 3, 12.0)
	var smooth: Dictionary = TerrainBrushPlan.make(terrain, "smooth", tiles, 1.0, 4, false)
	check.call(TerrainBrushPlan.apply(terrain, smooth) and terrain.get_corner_height(3, 3) < 12.0, "Smoothing lowers a spike")
	var level: Dictionary = TerrainBrushPlan.make(terrain, "level", tiles, 1.0, 6, false)
	check.call(TerrainBrushPlan.apply(terrain, level) and is_equal_approx(terrain.tile_rise(3, 3), 0.0), "Levelling equalizes the tile corners")

	# A float32 height cannot retain arbitrary double precision. The preview's
	# exact expected result must match storage so the inverse remains valid.
	terrain.heights.fill(2.0)
	var fractional: Dictionary = TerrainBrushPlan.make(terrain, "raise", tiles, 0.37, 8, false)
	check.call(TerrainBrushPlan.apply(terrain, fractional), "Fractional brush applies")
	check.call(terrain.get_corner_height(3, 3) == float(fractional["after"][tile]), "Preview exactly matches stored float32 height")
	check.call(TerrainBrushPlan.apply(terrain, TerrainBrushPlan.inverse(fractional)) and terrain.to_bytes() == original, "Fractional brush undo restores exact terrain")
	var stale: Dictionary = TerrainBrushPlan.make(terrain, "raise", tiles, 1.0, 8, false)
	terrain.set_corner_height(3, 3, 2.000001)
	var changed: PackedByteArray = terrain.to_bytes()
	check.call(not TerrainBrushPlan.apply(terrain, stale) and terrain.to_bytes() == changed, "Even a small intervening height change rejects the entire stale quote")

	terrain.heights.fill(2.0)
	var invalid: Dictionary = TerrainBrushPlan.make(terrain, "raise", tiles, 1.0, 8, false, Callable(), NAN)
	check.call((invalid["after"] as Dictionary).is_empty() and int(invalid["cost"]) == 0, "Nonfinite brush parameters cannot produce a paid stroke")
	var bounds: Dictionary = TerrainBrushPlan.make(terrain, "raise", tiles, 1.0, 8, false, Callable(), 1.5, 4.0, 10.0, -10.0)
	check.call((bounds["after"] as Dictionary).is_empty(), "Reversed height bounds reject a stroke")
	var corrupt: Dictionary = TerrainBrushPlan.make(terrain, "raise", tiles, 1.0, 8, false)
	corrupt["after"][tile] = NAN
	check.call(not TerrainBrushPlan.apply(terrain, corrupt) and terrain.to_bytes() == original, "Nonfinite target rejects the entire stroke before mutation")

	terrain.heights.fill(120.0)
	var capped: Dictionary = TerrainBrushPlan.make(terrain, "raise", tiles, 1.0, 8, false)
	check.call(int(capped["cost"]) == 0 and not TerrainBrushPlan.apply(terrain, capped), "Raising at the height cap is free and does not mutate terrain")
	terrain.heights.fill(2.0)
	var flat: Dictionary = TerrainBrushPlan.make(terrain, "level", tiles, 1.0, 6, false)
	check.call(int(flat["cost"]) == 0 and not TerrainBrushPlan.apply(terrain, flat), "Levelling already flat terrain is free")

	terrain.heights.fill(2.0)
	var zero_strength: Dictionary = TerrainBrushPlan.make(terrain, "raise", tiles, 0.0, 8, false)
	check.call(int(zero_strength["cost"]) == 0 and not TerrainBrushPlan.apply(terrain, zero_strength) and terrain.to_bytes() == original, "Zero strength cannot charge or modify land")
	var tiny_strength: Dictionary = TerrainBrushPlan.make(terrain, "raise", tiles, 0.000000001, 8, false)
	check.call(int(tiny_strength["cost"]) == 0 and not TerrainBrushPlan.apply(terrain, tiny_strength), "Sub-storage-precision strength quotes no charge")
