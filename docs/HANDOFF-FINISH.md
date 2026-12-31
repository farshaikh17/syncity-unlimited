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
Measured with `tools/draw_budget.gd` (new env `DRAW_W=480` draws a small window: the counts do not depend on window size) on a 24,835-person city (one of the 4 cities of 12 years of `tools/long_play.gd`), Medium quality, 6 zoom steps. "Before" = claude/final before my change (it already had the other thread's PR 764 LOD change for the "after" rows).

| Zoom step | Draw calls before | Draw calls after | Triangles before | Triangles after |
|---|---:|---:|---:|---:|
| 1 (50 m) | 2,421 | 744 | 956,445 | 1,006,767 |
| 2 (95 m) | 2,481 | 806 | 842,247 | 897,016 |
| 3 (180 m) | 2,453 | 910 | 767,463 | 960,864 |
| 4 (340 m) | 2,386 | 923 | 579,066 | 855,959 |
| 5 (640 m) | 2,318 | 444 | 411,932 | 338,842 |
| 6 (1200 m) | 2,374 | 500 | 487,684 | 414,594 |

Budget: 1,000 draw calls (now met at every step) and 700,000 triangles (NOT met at steps 1 to 4, and was not met before either: 956k at step 1). The rise in triangles at steps 3 and 4 comes from PR 764 (another thread: "Buildings keep their real shape much farther out", mid detail to 450 m, mid triangle budget 100k to 350k). I kept that setting, it is a look decision. To get under 700k, lower `mid_tri_budget` in data/owner_buildings.json (350000 to about 200000) and look at the 95 to 340 m views.
What changed (game/owner_building_layer.gd, owner_models.gd, owner_building_bake.gd):
1. The near and mid detail groups of each of the ~124 models cost draw calls (about 5 each) even with no building in them: about 1,400 calls. They are now switched off when empty. Close views are untouched. (This alone: 2,421 to about 1,340.)
2. The far boxes and shadows of models that have three or more far surfaces (homes, shops, industry: 100-odd models) are now one shared box in the model's average colour (a bit more saturated), so all of them cost one draw call. (1,340 to 744-923.) Houses and towers keep their own far boxes. This changes the far look: beyond 450 m those buildings are plain coloured blocks instead of painted boxes. 👀 LOOK AT THIS: docs/pictures-final/far-view-before-left-after-right-640m.jpg and ...-340m.jpg (left before, right after). If Sakshi dislikes it: set `plain` to false in `OwnerModels.street_building` (draw calls go back to about 1,340-1,380 at steps 1 to 4).
Not done / not measured: the city I had is 24.8k people, not 37k (draw calls now hardly depend on city size, but re-check on a bigger city). No Intel UHD here, so the 30 fps target is NOT measured; only counts are. Memory is NOT reduced: video memory 2,478 MB before, 2,477 MB after (textures 2,240 MB of it, measured in the software renderer). Cause: model textures are imported lossless (compress/mode=0, 49,000 texture files) and the near and mid meshes of all models are loaded at start. Next steps, not done because they change looks or need streaming: import textures VRAM-compressed (about 4x smaller), and load near/mid meshes only when a building first gets close.
Tools: `tools/count_building_draws.gd` also counts plain meshes; both take `DRAW_W`; `draw_budget.gd` prints memory at the end; `tools/shot_city_zooms.gd` takes pictures of a saved city at three zoom steps.

## Part C: pedestrian streets. DONE, tested (tests/test_pedestrian_streets.gd, 50-odd checks)
My choices (written down because Sakshi is away):
- A pedestrian street is a connected run of `footpath` tiles that touches a normal road (not a highway) within 12 tiles of path (`WalkPaths.STREET_REACH`). Cycle paths do not count. A footpath beyond 12 tiles, or touching no road, is only a footpath, as before.
- Homes, shops, offices (every zone except industry) get plots beside such a street. Industry still needs a road. Parks, clinics, schools and other small services (3x3 or less in the park, health and education groups) have their way out on a street; fire, police, garbage and all landmarks still need a road.
- A plot on a street has `walk_front` (the footpath tile it faces) and `road_tile` = the road the street joins, so the traffic, deliveries, rubbish and emergency vehicles use a real road. Nothing is ever built on the street's tiles.
- The street carries power and water (the same flood fill that crosses roads).
- Beside a street (2 tiles): homes +8 desirability, shops +12 (customers), land value +6. Car trips fall through the existing walk share (30% of trips between streets that meet the same footpath).
- Cutting the street, or the road it joins, takes away the plots beyond the cut (and their buildings), the same as cutting a road. Saved plots keep `walk_front`; the street map is worked out again on load. Old saves and old footpaths behave as before (a footpath beside a road changes no plot).
Code: sim/walk_paths.gd (refresh_front, is_street), sim/lot_subdivider.gd, sim/sim_world.gd, sim/utilities.gd, sim/services.gd, sim/desirability.gd, sim/land_value.gd, sim/save_load.gd. Hint text updated in ui/toolbar.gd and game/query.gd.
👀 LOOK AT THIS: docs/pictures-final/pedestrian-street_close.jpg and pedestrian-street_far.jpg (a footpath from a road, homes on one side, shops with a car park on the other). Not done: the vehicle-station rule is by category, not by looking at which buildings send vehicles.
## Part D: final tests, 20-year plays, sample cities, Windows game folder. DONE except what is listed under "Not done"

**Full test suite (all 429 test files, 6 chunks, after Part B and C):** everything passes except one check.
- Found and fixed 3 real failures (no test touched): the Freight Rail Station build card had no picture (now uses the train picture), and the four new grown cities were named `sample_*` which made `test_oc_v3_802_sample_cities_load` ask for a feature list for each. They are now `assets/showcase/grown_*.city`.
- Still failing: `test_performance`, "50k pop benchmark: the slowest whole day stays under 90 ms" (110 to 120 ms here). It also fails on the old claude/final on this slow machine, so it looks like machine speed, but I could not run it on a fast machine, so this is not proven. The tree may be about 15% slower than before (unproven either way).
- The other tests were run in the same full run; the re-run of the 7 affected tests passed.

**20-year plays (`YEARS=20 tools/long_play.gd`, 4 cities):** 0 problems, no crash, money fine (tens of millions in 3 cities, $2.4M in the fourth). Total 86,187 people. Slowest simulated day 421.6 ms at 29k people (month end). Growth levels off at about 18,000 to 20,000 people in two cities over the last years. Not fixed: that plateau and the slow month-end day.

**New sample cities (old three kept):** `assets/showcase/grown_*.city`, registered in `SaveFiles.SAMPLE_CITIES`: Town (Eldermark, 15,766), Large Town (Kesar Nagar, 18,184), City (Crystal Reach, 19,266), Big City (Union Harbor, 32,971). Made by `tools/save_grown_samples.gd` from the year-20 saves; money set to at most $2,000,000.
- oc/sample-cities does not exist on GitHub, so I used the existing three samples (Small, Medium, Large) and the four new ones.

**Windows game:** `export_presets.cfg` now has `embed_pck=false`, so the export is `Syncity.exe` (104 MB) plus `Syncity.pck`. GitHub does not let this session create Releases (HTTP 403), so the game is published as a download from the workflow "Windows build" (artifact Syncity-Windows). Steps for Sakshi: `docs/PLAY-IT.md`. Never opened on real Windows.

**Not done / not measured:**
- Intel UHD 30 fps: not measured (no such machine here).
- Memory: not reduced (video memory about 2,478 MB, mostly lossless textures).
- Water pumping station and garbage dump: kept OUT (question to the owner is still open).

**Published:** GitHub workflow run 53023153654 (branch claude/final, commit 46546cad0) succeeded; artifact Syncity-Windows is 2.76 GB (Syncity.exe + Syncity.pck). The pck I built here also starts headless (main menu loads, no script error). It was not opened on real Windows. `claude/playtest` was fast-forwarded to claude/final (7af5f3394). Artifacts expire after 30 days: run the workflow again to get a new one.

## Second round (after the coordinator asked to carry on)

**Growth stops at 18,000 to 20,000 people (Kesar Nagar, Crystal Reach): no simulation fault found, not proven to be a pure limit either.** Looked at the saved year-20 cities with `tools/growth_probe.gd`:
- Every zoned plot that has no building (93 and 41) answers "no blocker" from `GrowthSystem.site_blocker`: power, water, roads, desirability are not what stops them.
- Kesar Nagar: the demand bars are low (homes 0.06, shops 0.09, industry 0.02) and the homes limit (19,400 people) is 94% used. That is the game's own cap ("build parks, squares"), not a fault.
- Crystal Reach: homes demand is still 0.39 but only 31 zoned home plots were empty and the limit (25,450) was not reached. The player bot in `tools/city_player.gd` adds one zoned block a month and stops when its grid is full or after 330 blocks, so the likely cause is the test bot running out of zoned land. I did not run an experiment to confirm that.

**Month-end 421 ms day: fixed in part.** The slow part was the freight sum in the monthly budget (`Freight.monthly_income`: 143 ms in a 34k city), which looked up the road beside every service building again for every route. It now looks each one up once (33 ms). In the 34,369-person Union Harbor the longest slice of a day went from 156 ms to 72 ms and the longest whole day from 232 ms to 184 ms (`tools/slice_probe.gd`). Results are the same: test_freight, test_freight_system, test_budget, test_city_depth, test_traffic, test_specialisations pass. What is left at month end: the rest of the budget step (about 45 ms) and the freight plan (33 ms).

**50k speed test (limit not touched):** still fails here, 110 to 150 ms against 90 ms for the whole day and 60 ms against 45 ms for the longest share, on a busy machine. In `tools/slice_probe3.gd` on the same city the longest whole day was 114 ms and the longest slice 56 ms. I did not find a single big slow part left; this needs a faster machine to judge.

**Memory: not reduced, with the reason.** Video memory is about 2.4 GB, mostly the building textures kept as lossless RGBA. I tried switching all 48,000 building textures to BC7 (4 times smaller in memory): it works headless, but re-importing runs at about 2 files a second, so roughly 7 hours here, and the GitHub build job would run past its 6 hour limit. The pack would also grow. I backed it out, so nothing changed. A way forward: commit the compressed `.ctex` files, or compress only the 200 models a city can show.

**Triangles over the 700,000 target at the four nearer zoom steps: not changed.** About 0.86 to 1.0 million. Another thread's PR 764 raised the mid-distance budget on purpose ("buildings keep their real shape much farther out", `mid_tri_budget` 100,000 to 350,000, `mid_m` 120 to 450). Going back under 700,000 means undoing part of that, which changes how buildings look at middle distance. The close view (under 48 m) is not touched either way. Needs your choice: shape far out, or fewer triangles.
