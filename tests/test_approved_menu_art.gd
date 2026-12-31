extends RefCounted
## Exercise the actual rail and drawer controls, not only the icon directory.

static func run(check: Callable) -> void:
	var tool := ToolController.new()
	tool.sim_world = SimWorld.new(42, 16, 16)
	tool.sim_world.milestones.unlock_all()
	var bar := BottomToolbar.new()
	bar.setup(tool)
	for group: Dictionary in BottomToolbar.DOCK_GROUPS:
		var button: Button = bar._category_buttons[str(group["id"])]
		var icon: ToolIcon = button.get_child(0).get_child(0) as ToolIcon
		var approved: String = MenuArt.rail_path(str(group["icon"]))
		if not approved.is_empty():
			check.call(icon.menu_texture != null and icon.menu_texture.resource_path == approved, "Rail uses approved X4B art: " + str(group["id"]))
		else:
			check.call(icon.menu_texture == null and icon.icon_id == str(group["icon"]), "Rail retains its original symbol when no approved icon exists")
		check.call(not (button.get_child(0).get_child(1) as Label).text.is_empty(), "Rail art keeps its text label")
	for category: String in ["roads", "homes", "shops", "industry", "dezone", "traffic", "transit"]:
		bar.open_category(category)
		for button: Button in bar._cards:
			var row: Dictionary = bar._cards[button]
			var id: String = CardPicture.id_of(row)
			var picture: CardPicture = button.get_child(0).get_child(0) as CardPicture
			if MenuArt.TOOLS.has(id):
				check.call(picture._approved_icon != null and picture._approved_icon.resource_path == MenuArt.approved_card_path(id), "Drawer loads the approved matching tool illustration: " + id)
				var rendered: String = "res://assets/cards/%s.png" % id
				if ResourceLoader.exists(rendered, "Texture2D"):
					check.call(picture._texture != null and picture._texture.resource_path == rendered, "Approved art preserves the actual model portrait: " + id)
				else:
					check.call(picture._texture == picture._approved_icon, "Approved art supplies a missing portrait: " + id)
			else:
				check.call(picture.has_picture(), "Other drawer rows retain their existing pictures: " + id)
	bar.open_tool("roads", "Avenue")
	check.call(tool.tool_state.road_type == "avenue", "New art does not change the actual Avenue tool")
	var building: CardPicture = CardPicture.create("police_station")
	check.call(building._texture != null and building._texture.resource_path == "res://assets/cards/police_station.png", "A real building model image is retained where available")
	building.free()
	var fallback: CardPicture = CardPicture.create("ramp")
	check.call(fallback.has_picture() and MenuArt.card_path("ramp") == "res://assets/cards/ramp.png", "Unmapped tools retain existing model or drawn icons")
	fallback.free()
	var ordinary: ToolIcon = ToolIcon.create("roads", 22.0)
	check.call(ordinary.menu_texture == null, "Non-rail HUD icons are unchanged")
	ordinary.free()
	check.call(MenuArt.texture("res://assets/icons/menu_x4b/not_present.png") == null, "Missing art is harmless")
	bar.free()
	tool.free()
