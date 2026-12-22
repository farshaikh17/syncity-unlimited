class_name TestGuideGlow
extends RefCounted
## The starter guide makes the build button it needs glow.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(21, 64, 64)
	var guide: GuidePanel = GuidePanel.new()
	var seen: Array[String] = []
	guide.step_changed.connect(func(c: String) -> void: seen.append(c))
	guide.setup(world, true)
	assert_fn.call(seen.size() >= 1 and seen[-1] == "roads", "Guide glow: the first step points at Roads (%s)" % str(seen))
	var hidden_guide: GuidePanel = GuidePanel.new()
	var seen2: Array[String] = []
	hidden_guide.step_changed.connect(func(c: String) -> void: seen2.append(c))
	hidden_guide.setup(world, false)
	assert_fn.call(seen2.size() >= 1 and seen2[-1] == "", "Guide glow: a hidden guide glows nothing")

	var bar: BottomToolbar = BottomToolbar.new()
	bar.set_glow("roads")
	assert_fn.call(bar.glowing_category() == "roads", "Guide glow: the toolbar remembers what to glow")
	bar.set_glow("")
	assert_fn.call(bar.glowing_category() == "", "Guide glow: it can be switched off")
	bar.free()
	guide.free()
	hidden_guide.free()
