class_name TestGooseMissions
extends RefCounted
## Tests for sim/missions.gd: offered, take, drop, months_left.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var missions: CityMissions = world.missions

	# offered: returns an Array on a fresh world
	var offers: Array[Dictionary] = missions.offered(world)
	assert_fn.call(offers is Array, "Missions: offered returns an Array")

	# take: mission not on offer (pop too low) returns error message
	var msg1: String = missions.take(world, "green_streets")
	assert_fn.call(msg1 == "That mission is not on offer", "Missions: take not-on-offer returns error")

	# take: non-existent mission returns error message
	var msg2: String = missions.take(world, "nonexistent")
	assert_fn.call(msg2 == "That mission is not on offer", "Missions: take nonexistent returns error")

	# drop: no active mission returns error message
	var msg3: String = missions.drop()
	assert_fn.call(msg3 == "There is no mission to drop", "Missions: drop with no active returns error")

	# months_left: no active mission returns -1
	assert_fn.call(missions.months_left(world) == -1, "Missions: months_left returns -1 with no active")

	# take: when already active, returns "one at a time" message
	missions.active = "green_streets"
	missions.started = 0
	var msg4: String = missions.take(world, "school_days")
	assert_fn.call(msg4 == "One mission at a time. Finish or drop the one you have", "Missions: take when already active returns error")

	# drop: when active, clears and returns empty string
	var msg5: String = missions.drop()
	assert_fn.call(msg5 == "", "Missions: drop with active returns empty")
	assert_fn.call(missions.active == "", "Missions: drop clears active mission")

	# months_left: with active mission that has months limit
	missions.active = "green_streets"
	missions.started = 0
	assert_fn.call(missions.months_left(world) == 24, "Missions: months_left returns 24 for green_streets at start")

	# months_left: with active mission that has months = 0 (no limit)
	missions.active = "sky_high"
	missions.started = 0
	assert_fn.call(missions.months_left(world) == -1, "Missions: months_left returns -1 for sky_high (no limit)")

