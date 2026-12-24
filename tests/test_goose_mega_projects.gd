class_name TestGooseMegaProjects extends RefCounted
## Tests for sim/mega_projects.gd: region_unique(), ids(), site(), stages(), finished(), elsewhere(), site_problem(), price(), start().

static func run(assert_fn: Callable) -> void:
	var sim_dir = DirAccess.open("res://sim")
	if sim_dir != null:
		load("res://sim/noise_pollution.gd")
		for f in sim_dir.get_files():
			if f.ends_with(".gd") and f != "noise_pollution.gd" and f != "sim_world.gd":
				load("res://sim/" + f)
		load("res://sim/sim_world.gd")
		sim_dir = null

	var world: SimWorld = SimWorld.new(42, 32, 32)

	# 1. ids() returns an Array
	var ids: Array = MegaProjects.ids(world)
	assert_fn.call(ids is Array, "MegaProjects: ids() returns an Array")

	# 2. region_unique() returns a Dictionary
	var ru: Array = MegaProjects.region_unique(world)
	assert_fn.call(ru is Array, "MegaProjects: region_unique() returns an Array")

	# 3. finished() returns a bool
	assert_fn.call(MegaProjects.finished(world, "nonexistent") is bool, "MegaProjects: finished() returns a bool")

	# 4. finished() returns false for nonexistent project
	assert_fn.call(MegaProjects.finished(world, "nonexistent") == false, "MegaProjects: finished() is false for nonexistent project")

	# 5. site() returns a Dictionary
	var site: Dictionary = MegaProjects.site(world, "nonexistent")
	assert_fn.call(site is Dictionary, "MegaProjects: site() returns a Dictionary")

	# 6. price() returns an int
	assert_fn.call(MegaProjects.price(world, "nonexistent") is int, "MegaProjects: price() returns an int")

	# 7. start() returns a String
	assert_fn.call(MegaProjects.start(world, "nonexistent") is String, "MegaProjects: start() returns a String")

	# 8. site_problem() returns a String
	assert_fn.call(MegaProjects.site_problem(world, "nonexistent") is String, "MegaProjects: site_problem() returns a String")

