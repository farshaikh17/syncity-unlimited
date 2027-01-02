class_name TestSpeedGuard
extends RefCounted
## Speed guard (docs/SPEED.md). It needs no graphics chip: it holds the limits the game's drawing cost is built from, so that a later
## change cannot quietly raise them. Real draw-call and triangle counts are checked with tools/speed_guard.gd on a drawing computer.

const MAX_MID_TRI_BUDGET: int = 350000 ## triangles of middle-distance building models drawn at once, at full quality
const MAX_NEAR_TRI_BUDGET: int = 32000
const MAX_DETAIL_MODELS: int = 200 ## detailed models held at once
const MAX_NEAR_MODEL_TRIANGLES: int = 60000
const MAX_FAR_MODEL_TRIANGLES: int = 2000
const MAX_BUILDING_TRIANGLES_ANY_PRESET: int = 700000


static func run(assert_fn: Callable) -> void:
	var data: Dictionary = OwnerBuildingTable.data()
	var lod: Dictionary = data.get("lod", {}) as Dictionary
	var cat: Dictionary = data.get("catalogue", {}) as Dictionary
	assert_fn.call(int(lod.get("mid_tri_budget", 0)) <= MAX_MID_TRI_BUDGET, "Speed guard: middle-distance building triangle budget is at most %d" % MAX_MID_TRI_BUDGET)
	assert_fn.call(int(lod.get("near_tri_budget", 0)) <= MAX_NEAR_TRI_BUDGET, "Speed guard: close building triangle budget is at most %d" % MAX_NEAR_TRI_BUDGET)
	assert_fn.call(int(cat.get("max_detail_models", 0)) <= MAX_DETAIL_MODELS, "Speed guard: at most %d detailed models are held at once" % MAX_DETAIL_MODELS)
	assert_fn.call(int(cat.get("max_near_triangles", 0)) <= MAX_NEAR_MODEL_TRIANGLES, "Speed guard: one close model has at most %d triangles" % MAX_NEAR_MODEL_TRIANGLES)
	assert_fn.call(int(cat.get("max_far_triangles", 0)) <= MAX_FAR_MODEL_TRIANGLES, "Speed guard: one far copy has at most %d triangles" % MAX_FAR_MODEL_TRIANGLES)
	# The detail budget a preset really gets is the data value times the preset's factor (BuildingView); no preset may exceed the limit.
	for p: int in range(4):
		var s: GameSettings = GameSettings.new()
		s.apply_preset(p as GameSettings.QualityPreset)
		var factor: float = clampf(s.building_lod_full / 260.0, 0.55, 1.6)
		var total: float = (float(lod.get("mid_tri_budget", 0)) + float(lod.get("near_tri_budget", 0))) * factor
		assert_fn.call(total <= float(MAX_BUILDING_TRIANGLES_ANY_PRESET), "Speed guard: preset %d draws at most %d triangles of building models (%d)" % [p, MAX_BUILDING_TRIANGLES_ANY_PRESET, int(total)])
