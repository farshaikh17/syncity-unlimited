extends SceneTree
## Presses every enabled button on each City Hall page in a showcase city and lists the ones that change nothing:
## no command sent, no money change, no text change on the page. Run:
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --script res://tools/audit_buttons.gd

var _commands: int = 0


func _init() -> void:
	call_deferred("_go")


func _texts(n: Node, out: Array) -> void:
	if n is Label:
		out.append((n as Label).text)
	elif n is BaseButton:
		out.append("[" + str((n as Button).text if n is Button else "") + ("|off" if (n as BaseButton).disabled else "") + "]")
	for c: Node in n.get_children():
		_texts(c, out)


func _buttons(n: Node, out: Array) -> void:
	if n is Button and (n as Button).is_visible_in_tree() and not (n as Button).disabled and not (n is OptionButton):
		out.append(n)
	for c: Node in n.get_children():
		_buttons(c, out)


func _go() -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	vp.add_child(main)
	RenderingServer.render_loop_enabled = false # needs --fixed-fps only for waits; this script waits for frames and logic only
	for i: int in range(10):
		await process_frame
	main.call("bind_world", ShowcaseBuilder.build_showcase_world())
	main.set("_sim_speed", 0)
	for i: int in range(6):
		await process_frame
	(main.get_node("MainMenu") as MainMenu).close()
	var w: SimWorld = main.get("sim_world") as SimWorld
	w.command_bus.command_dispatched.connect(func(_c: Dictionary) -> void: _commands += 1)
	var panel: BudgetPanel = main.get_node("BudgetPanel") as BudgetPanel
	var dead: Array[String] = []
	var pressed: int = 0
	var only: int = int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else -1
	for tab: int in range(9):
		if only >= 0 and tab != only:
			continue
		panel.open_tab(tab)
		await process_frame
		await process_frame
		var count: int = 0
		var first: Array = []
		_buttons(panel, first)
		count = first.size()
		for i: int in range(count):
			panel.open_tab(tab)
			await process_frame
			var now: Array = []
			_buttons(panel, now)
			if i >= now.size():
				break
			var b: Button = now[i] as Button
			var label: String = b.text if b.text != "" else b.tooltip_text
			if label in ["", "x", "X"] or b.get_parent() is TabBar:
				continue
			var before: Array = []
			_texts(panel, before)
			var cmds: int = _commands
			var funds: int = w.funds
			b.pressed.emit()
			await process_frame
			await process_frame
			var after: Array = []
			_texts(panel, after)
			pressed += 1
			if _commands == cmds and w.funds == funds and before == after:
				dead.append("tab %d: '%s'" % [tab, label])
	print("AUDIT pressed %d buttons, %d changed nothing" % [pressed, dead.size()])
	for d: String in dead:
		print("AUDIT none: ", d)
	quit()
