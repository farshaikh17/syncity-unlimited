class_name TestResearch
extends RefCounted
## Technology research (V3-700, V3-701): branches are researched over months at a
# research centre, costing money; cheats can unlock a branch or all of them.

static func _world(funds: int = 100000, pop: int = 9000) -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = funds
	world.demand_model.pop_total = pop
	return world


static func run(assert_fn: Callable) -> void:
	_loads(assert_fn)
	_start(assert_fn)
	_progress(assert_fn)
	_live_clock(assert_fn)
	_cheat(assert_fn)
	_gates(assert_fn)


static func _loads(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var r = world.research
	assert_fn.call(r.branches.has("nuclear") and r.branches.has("solar") and r.branches.has("wind") and r.branches.has("hydro") and r.branches.has("mining") and r.branches.has("oil") and r.branches.has("industry") and r.branches.has("water"), "Research: all eight branches load")
	assert_fn.call(not r.is_researched("nuclear"), "Research: nothing is researched at the start")
	assert_fn.call(r.researched_count() == 0, "Research: research count starts at zero")


static func _start(assert_fn: Callable) -> void:
	# Too small: nuclear opens at 8,000 people.
	var small: SimWorld = _world(100000, 1000)
	assert_fn.call(not small.research.start_research(small, "nuclear"), "Research: a small city cannot start nuclear")
	# Cannot afford it.
	var poor: SimWorld = _world(100, 9000)
	assert_fn.call(not poor.research.start_research(poor, "nuclear"), "Research: a city that cannot pay cannot start")
	# Unknown branch.
	var world: SimWorld = _world()
	assert_fn.call(not world.research.start_research(world, "no_such_branch"), "Research: an unknown branch cannot be started")
	# A valid start deducts the cost and sets the months left.
	assert_fn.call(world.research.start_research(world, "nuclear"), "Research: nuclear research can be started")
	assert_fn.call(world.funds == 100000 - 60000, "Research: starting nuclear deducts the cost (%d)" % world.funds)
	assert_fn.call(world.research.current_branch == "nuclear" and world.research.research_months_left == 6, "Research: nuclear takes six months")
	# Cannot start a second branch while one is running.
	assert_fn.call(not world.research.start_research(world, "solar"), "Research: only one branch at a time")


static func _progress(assert_fn: Callable) -> void:
	var world: SimWorld = _world(100000, 9000)
	world.research.start_research(world, "solar")  # 30000, four months
	assert_fn.call(world.funds == 70000, "Research: starting solar deducts the cost")
	for m: int in range(4):
		world.research.step_month(world)
	assert_fn.call(world.research.current_branch == "" and world.research.research_months_left == 0, "Research: current branch clears when finished")
	assert_fn.call(world.research.is_researched("solar"), "Research: solar is researched when finished")
	assert_fn.call(world.research.researched_count() == 1, "Research: one branch researched")


static func _cheat(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	assert_fn.call(world.research.unlock_branch(world, "wind"), "Research: cheat unlocks one branch")
	assert_fn.call(world.research.is_researched("wind"), "Research: the cheat branch is researched")
	assert_fn.call(not world.research.unlock_branch(world, "wind"), "Research: unlocking an already researched branch fails")
	world.research.unlock_all(world)
	assert_fn.call(world.research.researched_count() == world.research.branches.size(), "Research: unlock all researches every branch (%d)" % world.research.researched_count())
	for b: String in ["nuclear", "solar", "wind", "hydro", "mining", "oil", "industry", "water"]:
		assert_fn.call(world.research.is_researched(b), "Research: %s is researched after unlock all" % b)


static func _gates(assert_fn: Callable) -> void:
	var world: SimWorld = _world(100000, 9000)
	# After researching nuclear, fusion is flagged as unlocked.
	world.research.start_research(world, "nuclear")
	for m: int in range(6):
		world.research.step_month(world)
	assert_fn.call(world.research.is_researched("nuclear"), "Research: nuclear finishes")
	assert_fn.call(world.options.future == "now", "Research: nuclear opens futuristic buildings")


static func _live_clock(assert_fn: Callable) -> void:
	for sliced: bool in [false, true]:
		var world: SimWorld = _world()
		world.time_slice_monthly = sliced
		assert_fn.call(world.research.start_research(world, "solar"), "Solar research starts before advancing the city")
		world.tick(world.ticks_per_month)
		assert_fn.call(world.research.research_months_left == 3, "One city month advances the project once (sliced %s)" % sliced)
		var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
		loaded.time_slice_monthly = sliced
		loaded.tick(loaded.ticks_per_month * 3)
		assert_fn.call(loaded.research.is_researched("solar") and loaded.research.current_branch.is_empty(),
			"Research resumes after saving and completes on the city clock (sliced %s)" % sliced)
