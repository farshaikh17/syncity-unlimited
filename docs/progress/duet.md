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
