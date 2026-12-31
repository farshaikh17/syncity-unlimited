extends RefCounted
## Rename through the actual World / Districts page without losing the painted area or settings.

static func run(check: Callable) -> void:
	var world := SimWorld.new(42, 32, 32)
	var districts: DistrictsSystem = world.wide.districts
	var id: int = districts.create("North")
	var other: int = districts.create("South")
	districts.paint(Rect2i(3, 3, 2, 2), id)
	districts.set_kind(id, "park")
	var tools := WorldTools.new()
	tools.setup(world, null)
	var view := DistrictView.new()
	view.setup(world)
	var weather := WeatherView.new()
	var panel := WorldPanel.new()
	panel.setup(world, tools, view, weather)
	panel.show_page("Districts")
	panel._selected_district = id
	panel._fill_districts()
	var box: VBoxContainer = panel._tab_boxes["Districts"]
	var edit: LineEdit = box.find_child("DistrictName%d" % id, true, false)
	var button: Button = box.find_child("RenameDistrict%d" % id, true, false)
	var feedback: Label = box.find_child("DistrictFeedback%d" % id, true, false)
	var title: Label = box.find_child("SelectedDistrictTitle", true, false)
	check.call(edit != null and button != null, "World / Districts has an actual name field and Rename button")
	edit.text = "   "
	button.pressed.emit()
	check.call(districts.districts[id]["name"] == "North" and feedback.text.contains("non-empty"), "Blank name is refused with plain feedback")
	edit.text = "  Market Square  "
	button.pressed.emit()
	check.call(districts.districts[id]["name"] == "Market Square" and edit.text == "Market Square", "Rename button saves the trimmed name")
	check.call(feedback.text.contains("Name saved") and title.text == "Settings for Market Square", "Confirmation and selected heading update immediately")
	check.call(districts.district_at(Vector2i(3, 3)) == id and districts.tile_count(id) == 4 and districts.districts[id]["kind"] == "park" and districts.districts[other]["name"] == "South", "Rename keeps the district's area, kind, ID and other names")
	view._rebuild()
	var map_names: Array[String] = []
	for label: Node in view._labels.get_children():
		map_names.append((label as Label3D).text)
	check.call(map_names.has("Market Square"), "Map label uses the actual saved name")
	edit.text = "Harbour"
	edit.text_submitted.emit(edit.text)
	check.call(districts.districts[id]["name"] == "Harbour", "Enter submits the name as well")
	edit.text = "Draft only"
	edit.focus_exited.emit()
	check.call(districts.districts[id]["name"] == "Harbour", "Clicking away does not accidentally rename a district")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	check.call(loaded.wide.districts.districts[id]["name"] == "Harbour" and loaded.wide.districts.district_at(Vector2i(3, 3)) == id, "Saved renamed district reloads with its original tiles")
	var changes: Array[int] = [0]
	districts.districts_changed.connect(func() -> void: changes[0] += 1)
	districts.rename(id, "Harbour")
	check.call(changes[0] == 0, "Submitting an unchanged name avoids a redundant map rebuild")
	panel.free()
	weather.free()
	view.free()
	tools.free()
