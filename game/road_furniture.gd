class_name RoadFurniture
extends Node3D
## MultiMesh street furniture: real lamp posts, street trees, traffic lights, stop signs, benches, bins, hydrants, bus shelters, parked cars, and night light pools.

const PARKED_BODIES: Array[int] = [VehicleModels.Body.HATCHBACK, VehicleModels.Body.SEDAN, VehicleModels.Body.SUV]
const PARKED_FULL_M: float = 90.0 # nearer than this parked cars have wheels and trim
const PARKED_PALETTE: Array[Color] = [
	Color(0.55, 0.16, 0.14),
	Color(0.18, 0.30, 0.48),
	Color(0.76, 0.75, 0.72),
	Color(0.20, 0.22, 0.24),
	Color(0.42, 0.45, 0.42),
	Color(0.68, 0.54, 0.18),
]

## Street trees use a simple crown beyond this distance.
const TREE_FULL_M: float = 36.0
var sim_world: SimWorld
var _lamp_bulb_mat: StandardMaterial3D
var _pool_mat: ShaderMaterial
const POOL_M: float = 18.0 ## how wide the light of one street lamp spreads on the ground
const SIGN_GLOW: float = 0.35
var _sign_mat: ShaderMaterial
var _mmi_lamps: ChunkedMultiMesh
var _mmi_bulbs: ChunkedMultiMesh
var _mmi_pools: ChunkedMultiMesh
var _mmi_trees: ChunkedMultiMesh
var _mmi_trees_far: ChunkedMultiMesh
var _mmi_tree_shadows: ChunkedMultiMesh
var _mmi_signals: ChunkedMultiMesh
var _mmi_signs: ChunkedMultiMesh
var _mmi_props: ChunkedMultiMesh
var _mmi_shelters: ChunkedMultiMesh
var _mmi_rails: ChunkedMultiMesh
var _mmi_double_lamps: ChunkedMultiMesh
var _mmi_bins: ChunkedMultiMesh
var _mmi_hydrants: ChunkedMultiMesh
var _mmi_planters: ChunkedMultiMesh
var _mmi_bike_racks: ChunkedMultiMesh
var _mmi_cafes: ChunkedMultiMesh
var _mmi_stalls: ChunkedMultiMesh
var _mmi_fountains: ChunkedMultiMesh
var _owner_props_meshes: Dictionary = {}
var _look: String = "default"
var _mmi_parked: Array[Array] = [] # one [near, far] pair for each of PARKED_BODIES
var _near_lights: Array[OmniLight3D] = []
var _lamp_world_positions: Array[Vector3] = []
var _night_active: bool = false
var _lamp_strength: float = 1.0
## The lights the cars obey. Without it every lamp stays red.
var lane_places: LanePlaces
var _signal_lamps: SignalLamps = SignalLamps.new()
var _signal_mat: ShaderMaterial
var _wealth_drawn: Dictionary = {} # road tile -> how well off its neighbours were when it was last drawn
var _stale_streets: Dictionary = {}
var _street_wait: float = 0.0
const STREET_REDRAW_S: float = 3.0


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_nodes()
	_signal_lamps.setup(sim_world)
	_signal_mat.set_shader_parameter("lamps", _signal_lamps.texture)
	_signal_mat.set_shader_parameter("tile_m", sim_world.terrain.tile_size)
	_wealth_drawn.clear()
	_stale_streets.clear()
	if not sim_world.building_added.is_connected(_on_building_for_streets):
		sim_world.building_added.connect(_on_building_for_streets)
		sim_world.building_state_changed.connect(_on_building_for_streets)
	rebuild()


func _process(delta: float) -> void:
	if sim_world != null and sim_world.wide != null:
		set_look(StreetStyle.look_for(sim_world.wide.city_theme))
	if lane_places != null and lane_places.is_ready():
		_signal_lamps.update(lane_places, delta)
	_street_wait -= delta
	if _street_wait <= 0.0 and not _stale_streets.is_empty():
		_street_wait = STREET_REDRAW_S
		redraw_stale_streets()


func redraw_stale_streets() -> void:
	var changed: Array[Vector2i] = []
	changed.assign(_stale_streets.keys())
	_stale_streets.clear()
	rebuild_near(changed)


## Benches, bins, signs, shelters and railings follow the look of the city. Only the meshes change; nothing moves.
func set_look(look: String) -> void:
	if look == _look or _mmi_props == null:
		return
	_look = look
	if _owner_props_meshes.is_empty():
		_mmi_signs.set_mesh(StreetStyle.stop_sign(look))
		_mmi_props.set_mesh(StreetStyle.bench_and_bin(look))
		_mmi_shelters.set_mesh(StreetStyle.bus_shelter(look))
	else:
		_mmi_props.set_mesh(_owner_prop_mesh_for_look(look))
	_mmi_rails.set_mesh(StreetStyle.railing(look))


## strength is 0 to 1: the lamps warm up through dusk instead of switching on at once.
func set_night(is_night: bool, camera_pos: Vector3 = Vector3.ZERO, strength: float = 1.0) -> void:
	_night_active = is_night
	_lamp_strength = strength
	if _lamp_bulb_mat != null:
		_lamp_bulb_mat.emission_enabled = is_night
		_lamp_bulb_mat.albedo_color = Color(1.0, 0.88, 0.52) if is_night else Color(0.65, 0.66, 0.62)
	if _pool_mat != null:
		_pool_mat.set_shader_parameter("intensity", 1.0 * strength if is_night else 0.0)
	if _mmi_pools != null:
		_mmi_pools.visible = is_night
	if _sign_mat != null:
		_sign_mat.set_shader_parameter("glow", SIGN_GLOW * strength if is_night else 0.0)
	_update_near_lights(camera_pos)


func _update_near_lights(cam_pos: Vector3) -> void:
	if _near_lights.is_empty():
		return
	if not _night_active or _lamp_world_positions.is_empty():
		for l: OmniLight3D in _near_lights:
			l.visible = false
		return
	var ranked: Array[Dictionary] = []
	for p: Vector3 in _lamp_world_positions:
		var d2: float = p.distance_squared_to(cam_pos)
		if d2 < 140.0 * 140.0:
			ranked.append({"p": p, "d2": d2})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d2"]) < float(b["d2"]))
	for i: int in range(_near_lights.size()):
		if i < ranked.size():
			_near_lights[i].position = (ranked[i]["p"] as Vector3) + Vector3(0.0, -0.4, 0.0)
			_near_lights[i].light_energy = 1.6 * _lamp_strength
			_near_lights[i].visible = true
		else:
			_near_lights[i].visible = false


func rebuild() -> void:
	if sim_world == null:
		return
	_ensure_nodes()
	var b: Dictionary = _new_buffers()
	for t_v: Variant in sim_world.road_graph.road_tiles.keys():
		_collect_chosen(t_v as Vector2i, b)
	_lamp_world_positions = b["lamp_pos"] as Array[Vector3]
	_apply(b, null)


## Redraws the street furniture only in the map cells next to changed road tiles (one cell is 16 by 16 tiles).
func rebuild_near(changed: Array[Vector2i]) -> void:
	if sim_world == null:
		return
	_ensure_nodes()
	var ts: float = sim_world.terrain.tile_size
	var dirty: Dictionary = {}
	for t: Vector2i in changed:
		for dx: int in range(-2, 3):
			for dy: int in range(-2, 3):
				var p: Vector3 = sim_world.terrain.tile_to_world(t.x + dx, t.y + dy)
				dirty[ChunkedMultiMesh.cell_of(p)] = true
	var b: Dictionary = _new_buffers()
	var seen: Dictionary = {}
	for cell_v: Variant in dirty.keys():
		var cell: Vector2i = cell_v as Vector2i
		var x0: int = floori(float(cell.x) * ChunkedMultiMesh.CELL_M / ts) - 2
		var x1: int = ceili(float(cell.x + 1) * ChunkedMultiMesh.CELL_M / ts) + 2
		var y0: int = floori(float(cell.y) * ChunkedMultiMesh.CELL_M / ts) - 2
		var y1: int = ceili(float(cell.y + 1) * ChunkedMultiMesh.CELL_M / ts) + 2
		for y: int in range(y0, y1):
			for x: int in range(x0, x1):
				var t: Vector2i = Vector2i(x, y)
				if not seen.has(t) and sim_world.road_graph.road_tiles.has(t):
					seen[t] = true
					_collect_chosen(t, b)
	var kept: Array[Vector3] = []
	for p: Vector3 in _lamp_world_positions:
		if not dirty.has(ChunkedMultiMesh.cell_of(p)):
			kept.append(p)
	for p: Vector3 in (b["lamp_pos"] as Array[Vector3]):
		if dirty.has(ChunkedMultiMesh.cell_of(p)):
			kept.append(p)
	_lamp_world_positions = kept
	_apply(b, dirty)


func _new_buffers() -> Dictionary:
	var lamp_pos: Array[Vector3] = []
	return {"lamps": [] as Array[Transform3D], "double_lamps": [] as Array[Transform3D], "bulbs": [] as Array[Transform3D], "pools": [] as Array[Transform3D], "trees": [] as Array[Transform3D],
		"signals": [] as Array[Transform3D], "signs": [] as Array[Transform3D], "props": [] as Array[Transform3D], "shelters": [] as Array[Transform3D],
		"rails": [] as Array[Transform3D], "bins": [] as Array[Transform3D], "hydrants": [] as Array[Transform3D], "planters": [] as Array[Transform3D],
		"bike_racks": [] as Array[Transform3D], "cafes": [] as Array[Transform3D], "stalls": [] as Array[Transform3D], "fountains": [] as Array[Transform3D],
		"parked": [] as Array[Dictionary], "lamp_pos": lamp_pos}


const FURNITURE_LISTS: Array[String] = ["props", "bins", "planters", "cafes", "stalls", "bike_racks"]


## One road tile, with the player's choice for its pavement in place of what would stand there by itself. Lamps and trees stay.
func _collect_chosen(t: Vector2i, b: Dictionary) -> void:
	var use: String = str(sim_world.road_graph.extras.furniture.get(t, ""))
	if use.is_empty() or not StreetFurniture.fits(sim_world.road_graph, t):
		_collect_tile(t, b)
		return
	var had: Array[int] = []
	for key: String in FURNITURE_LISTS:
		had.append((b[key] as Array).size())
	_collect_tile(t, b)
	for i: int in range(FURNITURE_LISTS.size()):
		(b[FURNITURE_LISTS[i]] as Array).resize(had[i])
	if use == "none":
		return
	var ts: float = sim_world.terrain.tile_size
	var horiz: bool = sim_world.road_graph.get_neighbor_mask(t) == 10
	var road_yaw: float = 0.0 if horiz else PI * 0.5
	var r_type: String = sim_world.road_graph.get_road_type(t)
	var half_w: float = ts * (0.48 if RoadGraph.is_avenue(r_type) else (0.42 if r_type == "road" else 0.36))
	var side_vec: Vector3 = Vector3(0.0, 0.0, 1.0) if horiz else Vector3(1.0, 0.0, 0.0)
	var along_vec: Vector3 = Vector3(1.0, 0.0, 0.0) if horiz else Vector3(0.0, 0.0, 1.0)
	var c: Vector3 = sim_world.terrain.tile_to_world(t.x, t.y)
	var base: Vector3 = Vector3(c.x, maxf(c.y, sim_world.terrain.sea_level) + StreetEdges.WALK_TOP, c.z)
	# Two to a tile, one on each side, at opposite ends so that they do not stand in a straight line across the street.
	for side_s: float in [-1.0, 1.0]:
		var at: Vector3 = base + side_vec * (side_s * (half_w - 0.18)) + along_vec * (side_s * (ts * 0.25))
		var facing: Transform3D = Transform3D(Basis(Vector3.UP, road_yaw), at)
		if use == "flowers":
			# A bed is deeper than a bench: set back so that it does not reach over the kerb.
			b["planters"].append(Transform3D(facing.basis, at + side_vec * (side_s * 0.5)))
		else:
			b["props"].append(facing)
			b["bins"].append(Transform3D(facing.basis, at + along_vec * (side_s * 1.25)))


## Everything standing beside one road tile. Chance is decided per tile, so redrawing one part of the city never changes another.
func _collect_tile(t: Vector2i, b: Dictionary) -> void:
	var ts: float = sim_world.terrain.tile_size
	var sea: float = sim_world.terrain.sea_level
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(t.x, t.y, sim_world.seed_value + 551))
	var r_type: String = sim_world.road_graph.get_road_type(t)
	var mask: int = sim_world.road_graph.get_neighbor_mask(t)
	var deg: int = _popcount(mask)
	if sim_world.road_graph.get_level(t) == RoadGraph.LEVEL_TUNNEL:
		return
	var raised: float = sim_world.road_graph.raised_y(t, sim_world.terrain)
	var is_bridge: bool = not is_nan(raised)
	var c: Vector3 = sim_world.terrain.tile_to_world(t.x, t.y)
	var gy: float = (raised if is_bridge else maxf(c.y, sea)) + StreetEdges.WALK_TOP
	var base: Vector3 = Vector3(c.x, gy, c.z)
	var horiz: bool = ((mask & 10) != 0) and ((mask & 5) == 0)
	var road_yaw: float = 0.0 if horiz else PI * 0.5
	var half_w: float = ts * (0.48 if RoadGraph.is_avenue(r_type) else (0.42 if r_type == "road" else 0.36))
	var side_vec: Vector3 = Vector3(0.0, 0.0, 1.0) if horiz else Vector3(1.0, 0.0, 0.0)
	var along_vec: Vector3 = Vector3(1.0, 0.0, 0.0) if horiz else Vector3(0.0, 0.0, 1.0)

	var circle: Vector3i = RoundaboutMesh.circle_at(sim_world.road_graph.extras, t)
	if circle.z > 0:
		_collect_round(t, circle, b)
		return
	if sim_world.road_graph.extras.line.has(t):
		_collect_lined(t, b)
		return
	# Lamps spaced every 2 tiles on straight/corner pieces + bridges, never in the middle of a crossing
	if (t.x + t.y) % 2 == 0 and deg < 3:
		var side_sign: float = 1.0 if ((t.x * 3 + t.y * 5) % 2 == 0) else -1.0
		var lpos: Vector3 = base + side_vec * (side_sign * (half_w - 0.15))
		var lyaw: float = (PI * 0.5 if side_sign > 0.0 else -PI * 0.5) + (0.0 if horiz else PI * 0.5)
		_add_lamp(b, lpos, lyaw)

	if is_bridge:
		return

	# Planted median trees & double street lamps on straight avenues
	var middle: String = str(sim_world.road_graph.extras.middle.get(t, ""))
	var planted: bool = middle in ["park", "trees"] or (middle.is_empty() and RoadGraph.is_avenue(r_type))
	if planted and deg == 2 and ((mask == 10) or (mask == 5)) and not sim_world.road_graph.extras.rail.has(t):
		b["trees"].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.62, 0.80)), base + Vector3(0.0, 0.04, 0.0)))
		if (t.x + t.y) % 4 == 1:
			b["double_lamps"].append(Transform3D(Basis(Vector3.UP, road_yaw + PI * 0.5), base + along_vec * 2.4))

	# Rows of street trees: every other tile on the side with no lamp, and on roads both sides, so a street reads as a tree-lined street.
	if deg == 2 and (mask == 10 or mask == 5) and not planted and (r_type == "street" or r_type == "road") and not sim_world.road_graph.extras.rail.has(t):
		var lane_tree: float = -1.0 if (t.x + t.y) % 2 == 0 else (1.0 if r_type == "road" else 0.0)
		if lane_tree != 0.0:
			var tree_scale: float = rng.randf_range(0.66, 0.84)
			# Poor streets have only now and then a tree.
			if wealth_near(t) != 1 or posmod(t.x * 3 + t.y * 7, 4) == 0:
				b["trees"].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * tree_scale), base + side_vec * (lane_tree * (half_w + 0.3)) + Vector3(0.0, 0.04, 0.0)))

	# Intersections: traffic lights on road/avenue, stop signs on streets, fire hydrants at corners
	if deg >= 3:
		var sp_pos: Vector3 = base + Vector3(half_w - 0.2, 0.0, half_w - 0.2)
		var control: String = sim_world.road_graph.junction_control(t)
		if control == "stop":
			b["signs"].append(Transform3D(Basis(Vector3.UP, road_yaw), sp_pos))
		elif control == "lights":
			# One light for each road that comes in, at the right-hand kerb with its arm over the lane.
			var d: float = half_w - 0.2
			var corners: Array[Vector3] = [Vector3(-d, 0.0, -d), Vector3(d, 0.0, -d), Vector3(d, 0.0, d), Vector3(-d, 0.0, d)]
			for i: int in range(4): # from the north, east, south and west
				if (mask & (1 << i)) != 0:
					b["signals"].append(Transform3D(Basis(Vector3.UP, PI * 0.5 * float(3 - i)), base + corners[i]))
		if (t.x + t.y) % 2 == 0:
			b["hydrants"].append(Transform3D(Basis(Vector3.UP, road_yaw), base + Vector3(-(half_w - 0.25), 0.0, half_w - 0.25)))
		return

	# A park beside the street becomes a square: market stalls and cafe tables line the pavement on that side.
	if deg == 2 and (mask == 10 or mask == 5):
		for side_p: int in [-1, 1]:
			var nb: Vector2i = t + (Vector2i(0, side_p) if horiz else Vector2i(side_p, 0))
			if _is_park_tile(nb):
				var spos: Vector3 = base + side_vec * (float(side_p) * (half_w + 0.9))
				var turn: float = road_yaw + (PI if side_p < 0 else 0.0)
				if (t.x + t.y) % 2 == 0:
					b["stalls"].append(Transform3D(Basis(Vector3.UP, turn), spos))
				else:
					b["cafes"].append(Transform3D(Basis(Vector3.UP, turn), spos))

	# Street life follows the money next door: rich streets get flower planters and cafe tables, poor ones bare pavements and
	# market stalls. Middle and empty streets stay as they were.
	var wealth: int = wealth_near(t)
	_wealth_drawn[t] = wealth
	if wealth == 3 and deg == 2 and (mask == 10 or mask == 5):
		var rich_side: float = 1.0 if (t.x + t.y) % 2 == 0 else -1.0
		var rich_pos: Vector3 = base + side_vec * (rich_side * (half_w - 0.2)) - along_vec * 2.6
		if posmod(t.x * 5 + t.y * 3, 3) == 0:
			# Tables and stalls are wide: they stand behind the pavement, clear of the traffic.
			b["cafes"].append(Transform3D(Basis(Vector3.UP, road_yaw), rich_pos + side_vec * (rich_side * 0.8)))
		else:
			b["planters"].append(Transform3D(Basis(Vector3.UP, road_yaw), rich_pos))
	elif wealth == 1 and deg == 2 and (mask == 10 or mask == 5) and posmod(t.x * 5 + t.y * 3, 5) == 0:
		b["stalls"].append(Transform3D(Basis(Vector3.UP, road_yaw), base + side_vec * (half_w + 0.6) - along_vec * 2.6))

	# Street props (street tree, bench + bin, planter/bike rack/cafe/stall, bus shelter, parked car) along sidewalks
	var roll: float = rng.randf()
	if r_type != "street" and roll < 0.14 and deg == 2:
		var bpos: Vector3 = base - side_vec * (half_w + 0.05)
		b["shelters"].append(Transform3D(Basis(Vector3.UP, road_yaw), bpos))
	elif roll < 0.36 and deg == 2 and (_bench_side(t, horiz) != 0 or RoadGraph.is_avenue(r_type)):
		# Benches stand beside parks, homes and water (and along the wide pavements of avenues), at the edge of a tile:
		# between two front doors, never in front of one.
		var side_s: float = float(_bench_side(t, horiz))
		if side_s == 0.0:
			side_s = -1.0 if rng.randf() < 0.5 else 1.0
		var edge_dir: float = -1.0 if rng.randf() < 0.5 else 1.0
		var ppos: Vector3 = base + side_vec * (side_s * (half_w - 0.18)) + along_vec * (edge_dir * (ts * 0.5 - 1.1))
		b["props"].append(Transform3D(Basis(Vector3.UP, road_yaw), ppos))
		b["bins"].append(Transform3D(Basis(Vector3.UP, road_yaw), ppos + along_vec * (edge_dir * 1.25)))
	elif r_type == "road" and roll < 0.56 and deg == 2:
		var side_t: float = 1.0 if rng.randf() < 0.5 else -1.0
		b["trees"].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.55, 0.72)), base + side_vec * (side_t * (half_w + 0.2))))
		if rng.randf() < 0.45 and wealth != 1:
			b["planters"].append(Transform3D(Basis(Vector3.UP, road_yaw), base + side_vec * (-side_t * (half_w - 0.15))))
	elif r_type != "street" and roll >= 0.56 and roll < 0.70 and (mask == 10 or mask == 5):
		var side_r: float = 1.0 if rng.randf() < 0.5 else -1.0
		b["rails"].append(Transform3D(Basis(Vector3.UP, road_yaw), base + side_vec * (side_r * (half_w - 0.12))))
		var extra_pos: Vector3 = base + side_vec * (-side_r * (half_w + 0.15))
		var extra_roll: int = posmod(t.x * 7 + t.y * 13, 4)
		if extra_roll == 0:
			b["bike_racks"].append(Transform3D(Basis(Vector3.UP, road_yaw), extra_pos))
		elif extra_roll == 1:
			b["stalls" if wealth == 1 else "cafes"].append(Transform3D(Basis(Vector3.UP, road_yaw), extra_pos))
		elif extra_roll == 2:
			b["stalls"].append(Transform3D(Basis(Vector3.UP, road_yaw), extra_pos))
		elif wealth != 1:
			b["planters"].append(Transform3D(Basis(Vector3.UP, road_yaw), extra_pos))

	# Parked cars: half on the pavement, out of the way of the traffic, where no lamp, tree or bench stands.
	if deg == 2 and (mask == 10 or mask == 5) and (r_type == "street" or r_type == "road") and (t.x + t.y) % 2 != 0 and roll >= (0.56 if r_type == "street" else 0.70) and rng.randf() < 0.8:
		var lane_s: float = 1.0 if rng.randf() < 0.5 else -1.0
		var off: float = StreetEdges.half_width(r_type, ts) + 0.7
		var cpos: Vector3 = base + side_vec * (lane_s * off) + along_vec * rng.randf_range(-1.4, 1.4)
		var ahead: Vector3 = Vector3(-side_vec.z, 0.0, side_vec.x) * lane_s # the way the traffic on this side goes
		b["parked"].append({
			"xform": Transform3D(Basis.looking_at(ahead, Vector3.UP), cpos),
			"col": PARKED_PALETTE[rng.randi_range(0, PARKED_PALETTE.size() - 1)],
			"kind": rng.randi_range(0, PARKED_BODIES.size() - 1),
		})


## How well off the homes and shops beside this road tile are: 1 poor, 2 middle, 3 rich, 0 nobody there.
func wealth_near(t: Vector2i) -> int:
	var total: int = 0
	var count: int = 0
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var x: int = t.x + dx
			var y: int = t.y + dy
			if x < 0 or y < 0 or x >= sim_world.width or y >= sim_world.height:
				continue
			var bid: int = sim_world.tile_to_building[y * sim_world.width + x]
			if bid < 0 or not sim_world.buildings.has(bid):
				continue
			var bld: Dictionary = sim_world.buildings[bid] as Dictionary
			var cat: int = int(bld.get("zone_cat", 0))
			if cat == Zones.Category.RESIDENTIAL or cat == Zones.Category.COMMERCIAL:
				total += clampi(int(bld.get("tier", 2)), 1, 3)
				count += 1
	if count == 0:
		return 0
	var mean: float = float(total) / float(count)
	return 1 if mean < 1.5 else (3 if mean >= 2.5 else 2)


## A new or changed building can change how its street looks. Only streets whose answer changed are drawn again.
func _on_building_for_streets(building_id: int) -> void:
	var bld: Dictionary = sim_world.buildings.get(building_id, {}) as Dictionary
	if bld.is_empty():
		return
	var rect: Rect2i = Rect2i(bld["origin"] as Vector2i, bld["size"] as Vector2i).grow(2)
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var t: Vector2i = Vector2i(x, y)
			if _wealth_drawn.has(t) and int(_wealth_drawn[t]) != wealth_near(t):
				_stale_streets[t] = true


## Which side of a straight street has a park, water or homes beside it: -1 or 1, or 0 if neither side has.
func _bench_side(t: Vector2i, horiz: bool) -> int:
	for side_p: int in [-1, 1]:
		var nb: Vector2i = t + (Vector2i(0, side_p) if horiz else Vector2i(side_p, 0))
		if nb.x < 0 or nb.y < 0 or nb.x >= sim_world.width or nb.y >= sim_world.height:
			continue
		if _is_park_tile(nb) or sim_world.terrain.get_tile_height(nb.x, nb.y) < sim_world.terrain.sea_level:
			return side_p
		var bid: int = sim_world.tile_to_building[nb.y * sim_world.width + nb.x]
		if bid >= 0 and sim_world.buildings.has(bid) and int((sim_world.buildings[bid] as Dictionary).get("zone_cat", 0)) == Zones.Category.RESIDENTIAL:
			return side_p
	return 0


func _is_park_tile(t: Vector2i) -> bool:
	if t.x < 0 or t.y < 0 or t.x >= sim_world.width or t.y >= sim_world.height:
		return false
	var sid: int = sim_world.services.tile_to_service[t.y * sim_world.width + t.x]
	if sid < 0 or not sim_world.services.service_buildings.has(sid):
		return false
	return str((sim_world.services.service_buildings[sid] as Dictionary).get("def_id", "")) == "park"


func _add_lamp(b: Dictionary, pos: Vector3, yaw: float) -> void:
	b["lamps"].append(Transform3D(Basis(Vector3.UP, yaw), pos))
	var bulb_pos: Vector3 = pos + Basis(Vector3.UP, yaw) * Vector3(0.0, 4.35, -0.95)
	b["bulbs"].append(Transform3D(Basis.IDENTITY, bulb_pos))
	b["pools"].append(Transform3D(Basis.IDENTITY.scaled(Vector3(POOL_M, 1.0, POOL_M)), Vector3(bulb_pos.x, pos.y + 0.05, bulb_pos.z)))
	b["lamp_pos"].append(bulb_pos)


## A roundabout has lamps on its island, turned towards the road, plus a central fountain.
func _collect_round(t: Vector2i, circle: Vector3i, b: Dictionary) -> void:
	var ts: float = sim_world.terrain.tile_size
	if t == Vector2i(circle.x + circle.z, circle.y):
		var fc: Vector3 = sim_world.terrain.tile_to_world(circle.x, circle.y)
		var fy: float = maxf(fc.y, sim_world.terrain.sea_level) + StreetEdges.WALK_TOP
		b["fountains"].append(Transform3D(Basis.IDENTITY, Vector3(fc.x, fy, fc.z)))
	if (t.x + t.y) % 3 != 0:
		return
	var out: Vector2 = Vector2(t - Vector2i(circle.x, circle.y)).normalized()
	var p: Vector2 = RoundaboutMesh.on_circle(circle, t, ts) - out * (StreetEdges.half_width(sim_world.road_graph.get_road_type(t), ts) + 0.6)
	var y: float = maxf(sim_world.terrain.get_tile_height(t.x, t.y), sim_world.terrain.sea_level) + StreetEdges.WALK_TOP
	_add_lamp(b, Vector3(p.x, y, p.y), atan2(-out.x, -out.y))


## A road drawn at an angle or with a bend has lamps beside its true line. The square-set street things would stand on the asphalt.
func _collect_lined(t: Vector2i, b: Dictionary) -> void:
	if (t.x + t.y) % 2 != 0:
		return
	var rg: RoadGraph = sim_world.road_graph
	var ts: float = sim_world.terrain.tile_size
	var along: Vector2 = Vector2.ZERO
	for i: int in range(4):
		var n: Vector2i = t + RoadGraph.DIRS[i]
		if (rg.get_neighbor_mask(t) & (1 << i)) == 0:
			continue
		for j: int in range(4):
			var far: Vector2i = n + RoadGraph.DIRS[j]
			if far != t and (rg.get_neighbor_mask(n) & (1 << j)) != 0:
				along += Vector2(far - t).normalized() * (1.0 if along.dot(Vector2(far - t)) >= 0.0 else -1.0)
	if along.is_zero_approx():
		return
	var side: Vector2 = along.normalized().orthogonal() * (1.0 if (t.x * 3 + t.y * 5) % 2 == 0 else -1.0)
	var at: Vector2 = (Vector2(t) + Vector2(0.5, 0.5) + (rg.extras.line[t] as Vector2)) * ts
	var p: Vector2 = at + side * (StreetEdges.half_width(rg.get_road_type(t), ts) + 0.6)
	# A tile that is road itself has no room for a post.
	if rg.has_road(Vector2i(floori(p.x / ts), floori(p.y / ts))) and Vector2i(floori(p.x / ts), floori(p.y / ts)) != t:
		return
	var y: float = maxf(sim_world.terrain.get_tile_height(t.x, t.y), sim_world.terrain.sea_level) + StreetEdges.WALK_TOP
	_add_lamp(b, Vector3(p.x, y, p.y), atan2(side.x, side.y))


func parked_total() -> int:
	var n: int = 0
	for pair: Array in _mmi_parked:
		n += (pair[0] as ChunkedMultiMesh).get_instance_total()
	return n


func _apply(b: Dictionary, dirty: Variant) -> void:
	var sets: Array = [[_mmi_lamps, "lamps"], [_mmi_double_lamps, "double_lamps"], [_mmi_bulbs, "bulbs"], [_mmi_pools, "pools"], [_mmi_trees, "trees"], [_mmi_trees_far, "trees"], [_mmi_tree_shadows, "trees"], [_mmi_signals, "signals"],
		[_mmi_signs, "signs"], [_mmi_props, "props"], [_mmi_shelters, "shelters"], [_mmi_rails, "rails"],
		[_mmi_bins, "bins"], [_mmi_hydrants, "hydrants"], [_mmi_planters, "planters"], [_mmi_bike_racks, "bike_racks"],
		[_mmi_cafes, "cafes"], [_mmi_stalls, "stalls"], [_mmi_fountains, "fountains"]]
	for pair_v: Variant in sets:
		var pair: Array = pair_v as Array
		_apply_one(pair[0] as ChunkedMultiMesh, b[pair[1]] as Array[Transform3D], PackedColorArray(), dirty)
	for k: int in range(PARKED_BODIES.size()):
		var parked_x: Array[Transform3D] = []
		var parked_c: PackedColorArray = PackedColorArray()
		for p: Dictionary in (b["parked"] as Array[Dictionary]):
			if int(p["kind"]) == k:
				parked_x.append(p["xform"] as Transform3D)
				parked_c.append(p["col"] as Color)
		for mmi: ChunkedMultiMesh in _mmi_parked[k]:
			_apply_one(mmi, parked_x, parked_c, dirty)


func _apply_one(mmi: ChunkedMultiMesh, xforms: Array[Transform3D], colors: PackedColorArray, dirty: Variant) -> void:
	if dirty == null:
		mmi.set_instances(xforms, colors)
		return
	var cells: Dictionary = dirty as Dictionary
	var by_x: Dictionary = {}
	var by_c: Dictionary = {}
	for cell_v: Variant in cells.keys():
		by_x[cell_v] = [] as Array[Transform3D]
		by_c[cell_v] = []
	for i: int in range(xforms.size()):
		var cell: Vector2i = ChunkedMultiMesh.cell_of(xforms[i].origin)
		if by_x.has(cell):
			(by_x[cell] as Array[Transform3D]).append(xforms[i])
			if not colors.is_empty():
				(by_c[cell] as Array).append(colors[i])
	for cell_v: Variant in cells.keys():
		mmi.set_cell(cell_v as Vector2i, by_x[cell_v] as Array[Transform3D], PackedColorArray(by_c[cell_v] as Array))


func _popcount(m: int) -> int:
	return (m & 1) + ((m >> 1) & 1) + ((m >> 2) & 1) + ((m >> 3) & 1)


func _ensure_nodes() -> void:
	if _mmi_lamps != null:
		return
	var vcol_mat: StandardMaterial3D = StandardMaterial3D.new()
	vcol_mat.vertex_color_use_as_albedo = true
	vcol_mat.vertex_color_is_srgb = true
	vcol_mat.roughness = 0.62
	vcol_mat.metallic = 0.35

	_lamp_bulb_mat = StandardMaterial3D.new()
	_lamp_bulb_mat.albedo_color = Color(0.65, 0.66, 0.62)
	_lamp_bulb_mat.emission = Color(1.0, 0.80, 0.42)
	_lamp_bulb_mat.emission_energy_multiplier = 3.0
	_lamp_bulb_mat.emission_enabled = false

	_pool_mat = ShaderMaterial.new()
	_pool_mat.shader = load("res://game/shaders/light_pool.gdshader") as Shader
	_pool_mat.set_shader_parameter("intensity", 0.0)

	var pool_quad: PlaneMesh = PlaneMesh.new()
	pool_quad.size = Vector2(1.0, 1.0)
	_mmi_pools = _make_mmi("LightPools", pool_quad, _pool_mat, 0.0, 520.0, false, false)
	_mmi_pools.visible = false

	var owner_lamp: ArrayMesh = OwnerModels.item_mesh("street_items/street_lamp.glb", PI * 0.5, 1.0, false)
	_mmi_lamps = _make_mmi("LampPosts", owner_lamp if owner_lamp != null else _build_lamp_mesh(), null if owner_lamp != null else vcol_mat, 0.0, 260.0, false, false)
	var owner_double_lamp: ArrayMesh = OwnerModels.item_mesh("street_items/double_street_lamp.glb", 0.0, 1.0, true)
	_mmi_double_lamps = _make_mmi("DoubleLampPosts", owner_double_lamp if owner_double_lamp != null else _build_lamp_mesh(), null if owner_double_lamp != null else vcol_mat, 0.0, 260.0, false, false)
	var bulb_box: BoxMesh = BoxMesh.new()
	bulb_box.size = Vector3(0.42, 0.16, 0.28)
	_mmi_bulbs = _make_mmi("LampBulbs", bulb_box, _lamp_bulb_mat, 0.0, 750.0, false, false)

	var tree_mat: ShaderMaterial = ShaderNoise.make_material("res://game/shaders/foliage.gdshader")
	var street_trees: Dictionary = OwnerModels.street_tree_pair()
	var simple: ArrayMesh = TreeModels.simple_street_tree()
	if not street_trees.is_empty():
		# The 500-triangle model is plenty for street trees: there are hundreds of them in view, so the 2,500-triangle one is not used.
		_mmi_trees = _make_mmi("MedianTrees", street_trees["mid"] as Mesh, null, 0.0, TREE_FULL_M, false, false)
		_mmi_trees_far = _make_mmi("MedianTreesFar", simple, tree_mat, TREE_FULL_M, 480.0, false, false)
	else:
		_mmi_trees = _make_mmi("MedianTrees", TreeModels.street_tree(), tree_mat, 0.0, TREE_FULL_M, false, false)
		_mmi_trees_far = _make_mmi("MedianTreesFar", simple, tree_mat, TREE_FULL_M, 480.0, false, false)
	_mmi_tree_shadows = _make_mmi("MedianTreeShadows", simple, tree_mat, 0.0, 260.0, true, false)
	_mmi_tree_shadows.shadow_only = true
	_signal_mat = ShaderMaterial.new()
	_signal_mat.shader = load("res://game/shaders/traffic_light.gdshader") as Shader
	_mmi_signals = _make_mmi("TrafficLights", _build_traffic_light(), _signal_mat, 0.0, 320.0, false, false)
	var owner_sign: ArrayMesh = OwnerModels.item_mesh("vehicles/TrafficSign1.glb", 0.0, 1.0, true)
	_sign_mat = ShaderMaterial.new()
	_sign_mat.shader = load("res://game/shaders/sign.gdshader") as Shader
	_mmi_signs = _make_mmi("StopSigns", owner_sign if owner_sign != null else StreetStyle.stop_sign(_look), _sign_mat, 0.0, 260.0, false, false)
	var owner_bench: ArrayMesh = _owner_prop_mesh_for_look(_look)
	_mmi_props = _make_mmi("StreetProps", owner_bench if owner_bench != null else StreetStyle.bench_and_bin(_look), null if owner_bench != null else vcol_mat, 0.0, 90.0, false, false)
	var owner_shelter: ArrayMesh = OwnerModels.item_mesh("street_items/bus_stop.glb", 0.0, 1.0, true)
	_mmi_shelters = _make_mmi("BusShelters", owner_shelter if owner_shelter != null else StreetStyle.bus_shelter(_look), null if owner_shelter != null else vcol_mat, 0.0, 200.0, false, false)
	_mmi_rails = _make_mmi("KerbRails", StreetStyle.railing(_look), vcol_mat, 0.0, 220.0, false, false)
	var owner_bin: ArrayMesh = OwnerModels.item_mesh("street_items/bin.glb", 0.0, 1.0, true)
	_mmi_bins = _make_mmi("StreetBins", owner_bin if owner_bin != null else StreetStyle.bench_and_bin(_look), null if owner_bin != null else vcol_mat, 0.0, 70.0, false, false)
	var owner_hydrant: ArrayMesh = OwnerModels.item_mesh("street_items/fire_hydrant.glb", 0.0, 1.0, true)
	_mmi_hydrants = _make_mmi("FireHydrants", owner_hydrant if owner_hydrant != null else StreetStyle.bench_and_bin(_look), null if owner_hydrant != null else vcol_mat, 0.0, 60.0, false, false)
	var owner_planter: ArrayMesh = OwnerModels.item_mesh("decorations/flower_bed_01_near.glb", 0.0, 1.0, true)
	_mmi_planters = _make_mmi("StreetPlanters", owner_planter if owner_planter != null else StreetStyle.bench_and_bin(_look), null if owner_planter != null else vcol_mat, 0.0, 70.0, false, false)
	var owner_rack: ArrayMesh = OwnerModels.item_mesh("street_items/bicycle_rack.glb", 0.0, 1.0, true)
	_mmi_bike_racks = _make_mmi("BicycleRacks", owner_rack if owner_rack != null else StreetStyle.bench_and_bin(_look), null if owner_rack != null else vcol_mat, 0.0, 60.0, false, false)
	var owner_cafe: ArrayMesh = OwnerModels.item_mesh("street_items/cafe_table_umbrella.glb", 0.0, 1.0, true)
	_mmi_cafes = _make_mmi("CafeTables", owner_cafe if owner_cafe != null else StreetStyle.bench_and_bin(_look), null if owner_cafe != null else vcol_mat, 0.0, 70.0, false, false)
	var owner_stall: ArrayMesh = OwnerModels.item_mesh("decorations/market_stall_01_near.glb", 0.0, 1.0, true)
	_mmi_stalls = _make_mmi("MarketStalls", owner_stall if owner_stall != null else StreetStyle.bench_and_bin(_look), null if owner_stall != null else vcol_mat, 0.0, 70.0, false, false)
	var owner_fountain: ArrayMesh = OwnerModels.item_mesh("street_items/round_fountain.glb", 0.0, 1.0, true)
	_mmi_fountains = _make_mmi("RoundFountains", owner_fountain if owner_fountain != null else StreetStyle.bench_and_bin(_look), null if owner_fountain != null else vcol_mat, 0.0, 160.0, false, false)

	# The same models as the cars that drive, with their lights off.
	var car_mat: ShaderMaterial = ShaderMaterial.new()
	car_mat.shader = load("res://game/shaders/vehicle.gdshader") as Shader
	for body: int in PARKED_BODIES:
		var near: ChunkedMultiMesh = _make_mmi("ParkedCars_%d" % body, VehicleModels.get_mesh(body as VehicleModels.Body, 0), car_mat, 0.0, PARKED_FULL_M, false, true)
		var far: ChunkedMultiMesh = _make_mmi("ParkedCarsFar_%d" % body, VehicleModels.get_mesh(body as VehicleModels.Body, 1), car_mat, PARKED_FULL_M, 320.0, false, true)
		_mmi_parked.append([near, far])

	for i: int in range(4):
		var l: OmniLight3D = OmniLight3D.new()
		l.name = "NearLamp_%d" % i
		l.light_color = Color(1.0, 0.80, 0.45)
		l.light_energy = 1.6
		l.omni_range = 20.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_near_lights.append(l)


func _owner_prop_mesh_for_look(look: String) -> ArrayMesh:
	if _owner_props_meshes.has(look):
		return _owner_props_meshes[look] as ArrayMesh
	var base: ArrayMesh = OwnerModels.item_mesh("street_items/bench.glb", 0.0, 1.0, true)
	if base == null:
		return null
	var copy: ArrayMesh = base.duplicate() as ArrayMesh
	_owner_props_meshes[look] = copy
	return copy


func _make_mmi(n: String, mesh: Mesh, mat: Material, v0: float, v1: float, shad: bool, use_col: bool) -> ChunkedMultiMesh:
	var c: ChunkedMultiMesh = ChunkedMultiMesh.create(n, mesh, mat, v0, v1, shad, use_col)
	add_child(c)
	return c


func _build_lamp_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel: Color = Color(0.22, 0.24, 0.26)
	_box(st, Vector3(0.0, 2.25, 0.0), Vector3(0.14, 4.5, 0.14), steel)
	_box(st, Vector3(0.0, 4.45, -0.52), Vector3(0.10, 0.10, 1.05), steel)
	_box(st, Vector3(0.0, 4.45, -0.95), Vector3(0.50, 0.12, 0.34), steel.darkened(0.12))
	_box(st, Vector3(0.0, 0.2, 0.0), Vector3(0.28, 0.4, 0.28), steel.darkened(0.15))
	st.generate_normals()
	return st.commit()


func _build_traffic_light() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dk: Color = Color(0.18, 0.20, 0.22)
	st.set_uv(Vector2.ZERO)
	_box(st, Vector3(0.0, 2.3, 0.0), Vector3(0.14, 4.6, 0.14), dk)
	_box(st, Vector3(0.0, 4.5, -0.95), Vector3(0.12, 0.12, 1.9), dk)
	_box(st, Vector3(0.0, 4.2, -1.65), Vector3(0.28, 1.06, 0.36), Color(0.12, 0.12, 0.13))
	var lamps: Array[Color] = [Color(0.95, 0.16, 0.10), Color(1.0, 0.66, 0.10), Color(0.16, 0.88, 0.36)]
	for i: int in range(3):
		st.set_uv(Vector2(float(i + 1), 0.0)) # tells the shader which lamp this is
		_box(st, Vector3(-0.16, 4.52 - 0.32 * float(i), -1.65), Vector3(0.10, 0.24, 0.24), lamps[i])
	st.generate_normals()
	return st.commit()





static func _box(st: SurfaceTool, center: Vector3, sz: Vector3, col: Color) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	var c000: Vector3 = center + Vector3(-hx, -hy, -hz)
	var c100: Vector3 = center + Vector3(hx, -hy, -hz)
	var c101: Vector3 = center + Vector3(hx, -hy, hz)
	var c001: Vector3 = center + Vector3(-hx, -hy, hz)
	var c010: Vector3 = center + Vector3(-hx, hy, -hz)
	var c110: Vector3 = center + Vector3(hx, hy, -hz)
	var c111: Vector3 = center + Vector3(hx, hy, hz)
	var c011: Vector3 = center + Vector3(-hx, hy, hz)
	_quad(st, c010, c110, c111, c011, col) # top
	_quad(st, c011, c111, c101, c001, col.darkened(0.06)) # +Z
	_quad(st, c110, c010, c000, c100, col.darkened(0.06)) # -Z
	_quad(st, c111, c110, c100, c101, col.darkened(0.10)) # +X
	_quad(st, c010, c011, c001, c000, col.darkened(0.10)) # -X


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	st.set_color(col); st.add_vertex(a)
	st.set_color(col); st.add_vertex(b)
	st.set_color(col); st.add_vertex(c)
	st.set_color(col); st.add_vertex(a)
	st.set_color(col); st.add_vertex(c)
	st.set_color(col); st.add_vertex(d)
