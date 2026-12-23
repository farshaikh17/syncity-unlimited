class_name CityOptions
extends RefCounted
## How this city works, chosen before the start and changeable at any time. Saved with the city.
## Weather, disasters, unlimited money and the state's letters keep their switches in their own systems.

## Off: mines and wells never empty the ground.
var resources_run_out: bool = true
## Large new zones get their own small streets.
var small_streets: bool = true
