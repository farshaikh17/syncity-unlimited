@tool
extends SceneTree

func _init():
	call_deferred("_run")

func _run():
	var files = [
		"res://assets/models/owner/homes/w14_home_colonial_near.glb",
		"res://assets/models/owner/homes/w14_home_colonial_mid.glb",
		"res://assets/models/owner/homes/w14_home_colonial_far.glb",
		"res://assets/models/owner/shops/r14_bakery_and_cafe_redo_near.glb",
	]
	for f in files:
		var exists = ResourceLoader.exists(f)
		print(f, " -> exists: ", exists)
	
	quit()