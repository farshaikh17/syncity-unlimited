class_name TestSiteKit
extends RefCounted
## Building sites and demolitions from the construction kit: the scaffolding goes up and comes down, every piece of the
## kit loads, the moving ones move, and a knocked down building leaves a short demolition behind.


static func run(assert_true: Callable) -> void:
	assert_true.call(SiteKit.available(), "the construction kit is in the game")
	for piece: String in ["ck_scaffold_bay_4m", "ck_scaffold_corner", "ck_site_fence_4m", "ck_site_office", "ck_material_piles"]:
		assert_true.call(not OwnerModels.kit_piece(piece).is_empty(), "%s loads" % piece)
	for piece: String in SiteKit.CLIPS:
		var pack: Dictionary = OwnerModels.kit_piece(piece, str(SiteKit.CLIPS[piece]))
		assert_true.call(not pack.is_empty() and not (pack["motion"] as Dictionary).is_empty(), "%s moves" % piece)

	assert_true.call(SiteKit.tiers(12.0, 0.1) == 0 and SiteKit.tiers(12.0, 0.75) == 4 and SiteKit.tiers(12.0, 1.0) == 0, "scaffolding goes up tier by tier and comes down again")
	var early: Dictionary = SiteKit.layout(Vector3.ZERO, Vector2(16, 16), 30.0, 0.05)
	assert_true.call(early.has("ck_digger_excavator") and early.has("ck_site_fence_4m") and early.has("ck_site_gate_4m") and not early.has("ck_scaffold_bay_4m"), "ground work: hoarding, a gate and a digger, no scaffolding yet")
	var frame: Dictionary = SiteKit.layout(Vector3.ZERO, Vector2(16, 16), 30.0, 0.6)
	assert_true.call(frame.has("ck_scaffold_bay_4m") and frame.has("ck_scaffold_corner") and frame.has("crane_tower_short"), "a tall building gets scaffolding and a tower crane")
	var small: Dictionary = SiteKit.layout(Vector3.ZERO, Vector2(8, 8), 6.0, 0.6)
	assert_true.call(not small.has("crane_tower_short") and not small.has("crane_mobile_city"), "a small building needs no crane")

	var kit: SiteKit = SiteKit.new()
	var sites: Array[Dictionary] = [{"centre": Vector3.ZERO, "lot": Vector2(16, 16), "height": 30.0, "progress": 0.6}]
	kit.set_sites(sites)
	assert_true.call(kit.piece_count("ck_scaffold_corner") == 4 * SiteKit.tiers(30.0, 0.6), "four corners on every tier")
	sites.clear()
	kit.set_sites(sites)
	assert_true.call(kit.piece_count("ck_scaffold_corner") == 0, "a finished site is cleared away")
	var was: float = MovingParts.speed
	MovingParts.speed = 1.0
	kit.demolish(Vector3.ZERO, Vector2(16, 16), 12.0)
	assert_true.call(kit.demolition_count() == 1, "knocking down leaves a demolition")
	kit._process(SiteKit.DEMOLITION_SECONDS + 1.0)
	assert_true.call(kit.demolition_count() == 0, "which is over after a few seconds")
	MovingParts.speed = was
	kit.free()
