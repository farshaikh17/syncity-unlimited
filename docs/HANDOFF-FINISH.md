# Handoff: finishing the combined Syncity game (claude/final)

Task from Sakshi, 31 Dec 2026 16:11Z. Parts A to D, in order. Never merge into main, never force-push, never weaken a test.

## Part A: merge what is ready. DONE (pushed, claude/final 8b1986e4d)
Merged into claude/final: auto/models-import (PR 754), oc/copy-script (PR 758), oc/missing-models (docs), ag2/freight (PR 750), gpt/style-b (12 new commits).
ag2/freight shipped with its own test failing (test_freight_system, 9 checks, plus a script error). Fixed in the code, test untouched:
freight hubs are now found next to the building when no road is there yet, `Specialisations.supply_chains()` added, `ServicesSystem.upkeep_for` no longer crashes on a service without "category", the freight report has `moved_total` / `goods_port`, and `freight_station` now has a build-menu entry (next to Trade Depot) and unlocks at Young City.

Left out, and why:
- oc/sample-cities, the OpenCode build-size, game-folder and model-check branches: they do not exist on GitHub (only the old `oc/V3-801-sample-city` and the draft `askai/model-check`, PR 709). I make the sample cities myself.
- PR 686 (calls `SurfaceTool.create_from_mesh`, which does not exist), PR 628 (unfinished), PR 639 (replaced by 687, merged).
- ag/age-happiness, ag/building-life, ag/economy-balance, oc/save-load-30dec: their own tests fail.
- Water pumping station and garbage dump: question to Sakshi still unanswered, so both stay OUT.

Full test suite (6 parts) after the merges: everything passes except the 50k-people speed check `test_performance` ("slowest whole day under 90 ms"). That check also fails on the old claude/final (104 ms) on this slow machine, so it is noise on this box, but the new tree looks about 15% slower (worst day 119 to 141 ms against 104 ms). Not proven either way.

## Part B: speed. DONE for draw calls; memory NOT reduced
Measured with `tools/draw_budget.gd` (new env `DRAW_W=480` draws a small window: the counts do not depend on window size) on a 24,835-person city (4 cities chain, 12 years of `tools/long_play.gd`), Medium quality, 6 zoom steps:

| Zoom step | Draw calls before | After my changes | After, with PR 764's 450 m detail | Triangles before | Triangles after, with PR 764 |
|---|---:|---:|---:|---:|---:|
| 1 (50 m) | 2,421 | 527 | 662 | 956,445 | 956,225 |
| 2 (95 m) | 2,481 | 610 | 724 | 842,247 | 841,974 |
| 3 (180 m) | 2,453 | 732 | 858 | 767,463 | 939,942 |
| 4 (340 m) | 2,386 | 466 | 877 | 579,066 | 835,037 |
| 5 (640 m) | 2,318 | 398 | 398 | 411,932 | 317,920 |
| 6 (1200 m) | 2,374 | 454 | 454 | 487,684 | 393,672 |

Budget is 1,000 draw calls and 700,000 triangles. Draw calls are inside it at every step, with or without PR 764. Triangles: my changes alone were inside it except 0.9% over at step 1 (706k). PR 764 (another thread, "Buildings keep their real shape much farther out", mid detail to 450 m, mid triangle budget 100k to 350k) was merged into claude/final while I worked; it keeps the real building shapes far out, which is what Sakshi's other thread wanted, but it puts triangles at 835k to 956k at steps 1 to 4, over the 700k budget. I kept PR 764's setting (a look decision) and did not lower it. To get back under 700k, lower `mid_tri_budget` in data/owner_buildings.json (350000 to about 200000) and look at the 95 to 340 m views.
What changed (game/owner_building_layer.gd, owner_models.gd, owner_building_bake.gd):
1. The near and mid detail groups of each of the ~124 models cost draw calls (about 5 each) even when no building was in them. About 1,400 calls. They are now switched off when empty. Close views are untouched.
2. Far boxes and shadows of plain models (homes, houses, shops, industry; 197 of 222 models) are one shared box in the model's average colour, one draw call for all of them. Far away only: the boxes lose their pitched roofs and textures and become flat-coloured boxes. 👀 LOOK AT THIS (far/zoomed-out city; screenshots to follow in Part D).
Not done / not measured: the city I had is 24.8k people, not 37k (draw calls hardly depend on size now, but re-check on the 20-year cities). No Intel UHD here, so the 30 fps target is NOT measured; only counts are. Memory is NOT reduced: video memory 2,478 MB before, 2,477 MB after (textures 2,240 MB of it, measured in the software renderer). Cause: model textures are imported lossless (compress/mode=0, 49,000 texture files) and the near and mid versions of all models are loaded at start. Next steps, not done because they change looks or need streaming: import textures VRAM-compressed (about 4x smaller), and load near/mid meshes only when a building first gets close.
Tools: `tools/count_building_draws.gd` now also counts plain meshes; both take `DRAW_W`; `draw_budget.gd` prints memory at the end.
## Part C: pedestrian streets. DONE, tested (tests/test_pedestrian_streets.gd, 50-odd checks)
My choices (written down because Sakshi is away):
- A pedestrian street is a connected run of `footpath` tiles that touches a normal road (not a highway) within 12 tiles of path (`WalkPaths.STREET_REACH`). Cycle paths do not count. A footpath beyond 12 tiles, or touching no road, is only a footpath, as before.
- Homes, shops, offices (every zone except industry) get plots beside such a street. Industry still needs a road. Parks, clinics, schools and other small services (3x3 or less in the park, health and education groups) have their way out on a street; fire, police, garbage and all landmarks still need a road.
- A plot on a street has `walk_front` (the footpath tile it faces) and `road_tile` = the road the street joins, so the traffic, deliveries, rubbish and emergency vehicles use a real road. Nothing is ever built on the street's tiles.
- The street carries power and water (the same flood fill that crosses roads).
- Beside a street (2 tiles): homes +8 desirability, shops +12 (customers), land value +6. Car trips fall through the existing walk share (30% of trips between streets that meet the same footpath).
- Cutting the street, or the road it joins, takes away the plots beyond the cut (and their buildings), the same as cutting a road. Saved plots keep `walk_front`; the street map is worked out again on load. Old saves and old footpaths behave as before (a footpath beside a road changes no plot).
Code: sim/walk_paths.gd (refresh_front, is_street), sim/lot_subdivider.gd, sim/sim_world.gd, sim/utilities.gd, sim/services.gd, sim/desirability.gd, sim/land_value.gd, sim/save_load.gd. Hint text updated in ui/toolbar.gd and game/query.gd.
Not done: a picture of a pedestrian street in the running game (to take in Part D) and the vehicle-station rule is by category, not by looking at which buildings send vehicles.
## Part D: final tests, 20-year plays, Windows game folder. NOT STARTED
