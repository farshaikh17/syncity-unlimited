# Technical finish (30 December) — branch claude/technical-finish, draft PR 728

## Fixed
- Test suite: 122 failures at the start, 0 functional failures after (see "Not fixed" for two timing checks).
  Main cause: services/utilities became construction sites; tests/tools now set `MegaProjects.instant_build = true`.
  The real game still builds over months. Other stale tests were corrected to the new intended behaviour (none weakened).
- Real bug: utility construction months only counted down inside the services loop (`mega_projects.gd`).
- Real bug: importer turned the construction/damage sample models into ordinary homes.
- Month-end budget day cost cut (bed counting in `specialisations.gd`).
- Shadow draws merged into one surface per model (445 -> 123 draws in test city).
- Construction-stage models (4 stages) and the damaged cottage are now used by the game.
- "rubbish" renamed to "garbage" everywhere the player sees it (PLAYTEST #19).
- Long games: 4 cities x 20 years (~100k people) and a 30-year single city: no crash, no script error, saves reload identical.
- PLAYTEST items seen fixed in code: 1-4, 6, 31, 32.

## Not fixed
- Draw calls: ~1,950-2,250 at a 37k-person city (budget 1,000 calls / 700k triangles). Cause: 123 different models in one city.
- Two 50k-people day-speed checks can fail on a busy machine (129-142 ms once; 88 ms alone).
- Cruise terminal and grand passenger station: model files are not in the repository, so no behaviour could be added.
- Left as files only: rail/truss bridges, footbridge, lift bridge, containers, gantry crane. Vehicles from ag/approved-vehicles not touched.
- PLAYTEST #5 (view turning), #7 (new soundtrack, not in repo), #8 (back to title).
- Windows build is 1.53 GB (the earlier one was 0.5 GB), because of ~1 GB of imported model textures.

## Not checked
- Real frame rate on the Intel UHD laptop at 1920x1080 (only a software renderer here; draw calls and triangles carry over, frame times do not).
- The cause of the slowdown S1 on Low (needs the laptop's "Show what is slow" result); two ~650 ms hitches after settings changes (probably shader compile in software renderer).
- The build was never opened on real Windows.
- PLAYTEST 1.2 (pause/cars/rain), 1.6 (adviser count), 2.4, 2.6 not verified in the running game.
- All look items (menus, icons, animations, models): owned by others, and Safar judges them.

## Tools added
`tools/count_building_draws.gd`, `tools/frame_time.gd`, `tests/test_construction_models.gd`.
