# 15. Game days stay fast in very big cities (V3-601), owner: Antigravity

## In the game
The goal is cities of **200,000 people and more** on large maps, including Mumbai, on a laptop with an Intel i7-10510U. PR #308 made monthly passes faster; its table left route finding out, and a tiny Mumbai town still costs about 10 to 12 ms a day. Route finding and traffic are in `sim/traffic.gd`, `sim/road_graph.gd`, `sim/traffic_clock.gd` and `sim/min_heap.gd`. `tools/benchmark.gd` measures.

## What to do
1. Measure first: time per game day, split by system, for about 10,000, 50,000 and 200,000 people. Put the table in the pull request.
2. Speed up the worst one or two: reuse routes until the roads change, spread work over several days, or share rows between processor cores as #308 does.
3. **Results must not change:** compare a hash of the world's state before and after over the same days, as #308 did.

## Files you may change
`sim/traffic.gd`, `sim/road_graph.gd`, `sim/min_heap.gd`, `tools/benchmark.gd`, `tests/`. Other files: open a `To plan:` issue first. `sim/road_graph.gd` is shared with the Roads team: keep changes small and merge `main` often.

## Not this task
No play testing, long automatic games or picture runs. Timing a script is fine.

## Done
- [ ] Before and after table, same hashes.
- [ ] No day longer than 100 ms at 200,000 people on a cloud machine, or an honest note of what is still slow and why.
- [ ] Old saves load; all tests pass.
