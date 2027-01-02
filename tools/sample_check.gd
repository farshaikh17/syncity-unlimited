extends SceneTree
## Opens every sample city the way the New City screen does (through the game's own loader), plays 12 months, and reports
## people, money and errors. Run: godot --headless --path . --script res://tools/sample_check.gd
var _main: Node

func _init() -> void:
	call_deferred("_run")

func _w(n: int) -> void:
	for i: int in range(n):
		await process_frame

func _run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _w(5)
	for label: String in SaveFiles.SAMPLE_CITIES:
		var old: Object = _main.get("sim_world")
		_main.call("_load_city", str(SaveFiles.SAMPLE_CITIES[label]))
		var waited: int = 0
		while _main.get("sim_world") == old and waited < 1500:
			await process_frame
			waited += 1
		await _w(10)
		var w: SimWorld = _main.get("sim_world") as SimWorld
		if w == old or w == null:
			print("[SC] %s: DID NOT OPEN after %d frames" % [label, waited])
			continue
		var pop0: int = w.demand_model.pop_total
		var funds0: int = w.funds
		for m: int in range(12):
			w.tick(30)
			await process_frame
		print("[SC] %s: opened in %d frames, %s; people %d -> %d, money %d -> %d, net/month %d, buildings %d" % [label, waited, w.city_name, pop0, w.demand_model.pop_total, funds0, w.funds, int(w.budget.last_net), w.buildings.size()])
	quit()
