class_name VehiclePanel
extends CanvasLayer
## A clicked car or truck: who is driving, where from and where to. Derived from the city's buildings, so nothing is stored per person.

const FIRST: Array[String] = ["Aarav", "Meera", "Liam", "Sofia", "Noah", "Priya", "Emma", "Rohan", "Lucas", "Ananya", "Mia", "Karan", "Hugo", "Isha", "Oliver", "Zara", "Arjun", "Chloe", "Ethan", "Nina", "Vikram", "Lena", "Mateo", "Tara"]
const LAST: Array[String] = ["Sharma", "Rossi", "Miller", "Kapoor", "Novak", "Singh", "Garcia", "Bennett", "Iyer", "Fischer", "Patel", "Dubois", "Reyes", "Khan", "Larsen", "Mehta", "Walker", "Costa", "Nair", "Hughes"]
const WEALTH: Array[String] = ["", "modest", "comfortable", "wealthy"]

var _world: SimWorld
var _sampler: CarSampler
var _camera: CameraRig
var _panel: PanelContainer
var _title: Label
var _body: Label
var _follow_btn: Button
var _selected: int = -1
var following: bool = false


func setup(p_world: SimWorld, p_sampler: CarSampler, p_camera: CameraRig) -> void:
	_world = p_world
	_sampler = p_sampler
	_camera = p_camera
	if _panel == null:
		_build_ui()
	_close()


func show_vehicle(i: int) -> void:
	if _world == null or _sampler == null:
		return
	var trip: Dictionary = _sampler.car_trip(i)
	if trip.is_empty():
		return
	_selected = i
	var info: Dictionary = describe(_world, trip)
	_title.text = str(info["title"])
	_body.text = str(info["text"])
	_panel.visible = true
	_set_follow(false)


## The text for a trip. Static so it can be tested without any screen.
static func describe(world: SimWorld, trip: Dictionary) -> Dictionary:
	var tiles: Array[Vector2i] = trip["tiles"] as Array[Vector2i]
	if tiles.size() < 2:
		return {"title": "Vehicle", "text": "Not going anywhere right now."}
	var from_b: Dictionary = _building_near(world, tiles[0])
	var to_b: Dictionary = _building_near(world, tiles[tiles.size() - 1])
	var minutes: float = float(tiles.size()) * world.terrain.tile_size / 1000.0 / 30.0 * 60.0
	var seed_v: int = absi(int(trip["seed"]))
	if int(trip["body"]) == VehicleModels.Body.TRUCK:
		var gates: Array[Vector2i] = Freight.ways_out(world)
		var from_away: bool = gates.has(tiles[0])
		var to_away: bool = gates.has(tiles[tiles.size() - 1])
		var job: String = "Takes goods out of the city to sell." if to_away else ("Brings in goods the city does not make." if from_away else "Carries goods to the shops.")
		return {"title": "Delivery truck", "text": "From: %s\nTo: %s\nTrip: about %d min\n%s" % [_way_out(world, tiles[0]) if from_away else _place(from_b), _way_out(world, tiles[tiles.size() - 1]) if to_away else _place(to_b), maxi(1, roundi(minutes)), job]}
	if int(trip["body"]) == VehicleModels.Body.BUS:
		return {"title": "City bus", "text": "From: %s\nTo: %s\nTrip: about %d min" % [_place(from_b), _place(to_b), maxi(1, roundi(minutes))]}
	var who: String = "%s %s" % [FIRST[seed_v % FIRST.size()], LAST[(seed_v / 7) % LAST.size()]]
	var vehicle: String = str(VehicleModels.Body.keys()[int(trip["body"])]).capitalize()
	var errand: bool = bool(trip.get("errand", false))
	var now: String = "home" if bool(trip.get("homeward", false)) else ("there" if errand else "to work")
	return {"title": who, "text": "Drives %s %s\nHome: %s\n%s: %s\nTrip: about %d min\nNow on the way %s" % ["an" if vehicle.to_lower()[0] in "aeiou" or vehicle.to_upper() == "SUV" else "a", "SUV" if vehicle.to_upper() == "SUV" else vehicle.to_lower(), _place(from_b), "Shop or school" if errand else "Work", _place(to_b), maxi(1, roundi(minutes)), now]}


static func _building_near(world: SimWorld, road_tile: Vector2i) -> Dictionary:
	for r: int in range(1, 4):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var b: Dictionary = world.get_building_at(road_tile.x + dx, road_tile.y + dy)
				if not b.is_empty():
					return b
	return {}


static func _way_out(world: SimWorld, tile: Vector2i) -> String:
	return Freight.hub_name(world, tile)


static func _place(b: Dictionary) -> String:
	if b.is_empty():
		return "somewhere out of town"
	var cat: int = int(b["zone_cat"])
	var kind: String = "a home" if cat == Zones.Category.RESIDENTIAL else ("a shop or office" if cat == Zones.Category.COMMERCIAL else "a factory")
	return str(b.get("name", kind))


func is_open() -> bool:
	return _panel != null and _panel.visible and visible


func is_following() -> bool:
	return following and _selected >= 0


## Called every frame while following: the camera stays over the vehicle.
func update_follow() -> void:
	if not visible or not is_following() or _sampler == null or _selected >= _sampler.get_car_count():
		return
	_camera.look_at_point(_sampler.get_car_position(_selected))


func _set_follow(on: bool) -> void:
	following = on
	if on and _selected >= 0:
		_camera.look_at_point(_sampler.get_car_position(_selected), 50.0)
	if _follow_btn != null:
		_follow_btn.text = "Stop following" if on else "Follow"


func close() -> void:
	_close()


func _close() -> void:
	_selected = -1
	following = false
	if _panel != null:
		_panel.visible = false


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_right = -12.0
	_panel.offset_bottom = -100.0 # above the desk
	_panel.custom_minimum_size = Vector2(300, 0)
	add_child(_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SPACE_6)
	_panel.add_child(box)
	_title = UiTheme.label("", UiTheme.FONT_TITLE_SMALL)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vehicle_head: HBoxContainer = HBoxContainer.new()
	vehicle_head.add_child(_title)
	var close_vehicle: Button = UiTheme.close_button(_close)
	vehicle_head.add_child(close_vehicle)
	box.add_child(vehicle_head)
	WheelStyle.band_header(vehicle_head, _title, close_vehicle)
	_body = UiTheme.label("", UiTheme.FONT_SMALL, UiTheme.MUTED)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(280, 0)
	box.add_child(_body)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.SPACE_8)
	box.add_child(row)
	_follow_btn = UiTheme.button("Follow", func() -> void: _set_follow(not following), "The camera stays with this vehicle")
	row.add_child(_follow_btn)

## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel
