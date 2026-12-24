class_name TestModels
extends RefCounted
## Model checks for Blender buildings (brief 42).
## Every model already on `main` must pass, and so must `home_house_in`
## from `oc/V3-811-homes`. If a good model fails, the measure is wrong.

static func run(assert_fn: Callable) -> void:
	var models: Array[String] = ModelCheck.all_models()
	assert_fn.call(models.size() > 0, "Found .glb files under assets/models/blender/")
	for path: String in models:
		ModelCheck.check_model(path, assert_fn)
