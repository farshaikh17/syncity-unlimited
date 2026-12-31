class_name Ambience
extends Node
## Street sounds that follow what the camera is looking at: traffic over busy roads, hammering over building
## sites, birds in parks and over quiet land, waves near water, insects at night and wind when you fly high.

const UPDATE_SECONDS: float = 0.8
## Loudness of each layer when its weight is 1, in decibels.
const LAYER_DB: Dictionary = {
	"wind": -9.0, "traffic": -8.0, "industry": -10.0, "crowd": -11.0, "construction": -11.0,
	"water": -9.0, "birds": -9.0, "insects": -13.0,
}

var world: SimWorld
var camera_rig: CameraRig
var day_night: DayNightController
var building_view: BuildingView
var bank: SoundBank
var weights: Dictionary = {}

var _players: Dictionary = {}
var _fade: Dictionary = {}
var _timer: float = 0.0


func setup(p_world: SimWorld, p_camera: CameraRig, p_day_night: DayNightController, p_bank: SoundBank, p_building_view: BuildingView = null) -> void:
	world = p_world
	camera_rig = p_camera
	day_night = p_day_night
	bank = p_bank
	building_view = p_building_view
	_timer = UPDATE_SECONDS


func set_world(p_world: SimWorld) -> void:
	world = p_world


func _process(delta: float) -> void:
	if bank == null or world == null:
		return
	_timer += delta
	if _timer >= UPDATE_SECONDS:
		_timer = 0.0
		_start_ready_layers()
		var height: float = camera_rig.camera.global_position.y if camera_rig != null and camera_rig.camera != null else 200.0
		var focus: Vector3 = camera_rig.global_position if camera_rig != null else Vector3.ZERO
		var busy: float = TrafficClock.share(day_night.time_of_day) if day_night != null else 1.0
		var sites: Array[Vector2i] = building_view.construction_origins() if building_view != null else [] as Array[Vector2i]
		weights = compute_weights(world, world.terrain.world_to_tile(focus), height, day_night.is_night() if day_night != null else false, busy, sites)
	var k: float = 1.0 - exp(-1.6 * delta)
	for layer: String in _players:
		var target: float = float(weights.get(layer, 0.0))
		var cur: float = float(_fade.get(layer, 0.0))
		cur += (target - cur) * k
		_fade[layer] = cur
		var p: AudioStreamPlayer = _players[layer] as AudioStreamPlayer
		p.volume_db = AudioMixer.slider_to_db(cur) + float(LAYER_DB[layer])
		if cur < 0.004 and p.playing:
			p.stop()
		elif cur >= 0.004 and not p.playing:
			p.play(randf() * 4.0)


func _start_ready_layers() -> void:
	for layer: String in SoundBank.LAYERS:
		if not _players.has(layer) and bank.layer_ready(layer):
			var p: AudioStreamPlayer = AudioStreamPlayer.new()
			p.stream = bank.get_layer(layer)
			p.bus = AudioMixer.AMBIENCE
			p.volume_db = -80.0
			add_child(p)
			_players[layer] = p
			_fade[layer] = 0.0


static func saturate(x: float, k: float) -> float:
	return 1.0 - exp(-maxf(x, 0.0) / k)


## Vehicle journeys times road tiles in view at which traffic is at about two thirds of full loudness.
const BUSY_ROAD_LOAD: float = 12000.0
## Ground covered by parks in view, in tiles, at which the parks' birdsong is at about two thirds.
const PARK_TILES: float = 6.0

## How loud each layer should be (0 to 1) for what is around the point the camera looks at.
## `busy` is the share of the day's cars out at this hour, `sites` the buildings that show scaffolding.
static func compute_weights(w: SimWorld, focus_tile: Vector2i, height: float, night: bool, busy: float = 1.0, sites: Array[Vector2i] = []) -> Dictionary:
	var radius: int = clampi(int(height * 0.14), 10, 48)
	var res: int = 0
	var com: int = 0
	var ind: int = 0
	for b_v: Variant in w.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var o: Vector2i = b["origin"] as Vector2i
		if not _in_view(o, focus_tile, radius) or b.get("abandoned", false):
			continue
		match int(b.get("zone_cat", 0)):
			Zones.Category.RESIDENTIAL: res += 1
			Zones.Category.COMMERCIAL: com += 1
			Zones.Category.INDUSTRIAL: ind += 1
	var total: int = res + com + ind
	var park_tiles: int = 0
	for s: Dictionary in w.services.service_buildings.values():
		# Footpaths and cycle paths are filed under parks but have no trees to sing in.
		if str(s["category"]) == "park" and int(s["radius_tiles"]) > 2 and _in_view(s["origin"] as Vector2i, focus_tile, radius):
			park_tiles += (s["size"] as Vector2i).x * (s["size"] as Vector2i).y
	var building: int = 0
	for o: Vector2i in sites:
		if _in_view(o, focus_tile, radius):
			building += 1
	var water_hits: int = 0
	var samples: int = 0
	var step: int = maxi(1, radius / 6)
	for dy: int in range(-radius, radius + 1, step):
		for dx: int in range(-radius, radius + 1, step):
			var tx: int = focus_tile.x + dx
			var ty: int = focus_tile.y + dy
			if w.terrain.in_tile_bounds(tx, ty):
				samples += 1
				if w.terrain.is_water_tile(tx, ty):
					water_hits += 1
	var water_share: float = float(water_hits) / float(maxi(1, samples))
	# Close to the street everything is louder. From high above only the wind and a faint hum remain.
	var near: float = clampf(1.0 - (height - 50.0) / 650.0, 0.0, 1.0)
	var day: float = 0.25 if night else 1.0
	var out: Dictionary = {}
	out["wind"] = 0.20 + 0.55 * (1.0 - near)
	out["traffic"] = saturate(road_load(w, focus_tile, radius), BUSY_ROAD_LOAD) * (0.25 + 0.75 * near) * clampf(busy, 0.0, 1.0)
	out["construction"] = saturate(float(building), 3.0) * near * day
	out["industry"] = saturate(float(ind), 8.0) * (0.15 + 0.85 * near)
	out["crowd"] = saturate(float(com * 2 + res), 40.0) * near * day
	out["water"] = clampf(water_share * 3.0, 0.0, 1.0) * (0.3 + 0.7 * near)
	var open_land: float = (0.15 + 0.85 * (1.0 - saturate(float(total), 45.0))) * (0.35 if total > 0 else 1.0)
	out["birds"] = maxf(open_land, saturate(float(park_tiles), PARK_TILES)) * near * day
	out["insects"] = (1.0 - 0.55 * saturate(float(total), 60.0)) * near * (1.0 if night else 0.0)
	return out


static func _in_view(tile: Vector2i, focus_tile: Vector2i, radius: int) -> bool:
	return absi(tile.x - focus_tile.x) <= radius and absi(tile.y - focus_tile.y) <= radius


## Journeys along the roads in view, each road counted by how much of it can be seen (first, middle and last tile).
static func road_load(w: SimWorld, focus_tile: Vector2i, radius: int) -> float:
	var total: float = 0.0
	for edge_id: int in w.traffic.edge_volumes:
		var volume: float = float(w.traffic.edge_volumes[edge_id])
		if volume <= 0.0 or edge_id < 0 or edge_id >= w.road_graph.edges.size():
			continue
		var tiles: Array = w.road_graph.edges[edge_id].get("tiles", [])
		if tiles.is_empty():
			continue
		var seen: int = 0
		for i: int in [0, tiles.size() / 2, tiles.size() - 1]:
			if _in_view(tiles[i] as Vector2i, focus_tile, radius):
				seen += 1
		total += volume * float(tiles.size()) * float(seen) / 3.0
	return total
