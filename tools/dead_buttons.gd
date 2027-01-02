extends SceneTree
## Lists buttons that would do nothing when pressed: enabled buttons with no connection on pressed, toggled, button_down or
## button_up, and no button group. Walks the whole game tree at several states (new city, each window opened).
## Run: godot --headless --path . --script res://tools/dead_buttons.gd
## Lines starting "[DEAD]" name the button, its path and whether it is showing.

var _main: Node
var _seen: Dictionary = {}
var _dead: int = 0
var _total: int = 0


func _init() -> void:
	call_deferred("_run")


func _wait(n: int) -> void:
	for i: int in range(n):
		await process_frame


func _showing(node: Node) -> bool:
	var n: Node = node
	while n != null:
		if n is CanvasItem and not (n as CanvasItem).visible:
			return false
		if n is CanvasLayer and not (n as CanvasLayer).visible:
			return false
		n = n.get_parent()
	return true


func _scan(label: String) -> void:
	for b: Node in _main.find_children("*", "BaseButton", true, false):
		var btn: BaseButton = b as BaseButton
		if btn is MenuButton or btn is OptionButton or btn is ColorPickerButton or btn is LinkButton and false:
			continue
		if btn.button_group != null:
			continue
		_total += 1
		var key: String = str(btn.get_path())
		if _seen.has(key):
			continue
		var connected: bool = false
		for sig: String in ["pressed", "toggled", "button_down", "button_up"]:
			if not btn.get_signal_connection_list(sig).is_empty():
				connected = true
		if connected:
			continue
		var shown: bool = _showing(btn)
		var text: String = btn.tooltip_text.get_slice("\n", 0)
		if btn is Button:
			text = (btn as Button).text if not (btn as Button).text.is_empty() else text
		_seen[key] = true
		_dead += 1
		print("[DEAD] (%s) '%s' %s disabled=%s showing=%s" % [label, text, key, btn.disabled, shown])


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _wait(5)
	await _scan("start")
	var menu: MainMenu = _main.get("main_menu") as MainMenu
	for b: Node in menu.find_children("*", "Button", true, false):
		if (b as Button).text == "New City":
			(b as Button).pressed.emit()
	await _wait(5)
	await _scan("new city page")
	for b: Node in menu.find_children("*", "Button", true, false):
		if (b as Button).text == "Start Building":
			(b as Button).pressed.emit()
	await _wait(25)
	await _scan("city")
	var top: Node = _main.get_node("TopBar")
	for text: String in ["City Hall", "Graphs", "World", "Menu", "Settings"]:
		for b: Node in top.find_children("*", "BaseButton", true, false):
			var hit: bool = b is Button and (b as Button).text == text
			for l: Node in b.find_children("*", "Label", true, false):
				hit = hit or (l as Label).text == text
			if hit:
				(b as BaseButton).pressed.emit()
				break
		await _wait(8)
		await _scan(text)
		for n: int in range(2):
			var e: InputEventKey = InputEventKey.new()
			e.keycode = KEY_ESCAPE
			e.physical_keycode = KEY_ESCAPE
			e.pressed = true
			root.push_input(e)
			await _wait(3)
	for panel_name: String in ["BudgetPanel", "TransitPanel", "DemandPanel", "GraphPanel", "AdvisorPanel", "TrafficPanel"]:
		var panel: Node = _main.get_node_or_null(panel_name)
		if panel == null:
			continue
		if panel.has_method("toggle_visible"):
			panel.call("toggle_visible")
		await _wait(5)
		await _scan(panel_name)
	print("[DEAD] total ", _dead, " of ", _total, " scans")
	quit()
