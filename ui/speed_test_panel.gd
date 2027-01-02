class_name SpeedTestPanel
extends CanvasLayer
## Shows the speed test while it runs and its result afterwards, with "Use the best quality" and "Copy result".

var _test: SpeedTest
var _main: Node3D
var _panel: PanelContainer
var _title: Label
var _text: Label
var _use_btn: Button
var _copy_btn: Button
var _close_btn: Button
var _stop_btn: Button
var _details_btn: Button
var _report: String = ""
var _best: int = 0


func setup(p_main: Node3D) -> void:
	_main = p_main
	_build_ui()


func is_open() -> bool:
	return _panel != null and _panel.visible


func start() -> void:
	if _panel == null or (_test != null and _test.running):
		return
	_test = SpeedTest.new()
	add_child(_test)
	_test.progress.connect(func(t: String) -> void: _text.text = t)
	_test.finished.connect(_on_finished)
	_title.text = "Speed test"
	_text.text = "Starting. The view changes by itself for about half a minute. Please do not touch anything."
	_use_btn.visible = false
	_copy_btn.visible = false
	_close_btn.visible = false
	_details_btn.visible = false
	_stop_btn.visible = true
	_panel.visible = true
	_test.start(_main)


func show_results(results: Dictionary, best: int, gpu: String, renderer: String, window: String, buildings: int) -> void:
	_best = best
	_report = SpeedTest.report_text(gpu, renderer, window, buildings, results, best)
	_title.text = "Speed test result"
	_text.text = SpeedTest.summary_text(gpu, window, buildings, results, best)
	var current: int = int((_main.get("settings") as GameSettings).quality_preset) if _main != null and _main.get("settings") != null else best
	_use_btn.text = "Use %s quality" % SpeedTest.PRESETS[best]
	_use_btn.visible = current != best
	_copy_btn.visible = true
	_close_btn.visible = true
	_details_btn.visible = true
	_stop_btn.visible = false
	_panel.visible = true


## The "what is slow" run: switches each heavy part off in turn at Medium and shows the frames each one costs.
func start_details() -> void:
	if _panel == null or (_test != null and _test.running):
		return
	_test = SpeedTest.new()
	add_child(_test)
	_test.progress.connect(func(t: String) -> void: _text.text = t)
	_test.details_finished.connect(_on_details_finished)
	_title.text = "Speed test: what is slow"
	_text.text = "Starting. This takes about a minute and the view changes by itself. Please do not touch anything."
	for b: Button in [_use_btn, _copy_btn, _close_btn, _details_btn]:
		b.visible = false
	_stop_btn.visible = true
	_panel.visible = true
	_test.start_details(_main, 1)


func _on_details_finished(details: Dictionary) -> void:
	if _test != null:
		_test.queue_free()
		_test = null
	if details.is_empty():
		_panel.visible = false
		return
	var world: SimWorld = _main.get("sim_world") as SimWorld
	var win: Vector2i = get_window().size
	_report = SpeedTest.details_text(RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(),
			"%dx%d" % [win.x, win.y], world.buildings.size(), details)
	_title.text = "What is slow"
	_text.text = _report
	_use_btn.visible = false
	_copy_btn.visible = true
	_close_btn.visible = true
	_details_btn.visible = true
	_stop_btn.visible = false


func _on_finished(results: Dictionary, best: int) -> void:
	if _test != null:
		_test.queue_free()
		_test = null
	if results.is_empty():
		_panel.visible = false
		return
	var world: SimWorld = _main.get("sim_world") as SimWorld
	var win: Vector2i = get_window().size
	show_results(results, best, RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(),
			"%dx%d" % [win.x, win.y], world.buildings.size())


func _build_ui() -> void:
	if _panel != null:
		return
	layer = 9
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_16))
	_panel.visible = false
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SPACE_10)
	box.custom_minimum_size = Vector2(560, 0)
	_panel.add_child(box)
	_title = UiTheme.label("Speed test", UiTheme.FONT_TITLE)
	box.add_child(_title)
	_text = UiTheme.label("", UiTheme.FONT_BODY)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var mono: SystemFont = SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "monospace"])
	_text.add_theme_font_override("font", mono)
	box.add_child(_text)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.SPACE_8)
	box.add_child(row)
	_use_btn = UiTheme.button("Use the best quality", func() -> void:
		var s: GameSettings = _main.get("settings") as GameSettings
		s.apply_preset(_best as GameSettings.QualityPreset)
		s.save_to_file()
		_main.call("_apply_settings", s)
		_use_btn.visible = false
		_text.text = _text.text + "\nQuality is now %s." % SpeedTest.PRESETS[_best])
	_copy_btn = UiTheme.button("Copy result", func() -> void:
		DisplayServer.clipboard_set(_report)
		_copy_btn.text = "Copied")
	_close_btn = UiTheme.button("Close", func() -> void:
		_copy_btn.text = "Copy result"
		_panel.visible = false)
	_details_btn = UiTheme.button("Show what is slow", func() -> void: start_details())
	_details_btn.visible = false
	_stop_btn = UiTheme.button("Stop", func() -> void:
		if _test != null:
			_test.cancel())
	for b: Button in [_use_btn, _copy_btn, _details_btn, _close_btn, _stop_btn]:
		row.add_child(b)
