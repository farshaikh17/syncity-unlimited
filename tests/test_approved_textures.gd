class_name TestApprovedTextures
extends RefCounted
## The owner's three approved textures are in the game and reach the building shaders.

const DIRS: Array[String] = ["wood_shingle_01", "timber_board_01", "planted_roof_01"]


static func run(assert_fn: Callable) -> void:
	for dir: String in DIRS:
		var tex: Texture2D = load("res://assets/textures/%s/color.png" % dir) as Texture2D
		assert_fn.call(tex != null and tex.get_width() == 1024, "%s loads at full size" % dir)
	var w: SimWorld = SimWorld.new(42)
	var view: BuildingView = BuildingView.new()
	view.setup(w)
	var mat: ShaderMaterial = view.get_facade_material()
	for name: String in ["shingle_tex", "timber_tex", "planted_tex"]:
		assert_fn.call(mat.get_shader_parameter(name) is Texture2D, "Buildings are given %s" % name)
	assert_fn.call(not view._green_roofs, "No planted roofs without the policy")
	w.policies.active.append("roof_gardens")
	view.refresh_green_roofs()
	assert_fn.call(view._green_roofs, "The Roof Gardens policy plants the roofs, even while paused")
	w.policies.active.erase("roof_gardens")
	view.refresh_green_roofs()
	assert_fn.call(not view._green_roofs, "Ending the policy takes them away")
	view.free()
