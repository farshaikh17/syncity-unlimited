class_name TestSpeedTest
extends RefCounted
## The speed test measures honestly, picks the best quality that stays smooth, and its report says what it found.


static func _rows(fps: float, low: float) -> Dictionary:
	return {"street": {"fps": fps, "low1": low}, "whole city": {"fps": fps + 5.0, "low1": low + 2.0}}


static func run(assert_fn: Callable) -> void:
	var steady: Array[float] = []
	for i: int in range(200):
		steady.append(16.0)
	var s: Dictionary = SpeedTest.summarise(steady)
	assert_fn.call(absf(float(s["fps"]) - 62.5) < 0.1 and absf(float(s["low1"]) - 62.5) < 0.1, "A steady 16 ms frame is 62.5 fps, with no slow frames")
	var hitchy: Array[float] = steady.duplicate()
	hitchy[10] = 200.0
	hitchy[11] = 200.0
	var h: Dictionary = SpeedTest.summarise(hitchy)
	assert_fn.call(float(h["low1"]) < 10.0 and float(h["fps"]) > 50.0, "Two long frames pull the 1% low down but not the average")
	assert_fn.call(float(SpeedTest.summarise([] as Array[float])["fps"]) == 0.0, "No frames is zero, not a crash")
	var fast: Dictionary = {0: _rows(120.0, 90.0), 1: _rows(90.0, 70.0), 2: _rows(61.0, 45.0), 3: _rows(33.0, 26.0)}
	assert_fn.call(SpeedTest.choose(fast) == 3, "A fast computer gets Very high")
	var mid: Dictionary = {0: _rows(70.0, 50.0), 1: _rows(44.0, 31.0), 2: _rows(18.0, 12.0), 3: _rows(8.0, 5.0)}
	assert_fn.call(SpeedTest.choose(mid) == 1, "A middling computer gets the highest quality that stays at 30 fps")
	var weak: Dictionary = {0: _rows(24.0, 15.0), 1: _rows(15.0, 9.0), 2: _rows(8.0, 4.0), 3: _rows(4.0, 2.0)}
	assert_fn.call(SpeedTest.choose(weak) == 0, "A weak computer gets Low")
	var hitch_only: Dictionary = {0: _rows(80.0, 60.0), 1: _rows(60.0, 8.0)}
	assert_fn.call(SpeedTest.choose(hitch_only) == 0, "A good average with stutter does not count as smooth")
	var text: String = SpeedTest.report_text("Intel UHD Graphics", "forward_plus", "1280x720", 1200, mid, 1)
	assert_fn.call(text.contains("Intel UHD Graphics") and text.contains("Medium") and text.contains("Best choice: Medium"), "The report names the graphics chip and the best choice")
	assert_fn.call(SpeedTest.report_text("x", "y", "z", 1, weak, 0).contains("below 30 fps"), "A weak result says the city is heavy for this computer")

	var brief: String = SpeedTest.summary_text("Intel UHD Graphics", "1280x720", 1200, mid, 1)
	assert_fn.call(brief.begins_with("Recommended: Medium") and brief.split("\n").size() <= 9, "The short result names the recommended quality first and fits in a few lines")
	assert_fn.call(SpeedTest.summary_text("x", "z", 1, weak, 0).contains("heavy for this computer"), "The short result of a weak computer says the city is heavy")

	var details_script: GDScript = load("res://tools/perf_details.gd") as GDScript
	var empty: SimWorld = details_script.call("benchmark_world", PackedStringArray(["empty", "1"])) as SimWorld
	assert_fn.call(empty != null and empty.width == 128 and empty.height == 128 and empty.buildings.is_empty(), "Details: fixed-size empty-map fixture contains no buildings")
	_details(assert_fn)


static func _details(assert_fn: Callable) -> void:
	assert_fn.call(PerfSwitches.ids().size() == PerfSwitches.SWITCHES.size() and PerfSwitches.ids().has("trees") and PerfSwitches.ids().has("ground"), "Details: every heavy part has a switch")
	assert_fn.call(PerfSwitches.label_of("ssr").contains("reflections") and PerfSwitches.label_of("nope") == "nope", "Details: parts have readable names")
	var row_on: Dictionary = {"fps": 20.0, "low1": 15.0, "draws": 900, "triangles": 600000}
	var view: Dictionary = {"base": row_on, "off": {
		"trees": {"fps": 26.0, "low1": 20.0, "draws": 700, "triangles": 400000},
		"fog": {"fps": 20.5, "low1": 15.0, "draws": 900, "triangles": 600000}}}
	var details: Dictionary = {"quality": 1, "views": {"street": view, "neighbourhood": view}}
	var text: String = SpeedTest.details_text("Test chip", "forward_plus", "1920x1009", 500, details)
	assert_fn.call(text.contains("Medium quality") and text.contains("Test chip") and text.contains("+6.0"), "Details: the report shows the frames gained")
	assert_fn.call(text.find("trees") < text.find("fog"), "Details: the biggest cost comes first")
	assert_fn.call(text.contains("200000"), "Details: it shows the triangles a part costs")
