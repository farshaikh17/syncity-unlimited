# Task board
Status: todo / in-progress / in-review / done. `in-review` means built and merged, and waiting for the Sim City project to test it. `in-progress` means part of it is missing. Details are in `docs/PLAN-V3.md`.

## Plan V3 (current)

### Stage 0: Visible and playable on the laptop
| Task | What | Status | Notes |
|---|---|---|---|
| V3-01 | Curved roads can be seen | in-review | #60 |
| V3-02 | A Windows app to double-click | in-progress | #73. Not yet opened on Windows |
| V3-03 | Speed test in the menu | in-review | #84. Needs a run on the laptop |
| V3-04 | Close the old review | in-review | #73 |

### Stage 1: Feels like SimCity 4
| Task | What | Status | Notes |
|---|---|---|---|
| V3-10 | Block zoning | in-review | #60, #81 |
| V3-11 | SimCity 4 camera | in-review | #68 |
| V3-12 | The look at playing height | in-review | #79, #85 |
| V3-13 | Growth worth watching | in-review | #73, #81 |
| V3-14 | Undo and clear feedback | in-review | #71, #75, #80 |

### Stage 2: Roads and traffic
| Task | What | Status | Notes |
|---|---|---|---|
| V3-20 | Roads can cross over roads | in-review | #63 |
| V3-21 | Real highways | in-progress | Diamond interchange only |
| V3-22 | Better curves | in-progress | Bend tool. No snapping yet |
| V3-23 | All kinds of trips | in-review | #63, #77. Daily average, no peaks |
| V3-24 | Junctions and queues | in-review | #61 |
| V3-25 | Tools to solve traffic | in-review | #61, #77 |
| V3-26 | Public transport check | todo |  |

### Stage 3: Living region
| Task | What | Status | Notes |
|---|---|---|---|
| V3-30 | One landscape | in-progress | #66. Rest in #89 |
| V3-31 | One neighbour system | in-progress | #66 |
| V3-32 | Real trade | in-progress | #70, #72. Rest in #89 |
| V3-33 | Cities that affect each other | in-progress | #72. Rest in #89 |

### Stage 4: Resources
| Task | What | Status | Notes |
|---|---|---|---|
| V3-40 | Deposits | in-review | #62 |
| V3-41 | Mines and wells | in-review | #62 |
| V3-42 | Supply chains | in-review | #62, #81 |
| V3-43 | A coal town, an oil town, a trade town | todo |  |

### Stage 5: Themes and the future
| Task | What | Status | Notes |
|---|---|---|---|
| V3-50 | Theme system | in-review | #65 |
| V3-51 | Indian theme | in-review | #65 |
| V3-52 | American theme | in-review | #65 |
| V3-53 | European theme | in-review | #65 |
| V3-54 | Glass theme | in-review | #65 |
| V3-55 | Single colour theme | in-review | #65, #76 |
| V3-56 | Future city | in-review | #65 |

### Stage 6: Extras and finish
| Task | What | Status | Notes |
|---|---|---|---|
| V3-60 | Cheat menu | in-review | #64 |
| V3-61 | Follow a person | in-progress | #63. Vehicles only |
| V3-62 | Weather and disasters check | in-progress | Rest in #89 |
| V3-63 | Long play | todo |  |

---

# History (before Plan V3)
Kept as a record. The code for these tasks is on `main`, whatever status is written below. Do not start work from this part.

## T-001 Choose engine and scaffold project (done, owner: CL decides, AG builds)
Goal: empty window that runs on Windows/Mac/Linux, with a test command.
Acceptance: README has run + test instructions; CI runs the tests.
Files: project root, `.github/workflows/ci.yml`.

## T-002 Terrain grid and camera (in-review, owner: AG)
Goal: 256x256 tile heightmap in 32x32 chunks, water plane, orbit/pan/zoom camera.
Acceptance: unit tests for tile<->world coordinate conversion; 60 fps target.

## T-003 Simulation core skeleton (done, owner: AG)
Goal: tick loop, city state, zone enum, no rendering dependency.
Acceptance: tests for tick determinism (same seed, same result).

## T-004 Tile picking + tool framework (in-review, owner: AG)
Goal: mouse ray to tile, hover highlight, drag rectangle, tool state machine.
Acceptance: tests for rect-to-tile list.

## T-005 Grid roads (in-review, owner: AG)
Goal: street/road/avenue placement, auto intersections, per-chunk meshes, RoadGraph.
Acceptance: graph tests (T-junction, cross, removal splits edge).

## T-006 Zoning (in-review, owner: AG)
Goal: paint R/C/I x low/med/high near roads, subdivide 1x1..4x4 lots on road frontage.
Acceptance: zoning tests, lots always touch a road.

## T-007 Building definitions + placeholder buildings (in-review, owner: AG)
Goal: data/buildings.json, placeholder colored boxes, MultiMesh per model per chunk.
Acceptance: 10,000 buildings batched cleanly for 60 fps.

## T-008 Demand + growth (in-review, owner: AG)
Goal: implement SIMULATION §3 & §12, RCI bars in top UI.
Acceptance: fixed map tests (R stops without jobs; I restores R demand).

## T-009 Power and water (in-review, owner: AG)
Goal: power plants, power lines, water towers/pumps, pipes, underground toggle, §9 flood-fill + capacity.
Acceptance: tests for connected, disconnected, and over-capacity farthest-drops-first.

## T-010 Budget + taxes (in-review, owner: AG)
Goal: monthly budget (§11), tax sliders per zone & tier, budget panel.
Acceptance: budget tests with known buildings.

## T-011 Land value, pollution, crime layers (in-review, owner: AG)
Goal: implement §4-7 with 4x4 coarse diffusion grid.
Acceptance: coal plant raises nearby pollution and lowers land value.

## T-012 Services (in-review, owner: AG)
Goal: police, fire, clinic, elementary school, park; road-network coverage + capacity (§10).
Acceptance: coverage tests (road falloff, disconnected zero, capacity scaling).

## T-013 Commute + traffic (in-review, owner: AG)
Goal: worker trip assignment, BPR congestion, unemployment, abandonment (§8).
Acceptance: tests (blocked road -> longer commute; jobs out of range -> unemployment/abandonment).

## T-014 Sampled cars (in-review, owner: AG)
Goal: visual cars along computed paths via MultiMesh, 1 per 20 trips.
Acceptance: 2,000 cars updated cleanly within 60 fps frame budget.

## T-015 Info views (in-review, owner: AG)
Goal: heatmap overlays for power, water, land value, pollution, traffic, crime, and services.
Acceptance: color/texture verification across view modes.

## T-016 Building info panel + problems icons (in-review, owner: AG)
Goal: click building to inspect stats/problems; floating icons for no power/water/jobs.
Acceptance: building inspection and problem icon tests.

## T-017 Milestones + unlocks (in-review, owner: AG)
Goal: data-driven population thresholds unlocking roads, zones, utilities, and services.
Acceptance: milestone progression and unlock gating tests.

## T-018 Save/load + autosave (in-review, owner: AG)
Goal: JSON v1 serialization with base64 layers (§13) and autosave hook.
Acceptance: save -> load -> state_hash() equal.

## T-019 Day/night + lighting pass (in-review, owner: AG)
Goal: WorldEnvironment ACES tone mapping, SSAO, sun cycle, emissive street lights.
Acceptance: day/night lighting, SSAO, and toggle tests.

## T-020 Settings + main menu (in-review, owner: AG)
Goal: new city (seed, map size), load, graphics quality presets, key bindings list.
Acceptance: settings preset/persistence and custom city tests.

## T-021 Performance pass (in-review, owner: AG)
Goal: time-slice monthly pass and 50k-pop 256x256 12-month benchmark.
Acceptance: < 50 ms/tick average at 50k pop.

## T-022 First real art (done, owner: AG)
Goal: replace placeholder boxes with original CC0 low-poly .glb models, document assets/CREDITS.md, and add 2-level LOD + distance culling.
Acceptance: all data/buildings.json model_paths load as real meshes; CREDITS.md present; full/box LOD and distance culling verified.

## T-023 Abandonment recovery (in-review, owner: AG)
Goal: recover abandoned buildings after 2 OK months, add 6-month / powered-job-zone unemployment grace period, and ensure abandoned buildings never count in population/jobs/tax/service demand.
Acceptance: R zoned first, I zoned 4 months later -> after 12 months most houses are occupied; explicit recovery and exclusion tests pass.

## T-024 Remove frame hitches (in-review, owner: AG)
Goal: split services recompute and traffic step across ticks (or WorkerThreadPool with deterministic apply) so no single tick spikes above 33 ms.
Acceptance: 50k-pop benchmark asserts worst single tick < 33 ms and prints it.

## T-025 New-player clarity (in-review, owner: AG)
Goal: no-power block hint + red zoned-lot overlay, missing toolbar buttons (R-Med, C-Med, C-High, I-Med, I-High, Gas, Wind, Water Tower), road placement failure reasons, scaled RCI bars, and "Next: <name> at <pop>" milestone label.
Acceptance: UI/logic tests covering all five clarity fixes.

## Build Spec V2 — Phase 1: One beautiful neighbourhood (STOP after P1-9)
- **P1-1 Capture and playtest tools** (`in-review`, owner: AG): `tools/showcase_builder.gd`, `tools/capture.gd` (10 fixed 1920x1080 Forward+ cameras + exposure metrics), `tools/playtest.gd` (command-only 10-year run), baseline "before" captures.
- **P1-2 Light, sky and exposure** (`in-review`, owner: AG): fix sRGB & over-exposure, 4-split zoom-scaled sun shadows, sky with drifting clouds & cloud shadows, aerial haze + extended terrain skirt, ACES/AgX, 12-min day cycle + time-of-day lock, moonlit-blue night.
- **P1-3 Terrain, water and nature** (`in-review`, owner: AG): 5-material dual-scale PBR terrain shader, shoreline wet sand/foam & scrolling Fresnel water, 6 tree species × 3 sizes (15k+ MultiMesh LOD + wind sway), near-camera tufts/bushes/rocks, clearing & regrowth.
- **P1-4 Roads that look like roads** (`in-review`, owner: AG): sloped terrain-following meshes, street/road/avenue cross-sections, rounded corners/T/cross/dead-end/mixed joins, PBR asphalt + jointed concrete sidewalks, markings/signals/furniture/bridges, night warm light pools.
- **P1-5 Procedural building generator** (`done`, owner: AG): `game/buildinggen/` real-scale metric generator, 8 styles × 8+ variants, interior-parallax per-window night lighting, designed road-facing lots, >= 85% frontage fill, 3-level LOD, construction/abandonment/demolition visuals.
- **P1-6 Landmark models** (`in-review`, owner: Claude): detailed police, fire, clinic, school, park, playground, coal plant, wind turbine (spinning), water tower, water pump, and lattice power pylons with sagging cables.
- **P1-7 Life** (`in-review`, owner: Claude): 8+ multi-part vehicle body types with curved lane paths/headlights/brake lights, near-camera pedestrians, chimney/plant smoke, birds, flags, boats driven by sim state.
- **P1-8 Zone overlay** (`in-review`, owner: Claude): visible only during zoning/road/bulldoze tool or zones view, clean lot outline + facing arrow, compact clustered "No power" icons.
- **P1-9 Performance and presets** (`in-review`, owner: Claude, combines PRs 35 to 38): Low/Medium/High/Ultra presets, automatic detail reduction, sky re-bake throttling, noise texture, chunked trees and street props, boats and birds, `tools/benchmark.gd`. 60 fps on Intel UHD is NOT confirmed until the benchmark is run on the owner's PC.

## Phase 2: A game you can play from start to finish
- **P2-1 Playable** (`in-review`, owner: Claude): start and pause menu, named saves, build menu with prices, tool hints, guide, warnings, new camera, roads carry power and water, stable growth and budget, exact saves, no month-end freezes.
