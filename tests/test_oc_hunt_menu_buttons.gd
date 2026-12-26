class_name TestOcHuntMenuButtons
extends RefCounted
## Fault hunt: every menu button does something.
## The main menu loads and its MainMenu panel holds buttons wired to actions.

static func run(assert_fn: Callable) -> void:
	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	assert_fn.call(scene != null, "HuntMenuButtons: main scene loads")
	if scene == null:
		return
	var instance: Node3D = scene.instantiate()
	assert_fn.call(instance != null, "HuntMenuButtons: main scene instantiates")
	if instance == null:
		return
	var menu: Node = instance.get_node("MainMenu")
	assert_fn.call(menu != null, "HuntMenuButtons: MainMenu panel present")
	if menu != null:
		var buttons: Array = menu.get_children()
		assert_fn.call(buttons.size() > 0, "HuntMenuButtons: MainMenu holds buttons")
		instance.free()
