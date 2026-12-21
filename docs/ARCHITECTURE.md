# Architecture (v1)

Engine: Godot 4.8-stable, GDScript with static typing everywhere (`var x: int`). Renderer: Forward+.

## Folders
```
sim/            Pure simulation. No Node3D, no rendering. RefCounted classes.
  sim_world.gd       owns all state, tick(), seeded RNG, state_hash()
  grid_layer.gd      typed 2D layer helper (get/set/blur)
  zones.gd, demand.gd, growth.gd, land_value.gd, pollution.gd, crime.gd
  road_graph.gd      nodes/edges, pathfinding (AStar or custom Dijkstra)
  utilities.gd       power/water networks
  services.gd, budget.gd, save_load.gd
data/           JSON definitions: buildings, roads, services, tuning.json
game/           Godot nodes that SHOW the sim: map_view, building_view (MultiMesh), road_mesh_builder, car_sampler, camera_rig, day_night
ui/             Control scenes: toolbar, top bar, info panel, info views
assets/         Models (.glb), textures, audio. Only CC0 or own work. Each pack listed in assets/CREDITS.md with license.
tests/          Headless tests, one file per sim system, run by tests/test_runner.gd
```

## Rules
1. `sim/` never imports from `game/` or `ui/`. The view reads sim state and listens to sim signals (`building_added`, `building_removed`, `month_passed`).
2. Player commands go through one `CommandBus` (`place_road`, `zone_area`, `bulldoze`, `place_service`). Makes undo and tests easy.
3. All tuning numbers in `data/tuning.json`, not hard-coded.
4. Performance: use MultiMeshInstance3D for buildings of the same model, trees and cars; rebuild only changed chunks (map split into 32x32-tile chunks).
5. Run heavy monthly passes in steps across several frames (time-sliced) or on a `WorkerThreadPool` task, so the frame rate stays smooth.
6. Every sim system has tests: given a small fixed map, the output equals expected values.
7. Determinism test: run 360 ticks twice with the same seed, `state_hash()` must match.

## Testing
- Unit tests: `godot --headless --path . --script res://tests/test_runner.gd` (extend the existing runner, or adopt GUT 9 if the owner approves).
- Performance test: headless benchmark that runs 12 months on a 256x256 map with 50k pop and prints ms per monthly pass. Budget: < 50 ms per tick average.
