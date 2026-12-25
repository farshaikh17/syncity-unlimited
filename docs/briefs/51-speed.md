# 51. Game-day speed measurement (V3-925), owner: OpenCode 3

## In the game

The goal is to measure how long one game day takes at different city sizes, so the team knows whether traffic, growth, and other monthly systems stay within budget as cities grow. `sim/traffic.gd`, `sim/road_graph.gd`, `sim/min_heap.gd`, and `sim/traffic_clock.gd` are the route-finding and traffic files; `tools/benchmark.gd` measures rendering. Game-day simulation time is not yet measured.

## What to do

1. Measure first: time per game day, split by major system, for a small town (~1,000 people), a mid city (~10,000 people), and a large city (~50,000 people). Put the table in the pull request.
2. Use `Time.get_ticks_usec()` around `world.tick()` calls, same as `traffic.do_owed()` already does internally.
3. Report hash of world state before and after so results are reproducible, as PR #308 did.

## Files you may change

`tests/` — add a speed measurement test. `sim/sim_world.gd` — only if adding an optional timing hook. Other files: open a `To plan:` issue first.

## Not this task

No code optimisation in this task — measurement only. Optimisation is a follow-up task.

## Done

- [ ] Before table: ms per game day at small / mid / large city sizes
- [ ] State hash included for reproducibility
- [ ] All tests pass
