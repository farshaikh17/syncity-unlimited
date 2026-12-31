extends SceneTree
## Turns the cities that tools/long_play.gd kept (KEEP_SAVES=1, user://long_play_N.city) into extra sample cities of the game.
## godot --headless --path . --script res://tools/save_grown_samples.gd
## Nothing already in the game is overwritten or removed. Money is set to a playable sum, everything else is as the play left it.

const NAMES: Array[String] = ["Kesar Nagar", "Union Harbor", "Eldermark", "Crystal Reach"]
const FILES: Array[String] = ["sample_grown_kesar_nagar.city", "sample_grown_union_harbor.city", "sample_grown_eldermark.city", "sample_grown_crystal_reach.city"]
const FUNDS: int = 2000000


func _init() -> void:
	for i: int in range(NAMES.size()):
		var src: String = "user://long_play_%d.city" % i
		var world: SimWorld = SaveLoad.load_from_file(src)
		if world == null:
			print("cannot load ", src)
			continue
		world.city_name = NAMES[i]
		world.funds = mini(world.funds, FUNDS)
		var out: String = "res://assets/showcase/" + FILES[i]
		if FileAccess.file_exists(out):
			print("exists, left alone: ", out)
			continue
		var ok: bool = SaveLoad.save_to_file(world, out, NAMES[i])
		var h: Dictionary = SaveLoad.read_header(out)
		print("%s: saved=%s name=%s pop=%d funds=%d month=%d" % [out, str(ok), str(h.get("name")), int(h.get("population", 0)), int(h.get("funds", 0)), int(h.get("month", 0))])
	quit()
