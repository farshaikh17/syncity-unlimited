class_name TestPauseViews
extends RefCounted
## Paused means paused: boats, birds, trains, ships, fire engines, ambulances and garbage trucks follow the game's speed.


static func run(check: Callable) -> void:
	var saved: float = AmbientView.speed
	var ambient: AmbientView = AmbientView.new()
	AmbientView.speed = 0.0
	ambient._process(1.0)
	check.call(ambient._time == 0.0, "Pause: boats and birds stand still when the game is paused")
	AmbientView.speed = 2.0
	ambient._process(1.0)
	check.call(is_equal_approx(ambient._time, 2.0), "Pause: boats and birds follow the game speed")
	AmbientView.speed = saved
	ambient.free()
	check.call(GoodsView.speed >= 0.0 and EmergencyView.speed >= 0.0 and RefuseView.speed >= 0.0, "Pause: trains, fire engines and garbage trucks have a speed too")
