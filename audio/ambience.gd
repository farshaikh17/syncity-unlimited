class_name Ambience
extends Node
## Street sounds that follow what the camera is looking at: traffic over busy blocks, birds over quiet land,
## waves near water, insects at night and wind when you fly high.

const UPDATE_SECONDS: float = 0.8
## Loudness of each layer when its weight is 1, in decibels.
const LAYER_DB: Dictionary = {
	"wind": -9.0, "traffic": -8.0, "industry": -10.0, "crowd": -11.0,
	"water": -9.0, "birds": -9.0, "insects": -13.0,
}

var world: SimWorld
var camera_rig: CameraRig
var day_night: DayNightController
var bank: SoundBank
var weights: Dictionary = {}

var _players: Dictionary = {}
var _fade: Dictionary = {}
var _timer: float = 0.0


func setup(p_world: SimWorld, p_camera: CameraRig, p_day_night: DayNightController, p_bank: SoundBank) -> void:
	world = p_world
	camera_rig = p_camera
	day_night = p_day_night
	bank = p_bank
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
		weights = compute_weights(world, world.terrain.world_to_tile(focus), height, day_night.is_night() if day_night != null else false)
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


## How loud each layer should be (0 to 1) for what is around the point the camera looks at.
static func compute_weights(w: SimWorld, focus_tile: Vector2i, height: float, night: bool) -> Dictionary:
	var radius: int = clampi(int(height * 0.14), 10, 48)
	var res: int = 0
	var com: int = 0
	var ind: int = 0
	for b_v: Variant in w.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var o: Vector2i = b["origin"] as Vector2i
		if absi(o.x - focus_tile.x) > radius or absi(o.y - focus_tile.y) > radius:
			continue
		match int(b.get("zone_cat", 0)):
			Zones.Category.RESIDENTIAL: res += 1
			Zones.Category.COMMERCIAL: com += 1
			Zones.Category.INDUSTRIAL: ind += 1
	var total: int = res + com + ind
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
	out["traffic"] = saturate(float(res + com * 2 + ind * 2), 30.0) * (0.25 + 0.75 * near) * (0.6 if night else 1.0)
	out["industry"] = saturate(float(ind), 8.0) * (0.15 + 0.85 * near)
	out["crowd"] = saturate(float(com * 2 + res), 40.0) * near * day
	out["water"] = clampf(water_share * 3.0, 0.0, 1.0) * (0.3 + 0.7 * near)
	out["birds"] = (0.15 + 0.85 * (1.0 - saturate(float(total), 45.0))) * near * day * (0.35 if total > 0 else 1.0)
	out["insects"] = (1.0 - 0.55 * saturate(float(total), 60.0)) * near * (1.0 if night else 0.0)
	return out
