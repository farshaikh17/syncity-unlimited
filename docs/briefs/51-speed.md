# 51. Speed first (the owner, 26 December)

**Goal: as fast as possible in a very busy city. At least 30 frames per second on Medium on the owner's laptop** (Intel UHD, no graphics card, window 1920x1009). This comes before looks. Windows only.

## Measured by the owner, empty map (0 buildings), 26 December
| Quality | Street | Neighbourhood | Whole city |
|---|---|---|---|
| Low | 27.4 | 25.9 | 35.0 |
| Medium | 20.0 | 18.4 | 23.4 |
| High | 5.6 | 5.8 | 6.9 |
| Very high | 1.8 | 3.6 | 3.5 |

So the empty land alone is too heavy. Low already draws at 60% sharpness with no shadows, SSAO or MSAA, so lower settings will not fix it.

## Suspects (read in the code, **not measured**)
| Suspect | Where | How to measure it |
|---|---|---|
| Renderer is Forward+, the heaviest of Godot's three | `project.godot` (no rendering method set) | Start the build with `--rendering-method mobile`, then `gl_compatibility`; run the speed test; note broken shaders |
| Ground shader: many texture reads and noise on every pixel, rewritten in #520 | `game/shaders/terrain_ground.gdshader` | Swap in one flat colour; compare |
| Trees: six detailed kinds, plus trees beyond the map edge | `game/nature_view.gd`, `game/tree_models.gd`, `game/shaders/foliage.gdshader` | Hide the node; compare; record draw calls and triangles |
| Water: see-through, with noise, foam and reflection | `game/shaders/water.gdshader` | Hide it; compare |
| Sky clouds and sky lighting | `game/shaders/sky.gdshader`, `game/day_night.gd` | Plain sky; compare |
| Fog, colour adjustment, FXAA, distant land | `game/day_night.gd`, `game/map_view.gd` | One at a time |
| High and Very high: SSIL, SSR, SDFGI, 4-part shadows, full sharpness, MSAA | `game/day_night.gd`, `sim/game_settings.gd` | One at a time |

The speed test switches automatic quality off (`game/speed_test.gd`), so normal play may be somewhat faster than it shows.

## Jobs (no two share a file)
- **V3-920, measure (first).** The speed test gets a "details" run that switches each suspect off in turn and prints the frames gained; also draw calls and triangles; also works with the other two renderers. Add a busy test city (use `tools/sample_city.gd`, larger) as a second run. Files: `game/speed_test.gd`, `ui/speed_test_panel.gd`, new `game/perf_switches.gd`, `tools/`. Do not change how anything looks.
- **V3-921, ground and water** (brief 52). Files: `game/shaders/terrain_ground.gdshader`, `game/shaders/water.gdshader`, `game/map_view.gd`.
- **V3-923, trees and nature cheaper.** Fewer draw calls and triangles, simpler trees at distance, cheaper leaves. Files: `game/nature_view.gd`, `game/tree_models.gd`, `game/chunked_multimesh.gd`, `game/shaders/foliage.gdshader`.
- **V3-924, settings and renderer.** Low as cheap as it can be; cheaper effects so High and Very high are playable (drop SDFGI, SSIL or SSR if they cost more than they show); try the Mobile renderer and switch only if pictures and tests hold. Files: `sim/game_settings.gd`, `game/day_night.gd`, `game/graphics_applier.gd`, `game/quality_governor.gd`, `game/shaders/sky.gdshader`, `project.godot`.
- **V3-925, busy city.** Buildings, cars, people and the simulation at 50,000 and 200,000 people: distance levels, culling, fewer draw calls, work spread over frames. Look at #564 and test T13 first. Files: `game/building_view.gd`, `game/car_sampler.gd`, `game/pedestrian_view.gd`, `sim/`.

A shared chunk or helper file may change only in the job that lists it. Every pull request states what was measured, on what machine, before and after. **A cloud machine's frames per second mean nothing for the laptop:** report draw calls, triangles and shader work there, and let the owner run the speed test.

Ray tracing is not possible here: the chip has no hardware for it, and it would be slower.
