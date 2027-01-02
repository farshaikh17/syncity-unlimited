class_name TestBeginner
extends RefCounted
## Tests for sim/beginner.gd against the unlock populations in data/milestones.json
## (Village 60, Town 200, City 500, Metropolis 3000).


static func run(check: Callable) -> void:
	_waiting_tools(check)
	_growing_city(check)
	_note(check)


static func _waiting_tools(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(7, 48, 48)
	check.call(Beginner.opens_at(w, "Traffic lights") == 0, "No levels: traffic lights are there from the start")
	check.call(Beginner.opens_at(w, "Flyover") == 0, "No levels: the flyover is there from the start")
	check.call(Beginner.opens_at(w, "Highway toll") == 0, "No levels: the highway toll is there from the start")
	check.call(Beginner.opens_at(w, "Road") == 0, "Beginner: a tool that is not on the waiting list shows at once")
	check.call(Beginner.opens_at(null, "Flyover") == 0, "Beginner: without a city nothing is hidden")
	check.call(Beginner.population_for(w, "street") == 0, "Beginner: what a new city already has needs no people")
	check.call(Beginner.population_for(w, "airport") == 0, "No levels: the airport needs no people")
	check.call(Beginner.population_for(w, "no_such_thing") == 0, "Beginner: an unknown unlock needs no people")


static func _growing_city(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(7, 48, 48)
	w.milestones.evaluate(60)
	check.call(Beginner.opens_at(w, "Stop signs") == 0 and Beginner.opens_at(w, "Bus lane") == 0, "No levels: at 60 people stop signs and bus lanes show")
	w.milestones.evaluate(200)
	check.call(Beginner.opens_at(w, "Bus lane") == 0, "Beginner: at 200 people bus lanes show")


static func _note(check: Callable) -> void:
	check.call(Beginner.coming({}) == "", "Beginner: nothing waiting gives no note")
	check.call(Beginner.coming({"Flyover": 200, "Bus lane": 200}) == "At 200 people: Flyover, Bus lane", "Beginner: the note names what opens next")
	var four: Dictionary = {"A": 60, "B": 60, "C": 60, "D": 60}
	check.call(Beginner.coming(four) == "At 60 people: A, B, C and others", "Beginner: more than three names are cut short")
	check.call(Beginner.coming({"Highway toll": 3000}) == "At 3,000 people: Highway toll", "Beginner: large numbers have a comma")
