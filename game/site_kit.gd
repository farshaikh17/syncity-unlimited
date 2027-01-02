class_name SiteKit
extends Node3D
## Building sites and demolitions made from the construction kit (assets/models/owner/street_items/ck_* and crane_*):
## hoarding, vehicles, workers, cranes and scaffolding that goes up tier by tier and comes down again before the building
## is finished. Looks only. BuildingView says which sites there are; this lays the pieces out and draws them in batches.

## More sites than this at once get the plain scaffolding instead (BuildingView).
const MAX_SITES: int = 24
const MAX_DEMOLITIONS: int = 6
const DEMOLITION_SECONDS: float = 9.0
const TIER_M: float = 3.0
const BAY_M: float = 4.0
## A tower crane's jib stands this far above the finished roof.
const CRANE_CLEARANCE_M: float = 12.0
const SEEN_M: float = 260.0
const CRANE_SEEN_M: float = 700.0

## The moving clip of each piece; pieces not listed stand still. The scaffolding's own rise and lower clips are not used:
## tiers are added and taken away with the progress of the work instead.
const CLIPS: Dictionary = {
	"ck_cement_mixer": "drum_mix_and_pour", "ck_tipper_truck": "tip_and_dump", "ck_digger_excavator": "dig_and_slew",
	"ck_demo_clearing_loader": "scoop_and_push", "ck_worker_walk": "worker_walk", "ck_worker_hammer": "worker_hammer",
	"ck_worker_carry": "worker_carry", "ck_scaffold_stair_bay": "hoist_cycle", "ck_site_gate_4m": "gate_open_close",
	"crane_mobile_city": "turret_slew", "crane_tower_short": "jib_slew_and_trolley",
	"crane_tower_medium": "jib_slew_and_trolley", "crane_tower_tall": "jib_slew_and_trolley",
	"ck_demo_dust": "dust_billow", "ck_demo_falling_wall": "wall_collapse", "ck_demo_rubble": "rubble_settle",
}
## Where each tower crane's mast is in its file, and how high its jib hangs there.
const TOWER_CRANES: Dictionary = {
	"crane_tower_short": {"mast_x": -5.635, "jib_m": 18.0},
	"crane_tower_medium": {"mast_x": -7.935, "jib_m": 28.0},
	"crane_tower_tall": {"mast_x": -10.235, "jib_m": 40.0},
}

var _batches: Dictionary = {} # piece id -> {"still": MultiMeshInstance3D, "moving": MovingParts or null}
var _demolitions: Array[Dictionary] = [] # {"node": Node3D, "left": float}
var _drawn: String = "" # the sites as last laid out, so that an unchanged city is not redone every frame


## False when the kit is not in this copy of the game: the plain scaffolding is used then.
static func available() -> bool:
	return ResourceLoader.exists(OwnerModels.ROOT + "street_items/ck_scaffold_bay_4m_near.glb")


## How many tiers of scaffolding stand at this point of the work. None while the ground is prepared; the most at three
## quarters of the way; none when the building is handed over.
static func tiers(height_m: float, progress: float) -> int:
	if progress < 0.25:
		return 0
	return ceili(height_m * BuildingView.scaffold_share(progress) / TIER_M - 0.001)


## piece id -> Array[Transform3D] for one site. centre is the middle of the lot at ground level, lot its size in metres;
## the road side is +Z.
static func layout(centre: Vector3, lot: Vector2, height_m: float, progress: float) -> Dictionary:
	var out: Dictionary = {}
	var half: Vector2 = lot * 0.5
	var big: bool = height_m >= 9.0
	var put: Callable = func(piece: String, x: float, z: float, yaw: float = 0.0, y: float = 0.0, scale: Vector3 = Vector3.ONE) -> void:
		if not out.has(piece):
			out[piece] = [] as Array[Transform3D]
		(out[piece] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scale), centre + Vector3(x, y, z)))

	# Hoarding round the lot, with a gate in the road side.
	for side: int in range(4):
		var yaw: float = float(side) * PI * 0.5
		var along: float = lot.x if side % 2 == 0 else lot.y
		var out_m: float = half.y if side % 2 == 0 else half.x
		var count: int = maxi(1, roundi(along / BAY_M))
		for i: int in range(count):
			var at: Vector3 = Basis(Vector3.UP, yaw) * Vector3(-along * 0.5 + (float(i) + 0.5) * along / float(count), 0.0, out_m - 0.15)
			put.call("ck_site_gate_4m" if side == 0 and i == count / 2 else "ck_site_fence_4m", at.x, at.z, yaw, 0.0, Vector3(along / float(count) / BAY_M, 1.0, 1.0))

	# Scaffolding round the walls.
	var wall: Vector2 = half - Vector2(0.75, 0.75)
	var levels: int = tiers(height_m, progress)
	for k: int in range(levels):
		var y: float = float(k) * TIER_M
		for side: int in range(4):
			var yaw: float = float(side) * PI * 0.5
			var along: float = (wall.x if side % 2 == 0 else wall.y) * 2.0 - 1.5
			var out_m: float = wall.y if side % 2 == 0 else wall.x
			var count: int = maxi(1, roundi(along / BAY_M))
			for i: int in range(count):
				var at: Vector3 = Basis(Vector3.UP, yaw) * Vector3(-along * 0.5 + (float(i) + 0.5) * along / float(count), 0.0, out_m)
				var piece: String = "ck_scaffold_stair_bay" if side == 1 and i == 0 else "ck_scaffold_bay_4m"
				put.call(piece, at.x, at.z, yaw, y, Vector3(along / float(count) / BAY_M, 1.0, 1.0))
			var corner: Vector3 = Basis(Vector3.UP, yaw) * Vector3(wall.x if side % 2 == 0 else wall.y, 0.0, wall.y if side % 2 == 0 else wall.x)
			put.call("ck_scaffold_corner", corner.x, corner.z, yaw, y)

	# Machines and people on the road side, just outside the hoarding.
	var street: float = half.y + 1.5
	if progress < 0.15:
		put.call("ck_digger_excavator", 0.0, street)
		put.call("ck_worker_walk", -half.x + 0.6, half.y + 0.5, PI * 0.5)
		if big:
			put.call("ck_tipper_truck", half.x + 4.0, street)
	elif progress < 0.3:
		put.call("ck_cement_mixer", 0.0, street)
		put.call("ck_material_piles", -half.x + 2.0, street)
		put.call("ck_worker_carry", half.x - 1.4, half.y + 0.5, -PI * 0.5)
		put.call("ck_worker_hammer", half.x - 0.5, half.y + 0.6)
	else:
		put.call("ck_material_piles", -half.x + 2.0, street)
		put.call("ck_worker_walk", 0.0, half.y + 0.6, PI * 0.5)
		put.call("ck_worker_carry", half.x - 1.4, half.y + 0.5, -PI * 0.5)
		if progress < 0.75:
			put.call("ck_worker_hammer", half.x - 0.5, half.y + 0.6)
	if big and progress >= 0.15:
		put.call("ck_site_office", half.x - 3.3, -half.y - 1.8)

	# Cranes: a mobile one for a middling building, a tower crane for a tall one.
	if big and progress >= 0.15 and progress < 0.9:
		if height_m < 18.0 or progress < 0.3:
			put.call("crane_mobile_city", -half.x - 2.5, 0.0, -PI * 0.5)
		else:
			var crane: String = "crane_tower_short" if height_m < 40.0 else ("crane_tower_medium" if height_m < 90.0 else "crane_tower_tall")
			var spec: Dictionary = TOWER_CRANES[crane] as Dictionary
			var tall: float = clampf((height_m + CRANE_CLEARANCE_M) / float(spec["jib_m"]), 0.8, 3.0)
			put.call(crane, -half.x - 1.0 - float(spec["mast_x"]), -half.y + 1.0, 0.0, 0.0, Vector3(1.0, tall, 1.0))
	return out


## sites: [{"centre": Vector3, "lot": Vector2, "height": float, "progress": float}].
func set_sites(sites: Array[Dictionary]) -> void:
	var now: String = var_to_str(sites)
	if now == _drawn:
		return
	_drawn = now
	var lists: Dictionary = {}
	for site: Dictionary in sites:
		var pieces: Dictionary = layout(site["centre"] as Vector3, site["lot"] as Vector2, float(site["height"]), float(site["progress"]))
		for piece: String in pieces:
			if not lists.has(piece):
				lists[piece] = [] as Array[Transform3D]
			(lists[piece] as Array[Transform3D]).append_array(pieces[piece] as Array[Transform3D])
	for piece: String in lists:
		if not _batches.has(piece):
			var made: Dictionary = _make_batch(self, piece, false)
			if made.is_empty():
				continue
			_batches[piece] = made
	for piece: String in _batches:
		_fill(_batches[piece] as Dictionary, lists.get(piece, [] as Array[Transform3D]) as Array[Transform3D])


func piece_count(piece: String) -> int:
	if not _batches.has(piece):
		return 0
	return ((_batches[piece] as Dictionary)["still"] as MultiMeshInstance3D).multimesh.instance_count


## A building has just been knocked down here: walls fall, dust and rubble, and a digger, for a few seconds.
func demolish(centre: Vector3, lot: Vector2, height_m: float) -> void:
	if _demolitions.size() >= MAX_DEMOLITIONS:
		var oldest: Dictionary = _demolitions.pop_front()
		(oldest["node"] as Node3D).queue_free()
	var node: Node3D = Node3D.new()
	add_child(node)
	var half: Vector2 = lot * 0.5
	var tall: float = clampf(height_m / 3.6, 1.0, 3.0)
	var walls: Array[Transform3D] = []
	var dust: Array[Transform3D] = []
	for side: int in range(4):
		var turn: Basis = Basis(Vector3.UP, float(side) * PI * 0.5)
		var out_m: float = (half.y if side % 2 == 0 else half.x) * 0.7
		var along: float = lot.x if side % 2 == 0 else lot.y
		walls.append(Transform3D(turn * Basis.from_scale(Vector3(along * 0.7 / BAY_M, tall, 1.0)), centre + turn * Vector3(0.0, 0.0, out_m)))
		dust.append(Transform3D(turn.scaled(Vector3.ONE * clampf(along / 20.0, 0.6, 1.2)), centre + turn * Vector3(along * 0.25, 0.0, out_m)))
	var pieces: Dictionary = {
		"ck_demo_falling_wall": walls,
		"ck_demo_dust": dust,
		"ck_demo_rubble": [Transform3D(Basis.from_scale(Vector3(lot.x / BAY_M * 0.7, 1.0, lot.y / BAY_M * 0.7)), centre)] as Array[Transform3D],
		"ck_digger_excavator": [Transform3D(Basis.IDENTITY, centre + Vector3(0.0, 0.0, half.y + 1.5))] as Array[Transform3D],
	}
	for piece: String in pieces:
		var batch: Dictionary = _make_batch(node, piece, piece == "ck_demo_falling_wall" or piece == "ck_demo_rubble")
		if not batch.is_empty():
			_fill(batch, pieces[piece] as Array[Transform3D])
	_demolitions.append({"node": node, "left": DEMOLITION_SECONDS})


func demolition_count() -> int:
	return _demolitions.size()


func _process(delta: float) -> void:
	for i: int in range(_demolitions.size() - 1, -1, -1):
		var d: Dictionary = _demolitions[i]
		d["left"] = float(d["left"]) - delta * minf(MovingParts.speed, 2.0)
		if float(d["left"]) <= 0.0:
			(d["node"] as Node3D).queue_free()
			_demolitions.remove_at(i)


func _make_batch(parent: Node3D, piece: String, once: bool) -> Dictionary:
	var pack: Dictionary = OwnerModels.kit_piece(piece, str(CLIPS.get(piece, "")))
	if pack.is_empty():
		return {}
	var seen: float = CRANE_SEEN_M if piece.begins_with("crane_") else SEEN_M
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = pack["still"] as ArrayMesh
	var still: MultiMeshInstance3D = MultiMeshInstance3D.new()
	still.name = "Kit_%s" % piece
	still.multimesh = mm
	still.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(still)
	ViewScale.set_range(still, 0.0, seen)
	var moving: MovingParts = null
	if not (pack["motion"] as Dictionary).is_empty():
		moving = MovingParts.new()
		moving.setup(pack["motion"] as Dictionary, "Kit_%s_moving" % piece, false)
		moving.reach_m = seen
		moving.once = once
		parent.add_child(moving)
		for mmi: MultiMeshInstance3D in moving.meshes():
			ViewScale.set_range(mmi, 0.0, seen)
	return {"still": still, "moving": moving}


func _fill(batch: Dictionary, xforms: Array[Transform3D]) -> void:
	var mm: MultiMesh = (batch["still"] as MultiMeshInstance3D).multimesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var moving: MovingParts = batch["moving"] as MovingParts
	if moving != null:
		moving.set_buildings(xforms)
