extends SceneTree
## Throws random mouse moves, clicks, drags, wheel turns and key presses at the running game, in a sample city, and lists
## script errors. Seeded, so a failure can be repeated. Run (needs a display, rendering is switched off while waiting):
## xvfb-run -a godot --path . --fixed-fps 60 --script res://tools/random_input.gd -- <seed> <events>
## Read the log for SCRIPT ERROR; "[RANDOM]" lines say what was being sent around it.

const KEYS: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E, KEY_R, KEY_F, KEY_SPACE, KEY_ESCAPE, KEY_TAB, KEY_DELETE, KEY_Z, KEY_Y, KEY_1, KEY_2, KEY_3, KEY_4, KEY_PLUS, KEY_MINUS, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN, KEY_SHIFT, KEY_CTRL, KEY_H, KEY_C, KEY_B, KEY_T, KEY_M, KEY_G, KEY_V, KEY_N]
## Keys that quit or reload are left out on purpose: F5 to F12.

var _vp: SubViewport
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var seed_value: int = int(args[0]) if args.size() > 0 else 1
	var events: int = int(args[1]) if args.size() > 1 else 1500
	_rng.seed = seed_value
	_vp = SubViewport.new()
	_vp.size = Vector2i(1280, 720)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	_vp.add_child(main)
	for i: int in range(10):
		await process_frame
	main.call("bind_world", ShowcaseBuilder.build_showcase_world())
	main.set("_sim_speed", 1)
	for i: int in range(6):
		await process_frame
	(main.get_node("MainMenu") as MainMenu).close()
	print("[RANDOM] seed %d, %d events" % [seed_value, events])
	var held: bool = false
	for n: int in range(events):
		var pos: Vector2 = Vector2(_rng.randf() * 1280.0, _rng.randf() * 720.0)
		var roll: float = _rng.randf()
		if n % 200 == 0:
			print("[RANDOM] event ", n)
		if roll < 0.35:
			var m: InputEventMouseMotion = InputEventMouseMotion.new()
			m.position = pos
			m.global_position = pos
			m.relative = Vector2(_rng.randf_range(-40.0, 40.0), _rng.randf_range(-40.0, 40.0))
			m.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
			_vp.push_input(m)
		elif roll < 0.60:
			var b: InputEventMouseButton = InputEventMouseButton.new()
			b.position = pos
			b.global_position = pos
			b.button_index = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE][_rng.randi() % 4]
			b.pressed = _rng.randf() < 0.5
			if b.button_index == MOUSE_BUTTON_LEFT:
				held = b.pressed
			_vp.push_input(b)
		elif roll < 0.72:
			var w: InputEventMouseButton = InputEventMouseButton.new()
			w.position = pos
			w.global_position = pos
			w.button_index = MOUSE_BUTTON_WHEEL_UP if _rng.randf() < 0.5 else MOUSE_BUTTON_WHEEL_DOWN
			w.pressed = true
			_vp.push_input(w)
		else:
			var k: InputEventKey = InputEventKey.new()
			k.keycode = KEYS[_rng.randi() % KEYS.size()]
			k.physical_keycode = k.keycode
			k.pressed = _rng.randf() < 0.6
			k.shift_pressed = _rng.randf() < 0.1
			k.ctrl_pressed = _rng.randf() < 0.1
			_vp.push_input(k)
		if n % 3 == 0:
			await process_frame
	# Let go of everything and let the game settle.
	for key: Key in KEYS:
		var up: InputEventKey = InputEventKey.new()
		up.keycode = key
		up.physical_keycode = key
		up.pressed = false
		_vp.push_input(up)
	for i: int in range(30):
		await process_frame
	print("[RANDOM] finished")
	quit()
