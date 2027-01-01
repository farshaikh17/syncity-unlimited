extends SceneTree
## A new player, with real mouse input: from the region map, "New City", "Start Building", then the side rail (Roads, Zones,
## Utilities, Services, Parks, Transport), cards picked by their label, drags on the land, save, quit to the map, load.
## Prints every step with [NP]; pictures in the folder. Run under a display:
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 --script res://tools/new_player.gd -- /tmp/np

var _main: Node
var _out: String = "/tmp/np"
var _world: SimWorld
var _cam: CameraRig


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	call_deferred("_run")


func _wait(n: int) -> void:
	for i: int in range(n):
		await process_frame


func _say(text: String) -> void:
	print("[NP] ", text)


func _shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true # needs --fixed-fps if waits are counted in frames; remove when the game gets GPU particles
	await _wait(10)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	_say("shot " + name)


func _texts(node: Node) -> String:
	var out: String = ""
	if node is Button:
		out += (node as Button).text + "|"
	if node is Label:
		out += (node as Label).text + "|"
	for c: Node in node.get_children():
		out += _texts(c)
	return out


func _visible_chain(node: Node) -> bool:
	var n: Node = node
	while n != null:
		if n is CanvasItem and not (n as CanvasItem).visible:
			return false
		if n is CanvasLayer and not (n as CanvasLayer).visible:
			return false
		n = n.get_parent()
	return true


func _find_button(node: Node, label: String, out: Array[Button]) -> void:
	if node is Button and _visible_chain(node) and not (node as Button).disabled:
		var b: Button = node as Button
		if b.text == label or (label in _texts(b).split("|") and b.get_child_count() > 0):
			out.append(b)
	for c: Node in node.get_children():
		_find_button(c, label, out)


func _click_at(p: Vector2) -> void:
	var mv: InputEventMouseMotion = InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	root.push_input(mv)
	await _wait(2)
	for pressed: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = p
		ev.global_position = p
		root.push_input(ev)
		await _wait(2)


func _click_button(label: String) -> bool:
	var found: Array[Button] = []
	_find_button(_main, label, found)
	if found.is_empty():
		_say("NO BUTTON '%s' visible" % label)
		return false
	var r: Rect2 = found[0].get_global_rect()
	_say("button '%s' at %s (%d candidates, class %s, path %s)" % [label, str(r), found.size(), found[0].get_class(), str(found[0].get_path())])
	await _click_at(r.get_center())
	await _wait(3)
	_say("clicked '%s'" % label)
	return true


func _screen_of(tile: Vector2i) -> Vector2:
	return _cam.camera.unproject_position(_world.terrain.tile_to_world(tile.x, tile.y))


func _drag(a: Vector2i, b: Vector2i) -> void:
	var pa: Vector2 = _screen_of(a)
	var pb: Vector2 = _screen_of(b)
	var mv: InputEventMouseMotion = InputEventMouseMotion.new()
	mv.position = pa
	mv.global_position = pa
	root.push_input(mv)
	await _wait(2)
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pa
	down.global_position = pa
	root.push_input(down)
	await _wait(2)
	for i: int in range(1, 9):
		var q: Vector2 = pa.lerp(pb, float(i) / 8.0)
		var m2: InputEventMouseMotion = InputEventMouseMotion.new()
		m2.position = q
		m2.global_position = q
		m2.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(m2)
		await _wait(1)
	var up: InputEventMouseButton = InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pb
	up.global_position = pb
	root.push_input(up)
	await _wait(3)


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _wait(5)
	await _shot("01-region")
	await _click_button("New City")
	await _wait(5)
	await _shot("02-new-city-page")
	await _click_button("Start Building")
	await _wait(10)
	_world = _main.get("sim_world") as SimWorld
	_cam = _main.get_node("CameraRig") as CameraRig
	_say("city open: %s funds %d" % [_world.city_name if _world != null else "NONE", _world.funds if _world != null else -1])
	if _world == null:
		quit(1)
		return
	_main.set("_sim_speed", 1)
	await _shot("03-first-view")
	# Find the strip beside the starting highway, as a person would look for open land.
	var from: Vector2i = Vector2i(-1, -1)
	var dir: Vector2i = Vector2i.ZERO
	var best: float = INF
	var middle: Vector2 = Vector2(_world.width, _world.height) * 0.5
	for t_v: Variant in _world.road_graph.extras.historic.keys():
		var t: Vector2i = t_v
		if _world.transit.is_historic_rail(t):
			continue
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if _world.road_graph.extras.historic.has(t + d):
				continue
			var clear: bool = true
			for i: int in range(1, 17):
				for s: int in range(-3, 4):
					var q: Vector2i = t + d * i + Vector2i(d.y, d.x) * s
					if not _world.terrain.in_tile_bounds(q.x, q.y) or _world.terrain.is_water_tile(q.x, q.y) or (i > 1 and _world.road_graph.has_road(q)) or (q != t and _world.transit.is_historic_rail(q)):
						clear = false
						break
				if not clear:
					break
			if clear and Vector2(t).distance_to(middle) < best:
				best = Vector2(t).distance_to(middle)
				from = t
				dir = d
	_say("street start %s dir %s" % [str(from), str(dir)])
	var side: Vector2i = Vector2i(absi(dir.y), absi(dir.x))
	var ts: float = _world.terrain.tile_size
	var centre: Vector2i = from + dir * 10
	_cam.look_at_point(_world.terrain.tile_to_world(centre.x, centre.y), 150.0)
	await _wait(15)
	await _click_button("Roads")
	var tb: BottomToolbar = _main.get_node("BottomToolbar") as BottomToolbar
	_say("after clicking Roads: open category '%s', tray open %s, tool mode %s" % [tb.get_open_category(), str(tb.is_tray_open()), str(_main.get_node("ToolController").tool_state.mode)])
	if not tb.is_tray_open():
		_say("FINDING: clicking Roads on the rail did not open the build drawer")
	await _wait(10)
	_say("10 frames later: open category '%s', tray open %s" % [tb.get_open_category(), str(tb.is_tray_open())])
	await _shot("04-roads-open")
	var before: int = _world.road_graph.road_tiles.size()
	await _drag(from + dir * 1, from + dir * 16)
	_say("road tiles built by dragging: %d (error: %s)" % [_world.road_graph.road_tiles.size() - before, _world.last_action_error])
	await _shot("05-first-road")
	await _click_button("Zones")
	await _shot("06-zones-open")
	var z_before: int = _world.zoning.size() if "zoning" in _world else -1
	await _drag(from + dir * 3 + side * 2, from + dir * 12 + side * 3)
	await _drag(from + dir * 3 - side * 2, from + dir * 12 - side * 3)
	_say("zones after drags (error: %s) funds %d" % [_world.last_action_error, _world.funds])
	await _shot("07-zoned")
	await _click_button("Utilities")
	await _shot("08-utilities-open")
	_say("done part 1; pop %d funds %d" % [_world.demand_model.pop_total, _world.funds])
	quit()
