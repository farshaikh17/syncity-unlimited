extends SceneTree
## Long balance check of the supply chains on a played city (make one with tools/playtest.gd -- /tmp/played_city.json).
## Builds mines, wells and the three plants on rich land, then runs YEARS years and prints a yearly table of what is made, what is
## in stock and what the chain costs and earns. Then it builds a Fusion Plant, a Skyspire section and the Crown Tower from the stock.
## Run: godot --headless --path . --script res://tools/chain_balance.gd [-- <city file>]

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var world: SimWorld = SaveLoad.load_from_file(args[0] if args.size() > 0 else "/tmp/played_city.json")
	if world == null:
		print("no city")
		quit(1)
		return
	world.milestones.unlock_all()
	var years: int = int(OS.get_environment("YEARS")) if OS.has_environment("YEARS") else 10
	var dep: ResourceSystem = world.deposits
	dep.ensure()
	world.funds = maxi(world.funds, 400000)
	# Rich land in a free corner, then the buildings on it
	var spot: Vector2i = Vector2i(world.width - 40, world.height - 40)
	for k: String in ["coal", "ore", "oil"]:
		dep.paint(k, spot + Vector2i(["coal", "ore", "oil"].find(k) * 12, 0), 6, float(OS.get_environment("RICH")) if OS.has_environment("RICH") else 200.0)
	var placed: Array[String] = []
	var plan: Array = [["coal_mine", 0, 0], ["ore_mine", 12, 0], ["oil_well", 24, 0], ["oil_well", 24, 3], ["oil_well", 24, 6], ["steel_mill", 0, 12], ["plastics_plant", 12, 12], ["electronics_factory", 24, 12]]
	for p: Array in plan:
		var ok: bool = world.command_bus.place_service(spot + Vector2i(int(p[1]), int(p[2])), str(p[0]))
		placed.append("%s %s" % [str(p[0]), "ok" if ok else "REFUSED: " + world.last_action_error])
	print("Built: ", ", ".join(placed))
	print("| Year | Funds | Steel made/mo | Plastics | Electronics | Stock steel/plastics/electronics | Coal/ore/oil/gas stock | Chain upkeep+fuel/mo |")
	print("|---:|---:|---:|---:|---:|---|---|---:|")
	var funds0: int = world.funds
	var best: Dictionary = {}
	for y: int in range(1, years + 1):
		world.tick(360)
		for k: String in ResourceSystem.GOODS:
			best[k] = maxi(int(best.get(k, 0)), int(dep.made_last[k]))
		print("| %d | $%d | %d | %d | %d | %d / %d / %d | %d / %d / %d / %d | $%d |" % [y, world.funds, int(dep.made_last["steel"]), int(dep.made_last["plastics"]), int(dep.made_last["electronics"]),
			int(dep.stock["steel"]), int(dep.stock["plastics"]), int(dep.stock["electronics"]), int(dep.stock["coal"]), int(dep.stock["ore"]), int(dep.stock["oil"]), int(dep.stock["gas"]), dep.upkeep_last])
	print("Funds change over the run: $%d" % (world.funds - funds0))
	# What the big buildings cost in goods, and how many months of the best month's output that is.
	for id: String in ["fusion_plant", "skyspire", "holo_plaza", "crown_tower", "sun_pyramid"]:
		var def: Dictionary = world.utilities.get_def(id) if world.utilities.has_def(id) else world.services.get_def(id)
		var need: Dictionary = def.get("materials", {}) as Dictionary
		var months: float = 0.0
		for k_v: Variant in need.keys():
			var rate: float = maxf(1.0, float(best.get(str(k_v), 0)))
			months = maxf(months, float(need[k_v]) / rate)
		print("%s needs %s: about %.1f months of the best month's output, bill if the stock is empty $%d" % [id, str(need), months, dep.materials_bill(world, def)])
	quit()
