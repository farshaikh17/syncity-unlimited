# Build backlog (MVP = milestone M1..M4)

> **Out of date in places.** `docs/PLAN-V3.md` is the current plan and wins wherever the two disagree.

Rules for every task: read `AGENTS.md`, `docs/GDD.md`, `docs/SIMULATION.md`, `docs/ARCHITECTURE.md` first. One branch + one PR per task (`task/T-0XX-name`). Tests for every sim change. Stop after opening the PR. Tasks are in build order; do not skip ahead unless told.

## M1 Foundation
**T-003 Sim core skeleton.** `sim/sim_world.gd` (tick, month signal, seeded RNG, `state_hash()`), `sim/grid_layer.gd`, `data/tuning.json` loader, `CommandBus`. Accept: determinism test (360 ticks x2, same hash); grid layer get/set/blur tests.
**T-002 Terrain + camera.** 256x256 heightmap mesh in 32x32 chunks, simple flat-with-hills generator from seed, water plane at sea level. Camera rig: WASD/edge pan, wheel zoom (street to whole map), right-drag rotate, Q/E rotate 45°. Accept: 60 fps on owner's PC; test that tile<->world coordinate conversion round-trips.
**T-004 Tile picking + tool framework.** Mouse ray to tile, hover highlight, drag rectangle, tool state machine (none/road/zone/bulldoze). Accept: tests for rect-to-tile list; manual check video/screenshot in PR.
**T-005 Grid roads.** Place street/road/avenue by drag along tile rows/cols; auto intersections; road mesh per chunk; `road_graph.gd` updates nodes/edges. Cost and upkeep from data. Accept: graph tests (T-junction, cross, removal splits edge).

## M2 City grows
**T-006 Zoning.** Paint R/C/I x low/med/high on tiles next to roads; lot subdivision (1x1..4x4) along road frontage. Accept: zoning tests, lots always touch a road.
**T-007 Building definitions + placeholder buildings.** `data/buildings.json` (id, zone, density, tier, size, residents/jobs, model path). Placeholder box models coloured by zone, height by density. MultiMesh rendering per model per chunk. Accept: 10,000 buildings at 60 fps.
**T-008 Demand + growth.** Implement SIMULATION §3 and §12. RCI bars in top UI. Accept: tests with fixed small maps (only R zoned → R grows until jobs run out; adding I creates R demand).
**T-009 Power and water.** Power plant (coal, gas, wind), power lines, water pump/tower, pipes, underground view toggle. Flood-fill connectivity + capacity rule (§9). Accept: tests for connected/disconnected/over-capacity.
**T-010 Budget + taxes.** Monthly budget (§11), tax sliders per zone & tier, budget panel. Accept: budget tests with known buildings.

## M3 Living city
**T-011 Land value, pollution, crime layers.** §5–7 with diffusion grid. Accept: tests (coal plant raises nearby pollution, lowers land value).
**T-012 Services.** Police, fire, clinic, elementary school, coverage along roads (§10), capacity. Accept: coverage tests.
**T-013 Commute + traffic.** §8: trip assignment, BPR congestion, unemployment, abandonment. Accept: tests (blocked road → longer commute; jobs out of range → unemployment).
**T-014 Sampled cars.** Visual cars on computed paths via MultiMesh, 1 per 20 trips. Accept: 2,000 cars at 60 fps.
**T-015 Info views.** Heatmap overlays: power, water, land value, pollution, traffic, crime, service coverage. Accept: screenshots in PR.
**T-016 Building info panel + problems icons.** Click building → panel; floating icons for no power/water/jobs.

## M4 Shippable MVP
**T-017 Milestones + unlocks.** Population thresholds unlock buildings (data-driven).
**T-018 Save/load + autosave.** §13. Accept: save → load → `state_hash()` equal.
**T-019 Day/night + lighting pass.** WorldEnvironment, sun cycle, SSAO, street lights at night (emissive), tone mapping. Toggle in settings.
**T-020 Settings + main menu.** New city (seed, map size), load, graphics quality presets, key bindings list.
**T-021 Performance pass.** Benchmark from ARCHITECTURE.md; time-slice monthly pass. Accept: < 50 ms/tick avg at 50k pop.
**T-022 First real art.** Replace placeholders with CC0 models; `assets/CREDITS.md`.

## Fix Round 1 (post-MVP audit)
**T-023 Abandonment recovery.** Recover abandoned buildings after 2 OK months; add unemployment grace period (6 months or powered C/I zone); exclude abandoned buildings from pop/jobs. Accept: R zoned first, I zoned 4 months later → most houses occupied after 12 months.
**T-024 Remove frame hitches.** Split services recompute and traffic step across ticks (or WorkerThreadPool with deterministic apply). Accept: 50k benchmark asserts worst single tick < 33 ms and prints it.
**T-025 New-player clarity.** No-power warning + red zoned-lot overlay; add R-Med/C-Med/C-High/I-Med/I-High/Gas/Wind/Water Tower toolbar buttons; show road failure reason; readable RCI bar scaling; "Next: <name> at <pop>" milestone label. Accept: tests for all five items.

## After MVP (do not start without owner approval)
v1.1: curved roads, one-way/highway, districts + policies, bus lines, modular service buildings, high school/hospital/parks, education/health → wealth, industry types, mayor rating, audio.
v1.2: terraforming, metro/rail, garbage/deathcare, specializations, disasters, weather.
v2: regions and neighbour trade, mod loader.
