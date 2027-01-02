# Duet join, 2 January (branch `claude/duet-join`)

Job: test and join finished work into `claude/final` by 2:05 PM IST.

## What is in
Started from `claude/final` at c7d95d104 (PR 883), then merged:
- `ag2/icon-set` (Job A1, 100-icon set): merged cleanly.
- `ag2/menu-pictures-roads` (Job A2, road menu pictures): only `docs/progress/antigravity.md` conflicted; kept both notes.
- `gpt/style-b` (about 58 commits of fixes): merged cleanly.
- `ag2/monthly-report` (Job 24): conflict in `sim/sim_world.gd`, in the monthly steps. Kept claude/final's split budget steps (part 2 books the income) and the report's order: `history.record` now runs after `wide.step_month`, once, in the last part of the month and in `_close_month`.

## Repairs (no test weakened or removed)
1. `tests/test_response_report.gd`: gpt/style-b made unlimited money pay no fire bill (tested in `test_budget.gd`), but the test town starts with unlimited money on, so the late-rescue check saw a bill of 0. The test now turns unlimited money off before that fire. The check itself is unchanged and now sees the real bill (1200).
2. `game/owner_building_bake.gd`: gpt/style-b's new check "Pathless texture averages stay separate" failed because `_average_colour` still keyed by `resource_path`. It now uses the same `_texture_key` as the other caches.

## Tests
Run here on a copy without `assets/models` (the full model import takes about 40 minutes, longer than the time left):
- All 22 test files the merge changed or added: pass, except lines that need the model files (same lines fail on `claude/final` in the same copy).
- Full suite (3 parts), joined branch against `claude/final` in the same copy: the same 507 failing lines on both (all model files missing, plus the slow-machine benchmarks), after the two repairs above. Two benchmark lines swapped (timing).

## Not checked
- The full suite with the real model files (about 480 of the failing lines need them). GitHub's tests do not run on pull requests into `claude/final`.
- The Windows build (not started, as asked).
- 👀 LOOK AT THIS: `docs/progress/duet/wheel-roads.png`, the Roads wheel after the join (copy without models, so no buildings). It matches the approved wheel look. The new one-way road picture from `ag2/menu-pictures-roads` is a slanted 3D card, unlike the flat road pictures beside it.

# Duet play, 2 January afternoon (branch `claude/duet-play`)

Job 2: play the joined game with the real models, look for freezes, run the full tests with the real models, fix what fails.

## What I played
- The Big City sample (Union Harbor, 32,971 people, 1,931 buildings) three times with drawing on (`tools/freeze_check.gd`, new: 12 camera stops near and far, the game running for the second half). No freeze in any run: all 1,080 frames drawn each time. Slow frames: run 1 had 11 frames of 1 to 10 seconds (the first frames, while pictures and models load; the test suite ran at the same time), runs 2 and 3 one frame each of about 1.6 seconds. Software drawing on this machine, so these are not laptop numbers.
- `tools/final_check.gd`: new city from the region map, roads, zones, power, water, police, 12 months, Save and Quit, load, then all four sample plots.

## What I found and fixed
1. **Nothing grew in a new city.** Since the style B fix "seed utility networks only from operational sources" (came in with PR 886 this morning), a plant still being built is not a source, and when it opened nothing found the network again (the daily sharing keeps the old reach). No lot got power, so a new city stayed empty. `MegaProjects.step_month` now recomputes the utilities when a plant or water source opens. Test: `test_utilities.gd` "Once the plant opens, the zoned land along its road has power" (fails without the fix).
2. Same cause for a plant mended after a disaster: `RepairCrews._mend` now recomputes. Test: "A mended plant powers the street again".

## Tests with the real models
Full suite, three parts, with the real import: parts 1 and 3 pass completely; part 2 fails only two speed checks ("20,000 picks stay quick" 1,611 ms, "50k pop benchmark ... slowest whole day under 90 ms" 100.5 ms). Both are timing lines owned by the speed work, and the freeze runs were using the machine at the same time. Not changed.

## Not checked
- The Windows build (not started, as asked). Frame rates on a real graphics card.
- The new join work (`ag2/menu-pictures-zones-services`, newest `gpt/style-b`) and `auto/models-import`: not mine for this job.
