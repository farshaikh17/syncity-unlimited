extends SceneTree

var tests: int = 0
var failed: int = 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	tests += 1
	if not ok:
		failed += 1
	print("PASS " if ok else "FAIL ", message)

func run() -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1366, 768)
	root.add_child(vp)
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	vp.add_child(scene)
	for i: int in range(5):
		await process_frame
	var w: SimWorld = SimWorld.new(5, 64, 64)
	w.terrain.heights.fill(2.0)
	w.milestones.unlock_all()
	w.funds = 5000000
	w.command_bus.place_road(Vector2i(8,10),Vector2i(40,10),"road")
	w.command_bus.place_bus_stop(Vector2i(10,10))
	w.command_bus.place_bus_stop(Vector2i(30,10))
	scene.call("bind_world", w)
	scene.set("_sim_speed",0)
	(scene.get_node("MainMenu") as MainMenu).close()
	var toolbar: BottomToolbar = scene.get_node("BottomToolbar")
	var panel: TransitPanel = scene.get_node("TransitPanel")
	var info: BuildingInfoPanel = scene.get_node("BuildingInfoPanel")
	var ctl: ToolController = scene.get("tool_controller")
	for size_: Vector2i in [Vector2i(1366,768),Vector2i(1920,1080)]:
		vp.size = size_
		toolbar.open_category("transit")
		if not panel.is_open():
			panel.toggle_visible()
		for i: int in range(9):
			await process_frame
		var bounds: Rect2 = panel.get_window_control().get_global_rect()
		check(bounds.end.y <= toolbar.menu_top()+1.0, "Transport window above opened menu at %s: %s <= %s" % [size_, bounds.end.y, toolbar.menu_top()])
		var adviser: AdvisorPanel = scene.get_node("AdvisorPanel") as AdvisorPanel
		check(not adviser._chip.get_global_rect().intersects(bounds), "Adviser entry stays beside transport report at %s" % size_)
		var fare_row: Control = panel._list.get_node_or_null("Tickets_bus") as Control
		check(fare_row != null and fare_row.get_global_rect().end.x <= panel._scroll.get_global_rect().end.x + 1.0, "Ticket controls fit report width at %s" % size_)
		panel.close()
		toolbar.open_category("select")
		ctl.tile_clicked.emit(Vector2i(10,10))
		await process_frame
		check(info._stop_label.visible and info._stop_label.text.contains("Capacity:"), "Stop click shows its actual report at %s" % size_)
		check(info._road_actions.visible, "Stop click keeps the road actions")
		info._hide()
		toolbar.open_category("roads")
		for i: int in range(5):
			await process_frame
		var options: RoadOptions = toolbar._road_options
		check(options._bridge_choice.item_count == 12 and options._bridge_row.visible, "All bridge types shown before drawing")
		check(options.get_global_rect().end.x <= size_.x+1.0,"Road options fit width at %s" % size_)
	print("TOTAL ",tests," FAILED ",failed)
	quit(1 if failed else 0)
