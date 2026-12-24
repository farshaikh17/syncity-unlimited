class_name ShowcaseBlock
extends RefCounted
## Visual review fixture only. A fixed 80 x 48 m block uses real production
## roads, lots, building definitions, theme selection, park and forest.
## No player save or simulation rule is changed.

const ORIGIN: Vector2i = Vector2i(59, 61)
const SIZE: Vector2i = Vector2i(10, 6)
const STREET_Y: int = 2
const PLOTS: Array[Array] = [
	["res_l_t1_1x1", Vector2i(0, 1)],
	["res_l_t1_1x1", Vector2i(1, 1)],
	["res_l_t1_2x2", Vector2i(2, 0)],
	["res_l_t2_2x2", Vector2i(4, 0)],
	["res_l_t2_2x2", Vector2i(8, 0)],
	["com_l_t1_2x2", Vector2i(0, 3)],
	["com_m_t1_2x2", Vector2i(2, 3)],
	["res_m_t1_2x2", Vector2i(4, 3)],
	["res_m_t3_3x3", Vector2i(6, 3)],
	["com_l_t1_1x1", Vector2i(9, 3)],
]
const PARK: Vector2i = Vector2i(6, 1)
# Six explicit grove tiles (the production nature view places up to four
# mixed trees per tile), separate from the houses, road and park service.
const GROVES: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(6, 0),
	Vector2i(7, 0), Vector2i(7, 1), Vector2i(9, 5),
]


static func build(theme: String = "european") -> SimWorld:
	var w: SimWorld = SimWorld.new(2026, 128, 128)
	w.milestones.unlock_all()
	w.wide.weather.enabled = false
	w.funds = 5000000
	ShowcaseBuilder._sculpt_terrain(w)
	# Level the actual site and a small apron, avoiding foundation steps
	# between identical captures while leaving surrounding hills untouched.
	var apron: Rect2i = Rect2i(ORIGIN, SIZE).grow(4)
	for y: int in range(apron.position.y, apron.end.y + 1):
		for x: int in range(apron.position.x, apron.end.x + 1):
			w.terrain.set_corner_height(x, y, 2.4)
	w.wide.set_city_theme(w, theme)
	var start: Vector2i = ORIGIN + Vector2i(-3, STREET_Y)
	var end: Vector2i = ORIGIN + Vector2i(SIZE.x + 2, STREET_Y)
	w.command_bus.place_road(start, end, "road")
	w.command_bus.place_service(ORIGIN + PARK, "park")
	for plot: Array in PLOTS:
		_place_plot(w, str(plot[0]), plot[1] as Vector2i)
	for grove: Vector2i in GROVES:
		w.wide.set_forest(ORIGIN + grove, true)
	w.cheats.set_flag(w, "unlimited_power", true)
	w.cheats.set_flag(w, "unlimited_water", true)
	w.services.recompute(w)
	w.traffic.step(w)
	w.demand_model.recompute(w.buildings, w.tuning)
	return w


## Fixture only: create the exact lot sizes rather than allowing random growth
## to change the shape between a before picture and its after picture.
static func _place_plot(w: SimWorld, id: String, local: Vector2i) -> void:
	var d: Dictionary = w.building_registry.get_def(id)
	var size: Array = d["size"]
	var rect: Rect2i = Rect2i(ORIGIN + local, Vector2i(int(size[0]), int(size[1])))
	var zone: int = (int(d["zone_cat"]) - 1) * 3 + int(d["density"])
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			w.zone_layer.set_value(x, y, float(zone))
	var facing: Vector2i = Vector2i(0, 1 if local.y < STREET_Y else -1)
	w.lot_subdivider._create_lot(rect, zone, ORIGIN + Vector2i(local.x, STREET_Y), facing)
	var lot: Dictionary = w.lot_subdivider.get_lot_at(rect.position.x, rect.position.y)
	w.spawn_building(int(lot["id"]), d, false)


static func shots(tile_size: float) -> Array[Dictionary]:
	var center: Vector3 = Vector3((ORIGIN.x + SIZE.x * 0.5) * tile_size, 6.0, (ORIGIN.y + STREET_Y + 0.5) * tile_size)
	var list: Array[Dictionary] = []
	for angle: Array in [
		["block_close", 60.0, -25.0, 18.0, 0.50],
		["block_reverse", 60.0, 155.0, 18.0, 0.50],
		["block_normal", 150.0, -35.0, 36.0, 0.50],
		["block_far", 320.0, -35.0, 44.0, 0.50],
		["block_evening", 90.0, -35.0, 25.0, 0.73],
		["block_night", 90.0, -35.0, 25.0, 0.04],
	]:
		list.append({"name": angle[0], "focus": center, "dist": angle[1], "yaw": angle[2],
			"pitch": angle[3], "time": angle[4], "ui": false, "info": InfoViewOverlay.ViewMode.NONE})
	# Keep the original six block cameras unchanged for repeat comparisons.
	for closeup: Array in [
		["block_house_detail", Vector2(3.0, 1.5), -65.0],
		["block_shop_detail", Vector2(3.0, 3.0), 115.0],
	]:
		var point: Vector2 = Vector2(ORIGIN) + (closeup[1] as Vector2)
		list.append({"name": closeup[0], "focus": Vector3(point.x * tile_size, 5.0, point.y * tile_size),
			"dist": 25.0, "yaw": closeup[2], "pitch": 12.0, "time": 0.50,
			"ui": false, "info": InfoViewOverlay.ViewMode.NONE})
	# A pedestrian-eye shot along the centre of the street, between the
	# pavements so that both elevations stay readable in the same frame.
	list.append({"name": "block_street_level", "focus": Vector3(center.x, 4.1, center.z),
		"dist": 32.0, "yaw": -90.0, "pitch": 0.0, "time": 0.50,
		"ui": false, "info": InfoViewOverlay.ViewMode.NONE})
	var specimen: Vector2 = (Vector2(ORIGIN + Vector2i(6, 3)) + Vector2(1.5, 1.5)) * tile_size
	list.append({"name": "block_apartment_front", "focus": Vector3(specimen.x, 13.4, specimen.y - 6.0),
		"dist": 36.0, "yaw": -106.0, "pitch": -15.0, "time": 0.50, "ui": false, "info": InfoViewOverlay.ViewMode.NONE})
	list.append({"name": "block_apartment_roof", "focus": Vector3(specimen.x, 21.0, specimen.y),
		"dist": 43.0, "yaw": -25.0, "pitch": 31.0, "time": 0.50, "ui": false, "info": InfoViewOverlay.ViewMode.NONE})
	return list
