extends SceneTree
## Minimal headless test runner for Syncity Unlimited.
## Run with: godot --headless --path . --script res://tests/test_runner.gd

var _failures: int = 0


func _init() -> void:
	print("Running Syncity Unlimited tests...")
	_test_project_settings()
	_test_main_scene_loads_and_instantiates()
	TestGridLayer.run(_assert_true)
	TestSimWorld.run(_assert_true)
	TestTerrain.run(_assert_true)
	TestTilePicking.run(_assert_true)
	TestRoadGraph.run(_assert_true)
	TestZoning.run(_assert_true)
	TestBuildings.run(_assert_true)
	TestDemandGrowth.run(_assert_true)
	TestUtilities.run(_assert_true)
	TestBudget.run(_assert_true)
	TestCityLayers.run(_assert_true)
	TestServices.run(_assert_true)
	TestTraffic.run(_assert_true)
	TestCarSampler.run(_assert_true)
	TestInfoViews.run(_assert_true)
	TestBuildingInspection.run(_assert_true)
	TestMilestones.run(_assert_true)
	TestSaveLoad.run(_assert_true)
	TestDayNight.run(_assert_true)
	TestSettingsMenu.run(_assert_true)
	TestPerformance.run(_assert_true)
	TestArtAssets.run(_assert_true)
	TestAbandonmentRecovery.run(_assert_true)
	TestNewPlayerClarity.run(_assert_true)
	TestPlayScreens.run(_assert_true)
	TestFrontageFill.run(_assert_true)
	TestPhase1Life.run(_assert_true)
	TestSpeedFeatures.run(_assert_true)
	TestCityDepth.run(_assert_true)
	TestRoadShapes.run(_assert_true)
	TestTransit.run(_assert_true)

	if _failures > 0:
		printerr("FAILED: %d test(s) failed." % _failures)
		quit(1)
	else:
		print("PASSED: All tests passed.")
		quit(0)


func _assert_true(condition: bool, message: String) -> void:
	if not condition:
		printerr("  [FAIL] " + message)
		_failures += 1
	else:
		print("  [PASS] " + message)


func _test_project_settings() -> void:
	var app_name: String = ProjectSettings.get_setting("application/config/name", "")
	_assert_true(app_name == "Syncity Unlimited", "Project name is 'Syncity Unlimited'")
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	_assert_true(main_scene == "res://scenes/main.tscn", "Main scene is 'res://scenes/main.tscn'")


func _test_main_scene_loads_and_instantiates() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	_assert_true(scene != null, "Main scene loads as PackedScene")
	if scene != null:
		var instance := scene.instantiate()
		_assert_true(instance != null, "Main scene instantiates")
		if instance != null:
			_assert_true(instance is Node3D, "Main scene root is Node3D")
			_assert_true(instance.has_node("CameraRig"), "Main scene contains CameraRig")
			_assert_true(instance.has_node("MapView"), "Main scene contains MapView")
			instance.free()
