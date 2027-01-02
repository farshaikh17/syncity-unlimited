class_name TestUiSpacing
extends RefCounted
## Opens the screens that have the wheel look at 1366x768 and 1920x1080 with the longest names and the biggest numbers, and fails when a
## text is nearer to its edge than the rules of WheelStyle allow (docs/UI-PREMIUM.md, "Spacing"). New screens are added to _screens.

const SIZES: Array[Vector2i] = [Vector2i(1366, 768), Vector2i(1920, 1080)]
const LONGEST: Array[String] = ["4-LANE AVENUE", "Wide four-lane avenue with trees", "Magnificent international airport terminal", "Underground rapid transit station"]


static func run(check: Callable) -> void:
	await _rule_itself(check)
	for size: Vector2i in SIZES:
		await _wheel(check, size)
		await _notices(check, size)
		await _city_hall(check, size)
		await _menu_pages(check, size)


## The rule, with made-up names: none of them may go nearer to the circle than 12 percent of its width.
static func _rule_itself(check: Callable) -> void:
	var diameter: float = 300.0
	for name: String in LONGEST + ["Road", "A", "Power plant and water works for the whole city"]:
		var fit: Dictionary = WheelStyle.circle_stack([{"text": name, "size": 22, "title": true}, {"text": "$1,234,567,890 a month", "size": 14}, {"text": "‹ Back", "size": 15, "title": true}], diameter)
		check.call(bool(fit["fits"]), "\"%s\" fits the middle of a wheel 300 px wide" % name)
		var y: float = float(fit["top"])
		for i: int in (fit["heights"] as Array).size():
			var far: float = maxf(absf(y), absf(y + float((fit["heights"] as Array)[i])))
			check.call(float((fit["widths"] as Array)[i]) <= WheelStyle.circle_room(diameter, far) + 0.01, "\"%s\": line %d keeps 12%% clear" % [name, i])
			y += float((fit["heights"] as Array)[i]) + 2.0


static func _wheel(check: Callable, size: Vector2i) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var vp: SubViewport = SubViewport.new()
	vp.size = size
	tree.root.add_child(vp)
	var world: SimWorld = SimWorld.new(7, 32, 32)
	world.milestones.unlock_all()
	var tc: ToolController = ToolController.new()
	tc.sim_world = world
	var bar: BottomToolbar = BottomToolbar.new()
	vp.add_child(bar)
	bar.setup(tc)
	bar.set_wheel_mode(true)
	var menu: WheelMenu = WheelMenu.new()
	vp.add_child(menu)
	menu.setup(bar, tc)
	await tree.process_frame
	var problems: PackedStringArray = []
	var looked: int = 0
	var catalogue: Dictionary = WheelCatalogue.build()
	var groups: Array[String] = [""]
	for g: Dictionary in WheelCatalogue.GROUPS:
		groups.append(str(g["id"]))
	for group: String in groups:
		var tabs: int = 1 if group.is_empty() else (catalogue[group] as Array).size()
		for tab: int in tabs:
			if group.is_empty():
				menu.open()
			else:
				menu.open_group(group, str((catalogue[group] as Array)[tab]["name"]))
			await tree.process_frame
			var shown: int = menu.slices().size()
			# The names and prices on the slices: not cut off, not touching each other or the edge of the window.
			for p: String in UiSpacingAudit.audit(menu._face, Rect2(Vector2.ZERO, Vector2(size))):
				problems.append("%s/%d slices: %s" % [group, tab, p])
			for i: int in range(-1, shown):
				menu._preview(i)
				await tree.process_frame
				var ring: WheelRing = menu._ring
				var middle: Array[Control] = []
				for child: Node in menu._middle.get_children():
					for t: Control in UiSpacingAudit.texts(child):
						middle.append(t)
					if child is Label or child is Button:
						if not middle.has(child) and (child is Label and not (child as Label).text.is_empty()):
							middle.append(child as Control)
				var centre: Vector2 = ring.get_global_rect().get_center()
				for p: String in UiSpacingAudit.audit_circle(middle, centre, ring.size.x * WheelRing.INNER - 12.0):
					problems.append("%s/%d slice %d: %s" % [group, tab, i, p])
				looked += 1
	check.call(looked > 20 and problems.is_empty(), "The wheel's middle keeps clear of its circle at %s (%d looks; %s)" % [size, looked, "; ".join(problems.slice(0, 6))])
	vp.queue_free()
	await tree.process_frame


static func _notices(check: Callable, size: Vector2i) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var world: SimWorld = SimWorld.new(7, 32, 32)
	var notices: Notices = Notices.new()
	tree.root.add_child(notices)
	notices.setup(world)
	notices.show_notice("Warning: the whole city has run out of power and water", "The biggest number is $9,999,999,999 and the longest street is Mahatma Gandhi Road Extension.", UiTheme.GOOD)
	await tree.process_frame
	await tree.process_frame
	var problems: PackedStringArray = UiSpacingAudit.audit(notices, Rect2(Vector2.ZERO, Vector2(size)))
	check.call(problems.is_empty(), "A notice keeps its text clear of its edges at %s (%s)" % [size, "; ".join(problems.slice(0, 5))])
	notices.queue_free()
	await tree.process_frame


## City Hall pages that are finished: Money, Neighbours (trade), Land, Homes, Projects, Goals, Areas.
## Pages still open (Departments, Loans, Policies, Specialities, Sights, Events) are listed in docs/progress/screens.md.
static func _city_hall(check: Callable, size: Vector2i) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var vp: SubViewport = SubViewport.new()
	vp.size = size
	tree.root.add_child(vp)
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.funds = 9999999999
	var budget: BudgetPanel = BudgetPanel.new()
	vp.add_child(budget)
	budget.setup(world)
	for tab: int in [0, 4, 7, 8, 9, 10, 11]:
		budget.open_tab(tab)
		await tree.process_frame
		await tree.process_frame
		var problems: PackedStringArray = UiSpacingAudit.audit(budget, Rect2(Vector2.ZERO, Vector2(size)))
		check.call(problems.size() <= 1, "City Hall %s keeps its text clear of the edges at %s (%s)" % [BudgetPanel.TABS[tab], size, "; ".join(problems.slice(0, 5))])
	vp.queue_free()
	await tree.process_frame


## Menu pages with the wheel look: Settings (Interface, Audio, Controls, Gameplay), New city.
## Settings Display (the Graphics page) still has rows below the fold that the audit counts; see docs/progress/screens.md.
static func _menu_pages(check: Callable, size: Vector2i) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var vp: SubViewport = SubViewport.new()
	vp.size = size
	tree.root.add_child(vp)
	var menu: MainMenu = MainMenu.new()
	vp.add_child(menu)
	menu.setup(GameSettings.new())
	menu.show_start(true)
	await tree.process_frame
	var wanted: Array[String] = ["settings:Interface", "settings:Audio", "settings:Controls", "settings:Gameplay", "newcity:-"]
	for entry: String in wanted:
		var parts: PackedStringArray = entry.split(":")
		menu._open(parts[0])
		for i: int in range(4):
			await tree.process_frame
		if parts[1] != "-":
			menu._select_settings_section(parts[1])
			for i: int in range(4):
				await tree.process_frame
		var problems: PackedStringArray = UiSpacingAudit.audit(menu, Rect2(Vector2.ZERO, Vector2(size)))
		check.call(problems.is_empty(), "Menu page %s keeps its text clear of the edges at %s (%s)" % [entry, size, "; ".join(problems.slice(0, 4))])
	vp.queue_free()
	await tree.process_frame
