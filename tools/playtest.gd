extends SceneTree
## Plays 10 years the way a careful new player would (only player commands, default money and locked milestones) and prints a
## yearly table. Run: godot --headless --path . --script res://tools/playtest.gd

const BLOCK_W: int = 13
const BLOCK_H: int = 5
const ORIGIN: Vector2i = Vector2i(20, 20)
const COLUMNS: int = 7

var world: SimWorld
var blocks: int = 0
var service_blocks: int = 0
var built: Dictionary = {}
var _used: Dictionary = {}


func _init() -> void:
	world = SimWorld.new(42, 128, 128)
	world.terrain.heights.fill(2.0)
	print("| Year | Pop | Jobs | R C I bars | Funds | Net/mo | Power | Water | Abandoned | Milestone | Unemployed, problems |")
	print("|---:|---:|---:|---|---:|---:|---|---|---:|---|---|")
	_add_block(Zones.Type.RESIDENTIAL_LOW)
	_add_block(Zones.Type.INDUSTRIAL_LOW, true)
	_add_block(Zones.Type.COMMERCIAL_LOW)
	world.command_bus.place_service(ORIGIN + Vector2i(-2, 0), "coal_plant")
	world.command_bus.place_service(ORIGIN + Vector2i(-1, 3), "water_tower")
	for month: int in range(1, 121):
		world.tick(30)
		if OS.get_environment("MONTHLY") != "" and month <= 24:
			_print_row("m%d" % month)
		_manage()
		if month % 12 == 0:
			_print_row(str(month / 12))
	quit(0)


## One decision a month: utilities first, then services, then a new block where demand is highest.
func _manage() -> void:
	var utilities: UtilitiesSystem = world.utilities
	var power: Dictionary = utilities.get_balance(world, "power_plant")
	if float(power["use"]) > float(power["supply"]) * 0.8:
		if _place_in_service_block("gas_plant") or _place_in_service_block("coal_plant"):
			return
	var water: Dictionary = utilities.get_balance(world, "water_source")
	if float(water["use"]) > float(water["supply"]) * 0.8 and _place_in_service_block("water_tower"):
		return
	if world.budget.last_net > 150:
		for id: String in ["park", "police_station", "fire_station", "elementary_school", "health_clinic"]:
			var wanted: int = 1 + world.demand_model.pop_total / (400 if id == "park" else 1500)
			if int(built.get(id, 0)) < wanted and _place_service_near_homes(id):
				built[id] = int(built.get(id, 0)) + 1
				return
	if world.funds < 4000 or blocks >= 60:
		return
	var demand: DemandModel = world.demand_model
	var best: float = maxf(demand.bar_r, maxf(demand.bar_c, demand.bar_i))
	if best < 0.1:
		return
	var density: String = "LOW"
	if world.milestones.is_unlocked("zone_medium") and blocks % 2 == 0:
		density = "MEDIUM"
	if world.milestones.is_unlocked("zone_high") and blocks % 3 == 0:
		density = "HIGH"
	var category: String = "RESIDENTIAL"
	if best == demand.bar_i:
		category = "INDUSTRIAL"
	elif best == demand.bar_c:
		category = "COMMERCIAL"
	_add_block(int(Zones.Type["%s_%s" % [category, density]]), category == "INDUSTRIAL")


var _next_col: Array[int] = [0, 0]


## Homes and shops fill the north half, industry the far south so its smoke stays away.
func _add_block(zone: int, far: bool = false) -> void:
	var half: int = 1 if far else 0
	var slot: int = _next_col[half]
	_next_col[half] += 1
	var row: int = slot / COLUMNS + (12 if far else 0)
	var o: Vector2i = ORIGIN + Vector2i((slot % COLUMNS) * BLOCK_W, row * BLOCK_H)
	if o.y + BLOCK_H >= world.height:
		return
	world.command_bus.place_road(ORIGIN, Vector2i(ORIGIN.x, o.y), "street")
	world.command_bus.place_road(Vector2i(ORIGIN.x, o.y), o + Vector2i(BLOCK_W, 0), "street")
	world.command_bus.zone_area(Rect2i(o + Vector2i(1, 1), Vector2i(BLOCK_W - 3, BLOCK_H - 1)), zone)
	blocks += 1


func _place_in_service_block(id: String) -> bool:
	var o: Vector2i = Vector2i(ORIGIN.x - 2 - 3 * (service_blocks / 30), ORIGIN.y + 5 + (service_blocks % 30) * 2)
	if not world.command_bus.place_service(o, id):
		return false
	service_blocks += 1
	return true


## Services go in the strip kept free at the end of each row, walking down the rows so every one gets covered.
func _place_service_near_homes(id: String) -> bool:
	for row: int in range(12):
		for col: int in range(COLUMNS):
			var o: Vector2i = ORIGIN + Vector2i((col + 1) * BLOCK_W - 2, row * BLOCK_H + 1)
			var o2: Vector2i = o + Vector2i(0, 2)
			var key: Vector2i = Vector2i(col, row)
			if (col + row * 2 + id.length()) % 3 == 0 and not _used.has(key) and world.road_graph.has_road(o + Vector2i(0, -1)):
				if world.command_bus.place_service(o, id) or world.command_bus.place_service(o2, id):
					_used[key] = true
					return true
	return false


func _print_row(label: String) -> void:
	var abandoned: int = 0
	var problems: Dictionary = {}
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var o: Vector2i = b["origin"] as Vector2i
		if bool(b.get("abandoned", false)):
			abandoned += 1
		for p: String in (world.get_building_inspection(o.x, o.y).get("problems", []) as Array):
			problems[p] = int(problems.get(p, 0)) + 1
	var d: DemandModel = world.demand_model
	var power: Dictionary = world.utilities.get_balance(world, "power_plant")
	var water: Dictionary = world.utilities.get_balance(world, "water_source")
	print("| %s | %d | %d | %.1f %.1f %.1f | $%d | $%d | %d/%d | %d/%d | %d of %d | %s | %s |" % [
		label, d.pop_total, d.jobs_c + d.jobs_i, d.bar_r, d.bar_c, d.bar_i, world.funds, world.budget.last_net,
		int(power["use"]), int(power["supply"]), int(water["use"]), int(water["supply"]),
		abandoned, world.buildings.size(), world.milestones.current_name, ("%d%% " % roundi(100.0 * float(world.traffic.unemployed_workers) / maxf(1.0, float(world.traffic.total_workers)))) + (str(problems) if not problems.is_empty() else "None")])
