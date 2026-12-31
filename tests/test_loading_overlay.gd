extends RefCounted
## A real stage counter remains visible in reduced motion and never reports a failed load as complete.

static func run(check: Callable) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var overlay := LoadingOverlay.new()
	tree.root.add_child(overlay)
	var old_motion: bool = UiTheme.reduce_motion
	UiTheme.set_reduce_motion(true)
	overlay.begin("Reading city", 14)
	check.call(overlay.is_loading() and overlay._cover.visible and overlay.is_processing_input(), "Loading cover stays visible and blocks input from the start")
	check.call(not overlay._progress.indeterminate and overlay._progress.visible and overlay._progress.value == 0.0, "Real progress starts at zero even in reduced motion")
	overlay.step(4, "Preparing streets")
	check.call(overlay._progress.value == 4.0 and overlay._heading.text == "Preparing streets" and overlay._phase.text == "4 of 14 steps complete", "Actual completed stage and next phase are readable")
	overlay.step(2, "Preparing streets")
	check.call(overlay._progress.value == 4.0, "Completed work cannot move backwards")
	overlay.finish(false)
	check.call(not overlay.is_loading() and not overlay._cover.visible and not overlay.is_processing_input() and overlay._progress.value == 4.0, "Failed load releases input without claiming completion")
	overlay.begin("Opening another city", 14)
	check.call(overlay._progress.value == 0.0 and overlay.is_loading(), "A later load starts at zero")
	overlay.step(13, "Finishing the city")
	overlay.finish()
	check.call(overlay._progress.value == 14.0 and not overlay._cover.visible and not overlay.is_processing_input(), "Successful load completes and releases input")
	UiTheme.set_reduce_motion(old_motion)
	overlay.free()
