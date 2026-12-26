class_name TestLivingAnimations
extends RefCounted
## Unit tests for living city animations: citizens, roaming animals, trees, and wind turbines.


static func run(assert_fn: Callable) -> void:
	_test_animation_player_clips(assert_fn)
	_test_static_mesh_procedural_motion(assert_fn)
	_test_null_safety(assert_fn)
	_test_animal_view_motion(assert_fn)
	_test_pedestrian_view_motion(assert_fn)
	_test_tree_wind_quality_toggle(assert_fn)
	_test_wind_turbine_rotor_motion(assert_fn)


static func _test_animation_player_clips(assert_fn: Callable) -> void:
	var root: Node3D = Node3D.new()
	var ap: AnimationPlayer = AnimationPlayer.new()
	var lib: AnimationLibrary = AnimationLibrary.new()
	for clip_name: String in ["Idle", "Walk", "Run"]:
		var anim: Animation = Animation.new()
		anim.length = 1.0
		anim.loop_mode = Animation.LOOP_NONE
		lib.add_animation(StringName(clip_name), anim)
	ap.add_animation_library(&"", lib)
	root.add_child(ap)

	var state: Dictionary = LivingMotion.make_state(0.0)
	LivingMotion.update_node(root, state, 1.8, 0.1, Vector3(1.0, 0.0, 0.0))
	assert_fn.call(ap.current_animation == "Walk" and ap.is_playing(), "LivingMotion plays Walk clip when moving")
	assert_fn.call(ap.get_animation(&"Walk").loop_mode == Animation.LOOP_LINEAR, "LivingMotion enables looping on Walk clip")

	LivingMotion.update_node(root, state, 4.2, 0.1, Vector3(1.0, 0.0, 0.0))
	assert_fn.call(ap.current_animation == "Run" and ap.is_playing(), "LivingMotion switches to Run clip at high speed")

	LivingMotion.update_node(root, state, 0.0, 0.1, Vector3.ZERO)
	assert_fn.call(ap.current_animation == "Idle" and ap.is_playing(), "LivingMotion switches to Idle clip when stopped")
	root.free()


static func _test_static_mesh_procedural_motion(assert_fn: Callable) -> void:
	var mesh_node: MeshInstance3D = MeshInstance3D.new()
	mesh_node.position = Vector3(0.0, 2.0, 0.0)
	var state: Dictionary = LivingMotion.make_state(2.0, 3.4, 0.08, 0.09, false)

	var saw_bob: bool = false
	var saw_tilt: bool = false
	for _i: int in range(12):
		LivingMotion.update_node(mesh_node, state, 1.8, 0.08, Vector3(0.0, 0.0, 1.0))
		if float(state["bob"]) > 0.005:
			saw_bob = true
		if absf(float(state["roll"])) > 0.005:
			saw_tilt = true
	assert_fn.call(saw_bob and saw_tilt, "Static mesh without AnimationPlayer gets procedural bob and tilt when walking")

	for _i: int in range(20):
		LivingMotion.update_node(mesh_node, state, 0.0, 0.05, Vector3.ZERO)
	assert_fn.call(float(state["blend"]) < 0.01 and absf(mesh_node.position.y - 2.0) < 0.005 and absf(mesh_node.rotation.z) < 0.005, "Procedural motion pauses smoothly back to rest when stopped")
	mesh_node.free()


static func _test_null_safety(assert_fn: Callable) -> void:
	var state: Dictionary = LivingMotion.make_state()
	LivingMotion.update_node(null, state, 1.5, 0.1, Vector3.RIGHT)
	assert_fn.call(LivingMotion.find_animation_player(null) == null, "LivingMotion handles null node cleanly without crashing")
	var empty_node: Node3D = Node3D.new()
	assert_fn.call(LivingMotion.find_animation_player(empty_node) == null, "LivingMotion returns null cleanly when no AnimationPlayer exists")
	empty_node.free()


static func _test_animal_view_motion(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(19, 32, 32)
	world.terrain.heights.fill(2.0)
	world.services.service_buildings[1] = {
		"id": 1,
		"def_id": "park",
		"category": "park",
		"origin": Vector2i(8, 8),
		"size": Vector2i(1, 1),
	}
	var settings: GameSettings = GameSettings.new()
	settings.quality_preset = GameSettings.QualityPreset.MEDIUM
	var view: AnimalView = AnimalView.new()
	view.setup(world, settings)
	var saw_motion: bool = false
	for _step: int in range(120):
		view._process(0.1)
		for u_v: Variant in view._animals:
			var u: Dictionary = u_v as Dictionary
			var m: Dictionary = u.get("motion", {}) as Dictionary
			if float(m.get("bob", 0.0)) > 0.001 or absf(float(m.get("roll", 0.0))) > 0.001:
				saw_motion = true
				break
	assert_fn.call(view._animals.size() > 0 and saw_motion, "AnimalView animates roaming animals smoothly without AnimationPlayer")
	view.free()


static func _test_pedestrian_view_motion(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 24, 24)
	world.terrain.heights.fill(2.0)
	var view: PedestrianView = PedestrianView.new()
	view.setup(world)
	view._process(0.25)
	var t_before: float = view._walk_time
	assert_fn.call(t_before > 0.2, "PedestrianView advances walk_time while moving")
	view.set_motion_speed(0.0)
	for _i: int in range(15):
		view._process(0.05)
	assert_fn.call(is_equal_approx(view._walk_time, t_before) and view._motion_blend < 0.05, "PedestrianView pauses walk_time and settles motion_scale when stopped")
	var citizen_mesh: MeshInstance3D = MeshInstance3D.new()
	var c_state: Dictionary = LivingMotion.make_state(0.0)
	view.update_citizen_node(citizen_mesh, c_state, 1.5, 0.1, Vector3.FORWARD)
	assert_fn.call(float(c_state["blend"]) > 0.0, "PedestrianView.update_citizen_node animates static citizen meshes safely")
	citizen_mesh.free()
	view.free()


static func _test_tree_wind_quality_toggle(assert_fn: Callable) -> void:
	var nature: NatureView = NatureView.new()
	nature.set_wind_enabled(true)
	var on_strength: float = float(nature._foliage_mat.get_shader_parameter("wind_strength"))
	assert_fn.call(nature.is_wind_enabled() and on_strength > 0.05, "Tree wind sway is active when enabled (%.2f)" % on_strength)
	nature.set_wind_enabled(false)
	var off_strength: float = float(nature._foliage_mat.get_shader_parameter("wind_strength"))
	assert_fn.call(not nature.is_wind_enabled() and is_zero_approx(off_strength), "Tree wind sway disables cleanly on Low quality")

	var day_night: DayNightController = DayNightController.new()
	var bview: BuildingView = BuildingView.new()
	var applier: GraphicsApplier = GraphicsApplier.new()
	applier.setup(day_night, nature, bview)
	var low_settings: GameSettings = GameSettings.new()
	low_settings.apply_preset(GameSettings.QualityPreset.LOW)
	applier.apply(low_settings)
	assert_fn.call(not nature.is_wind_enabled(), "GraphicsApplier disables tree wind sway on Low preset")
	var med_settings: GameSettings = GameSettings.new()
	med_settings.apply_preset(GameSettings.QualityPreset.MEDIUM)
	applier.apply(med_settings)
	assert_fn.call(nature.is_wind_enabled(), "GraphicsApplier enables tree wind sway on Medium preset")
	applier.free()
	bview.free()
	day_night.free()
	nature.free()


static func _test_wind_turbine_rotor_motion(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(11, 24, 24)
	world.terrain.heights.fill(2.0)
	world.utilities.utility_buildings[1] = {
		"id": 1,
		"def_id": "wind_turbine",
		"origin": Vector2i(8, 8),
		"size": Vector2i(1, 1),
	}
	var uview: UtilityView = UtilityView.new()
	uview.setup(world)
	var rotors: Node = uview._buildings_root.get_node_or_null("TurbineRotors")
	assert_fn.call(rotors != null, "UtilityView creates TurbineRotors multimesh for wind turbines")
	uview._process(0.25)
	var t1: float = uview.get_rotor_time()
	uview._process(0.25)
	var t2: float = uview.get_rotor_time()
	var shader_t: float = float(uview._rotor_material.get_shader_parameter("spin_time"))
	assert_fn.call(t1 > 0.0 and t2 > t1 and is_equal_approx(shader_t, t2), "Wind turbine rotor spin_time advances smoothly")
	uview.free()
