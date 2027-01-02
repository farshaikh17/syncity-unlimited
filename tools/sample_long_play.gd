extends SceneTree
## L27: unattended play of the actual shipped sample snapshots, without rebuilding or changing them.
## Run one city per process: godot --headless --path . --script res://tools/sample_long_play.gd -- residential

const SAMPLE_KINDS: Array[String] = ["residential", "medium", "large"]
const YEARS: int = 50


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 1 or not SAMPLE_KINDS.has(args[0]):
		push_error("Choose one sample: residential, medium or large.")
		quit(2)
		return
	var path: String = "res://assets/showcase/sample_%s.city" % args[0]
	if not FileAccess.file_exists(path):
		push_error("Missing shipped sample: " + path)
		quit(1)
		return
	var world: SimWorld = SaveLoad.load_from_file(path)
	if world == null:
		push_error("Cannot load shipped sample: " + path)
		quit(1)
		return
	var start: int = world.month_count
	var first_bankrupt: int = -1
	var first_empty: int = -1
	print("SAMPLE ", world.city_name, " starting month ", start, " people ", world.demand_model.pop_total, " funds ", world.funds)
	for month: int in range(1, YEARS * 12 + 1):
		world.tick(world.ticks_per_month)
		if world.month_count != start + month:
			push_error("Month did not advance correctly: expected %d, got %d" % [start + month, world.month_count])
			quit(1)
			return
		if first_bankrupt < 0 and world.budget.bankruptcy_triggered:
			first_bankrupt = month
			print("OBSERVATION: bankruptcy in month ", month)
		if first_empty < 0 and world.demand_model.pop_total <= 0:
			first_empty = month
			print("OBSERVATION: population reached zero in month ", month)
		if month % 12 == 0:
			print("YEAR ", month / 12, " people ", world.demand_model.pop_total, " funds ", world.funds, " buildings ", world.buildings.size())
		# Give the engine an idle frame between months, with no player input.
		await process_frame
	print("COMPLETED ", YEARS, " years; first bankruptcy month ", first_bankrupt, "; first empty month ", first_empty)
	quit(0)
