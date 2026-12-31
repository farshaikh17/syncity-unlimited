class_name TestScreenSounds
extends RefCounted
## The street sounds follow what is on screen: cars on roads, scaffolding, parks and working buildings.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(42)
	var at: Vector2i = w.terrain.find_start_tile()
	w.funds = 1000000
	var none: Array[Vector2i] = []
	for dy: int in range(6):
		for dx: int in range(6):
			w.buildings[1000 + dy * 6 + dx] = {"origin": at + Vector2i(dx, dy), "zone_cat": int(Zones.Category.INDUSTRIAL)}

	var still: Dictionary = Ambience.compute_weights(w, at, 60.0, false, 1.0, none)
	assert_fn.call(float(still["traffic"]) == 0.0, "Buildings with no cars on any road make no traffic noise")
	assert_fn.call(float(still["construction"]) == 0.0, "Without scaffolding there is no hammering")

	w.road_graph.edges.clear()
	w.road_graph.edges.append({"tiles": [at, at + Vector2i(5, 0), at + Vector2i(10, 0)] as Array[Vector2i]})
	w.traffic.edge_volumes = {0: 10000.0}
	var rush: Dictionary = Ambience.compute_weights(w, at, 60.0, false, 1.0, none)
	var late: Dictionary = Ambience.compute_weights(w, at, 60.0, true, TrafficClock.NIGHT, none)
	assert_fn.call(float(rush["traffic"]) > 0.5, "A busy road in view is heard")
	assert_fn.call(float(late["traffic"]) < float(rush["traffic"]) * 0.4, "Traffic is quieter when fewer cars are out")
	var away: Dictionary = Ambience.compute_weights(w, at + Vector2i(150, 150), 60.0, false, 1.0, none)
	assert_fn.call(float(away["traffic"]) == 0.0, "A busy road out of view is not heard")

	var sites: Array[Vector2i] = [at, at + Vector2i(2, 2)]
	assert_fn.call(float(Ambience.compute_weights(w, at, 60.0, false, 1.0, sites)["construction"]) > 0.3, "Building sites in view are heard")
	assert_fn.call(float(Ambience.compute_weights(w, at, 60.0, true, 1.0, sites)["construction"]) < 0.2, "Builders are much quieter at night")

	for id: int in w.buildings:
		w.buildings[id]["abandoned"] = true
	assert_fn.call(float(Ambience.compute_weights(w, at, 60.0, false)["industry"]) == 0.0, "Abandoned factories are silent")
	for id: int in w.buildings:
		w.buildings[id]["abandoned"] = false
	assert_fn.call(float(still["industry"]) > 0.5, "Working factories are heard")

	w.services.service_buildings[1] = {"category": "park", "radius_tiles": 16, "size": Vector2i(4, 4), "origin": at}
	var park: Dictionary = Ambience.compute_weights(w, at, 60.0, false)
	assert_fn.call(float(park["birds"]) > float(still["birds"]) + 0.4, "Birds sing in a park among the buildings")

	var stream: AudioStreamWAV = SoundBank.make_layer("construction")
	assert_fn.call(SoundBank.LAYERS.has("construction") and stream.data.size() > 100000, "There is a building-site sound")
	assert_fn.call(Ambience.LAYER_DB.size() == SoundBank.LAYERS.size(), "Every sound has a loudness")
