# 34. Goose's tasks. One at a time, in this order

Rules: section 10 of `docs/WORKING-TOGETHER.md`.

- Start every task from a fresh `main` (`git checkout main && git pull`, then the new branch).
- Commit only the files the task names, plus the `.gd.uid` file Godot makes for a new script. Leave any other changed file out.
- If you cannot open the pull request without the owner pressing something, push the branch and carry on: the Sim City project opens it.
- On the owner's laptop two timing tests for a 50,000-person city can fail on `main` too. That is expected; any other failure is not.

**Test command for every task** (from the repository folder; use the full path to the Godot 4.8 program if `godot` is not found):

    godot --headless --path . --import --quit
    godot --headless --path . --script res://tests/test_runner.gd

It passes when the last line is `PASSED: All tests passed.` **and** the output has no `SCRIPT ERROR`. If you cannot run Godot, say so in the pull request; GitHub's check "Godot Headless Tests" then decides, and it must be green.

## G1 (trial): V3-607, a seaport must stand on the shore
- **Files:** `data/services.json`, `tests/test_goods.gd`, `ui/toolbar.gd` (only those the patch changes).
- **Steps:** `git apply docs/handoff/V3-607-seaport-on-shore.patch`, read `git diff`, run the tests, commit, push, open the pull request.
- **Finished:** the diff is exactly the patch and the tests pass.

## G2: V3-730, tests for the small queue used by route finding
- **Files:** new `tests/test_min_heap.gd` only. **Do not change** `sim/min_heap.gd`.
- **Copy the shape of** `tests/test_help_topics.gd` (`class_name TestMinHeap`, `static func run(assert_fn: Callable) -> void`). The runner finds new test files by itself.
- **Check:** a new heap is empty, size 0, `peek_key()` is `INF`; pushing keys out of order then popping gives values smallest key first; equal keys all come out; `clear()` empties it; push and pop mixed still gives the right order.
- **Finished:** tests pass and the new lines show `[PASS]`. If a check fails because `min_heap.gd` is wrong, do not fix it: report it.

## G3: V3-731, Help topics for Parking and Rubbish
- **Files:** `sim/help_topics.gd`, `tests/test_help_topics.gd`.
- **Copy** the form of the other entries in `TOPICS` (title, tags, text). Add two, in plain words for a beginner.
- **Say only what the game does.** Read `sim/parking.gd`, `_step_garbage` in `sim/civics.gd`, the lines with "parking" or "garbage" in `data/services.json`, and the build cards in `ui/toolbar.gd` (Car Park, Parking Garage, Landfill, Recycling Centre, Zero Waste Tower). Parking: it is a switch in City Options; when on, shops and industry need spaces; public transport nearby halves the need. Rubbish: what takes it, and that a growing pile hurts health and the mayor's rating.
- **Test:** add `"parking"` and `"rubbish"` to the word list in the test.
- **Finished:** tests pass; searching "parking" and "rubbish" finds the new topics.

## G4: V3-732, Parking map view
- **Files:** `game/info_view_overlay.gd`, `ui/info_view_bar.gd`, `tests/test_info_views.gd`.
- **Copy** how `HOMES` is done: add `PARKING` at the **end** of `ViewMode`, a `match` line in `color_for_mode`, a helper like `_home_color`, and one entry in `VIEWS` with a label, a plain line and a two or three colour key.
- **Colours:** only on shop and industry buildings; everything else `EMPTY_LAND`. Parking switch off (`sim_world.options.parking` is false): grey. On: orange where `sim_world.parking.short_at(tile)`, blue otherwise. The plain line says it needs Parking switched on in City Options.
- **Test:** like the other checks in the test file, for off, short and not short.
- **Finished:** tests pass.

## G5: V3-733, Rubbish map view
- **Files:** the same three as G4.
- **Add** `RUBBISH` at the end of `ViewMode`, labelled "Rubbish".
- **Colours:** tiles covered by a service whose definition has `category` "garbage" (see `sim_world.services.service_buildings`, each with `origin` and `def_id`, and `get_def(def_id)["size"]`): green to red by `sim_world.civics.garbage_stress` (0 to 1). Everything else `EMPTY_LAND`.
- **Also** repaint when services change: add the mode to the `services_changed` connection in `setup`.
- **Test:** place a landfill in a test world as `tests/test_services.gd` places buildings, then check its colour and an empty tile.
- **Finished:** tests pass.

# Overnight queue (24 December)

**If you cannot run the tests on this machine, stop: get them running first (section 10 of `docs/WORKING-TOGETHER.md`) and push no untested work.** **Run the whole test command and read the result before every push.** Five of the first eight overnight branches failed GitHub's tests (V3-732, 735, 736, 737, 738): they were not merged. A branch with a `[FAIL]` line is not finished. After the last row, go back and fix those five on their own branches (merge `main` in first). V3-734, 739 and 740 are merged.

Do them in this order, **each on its own branch from a fresh `main`**, without waiting for merges. No two touch the same file. Commit and push each one before starting the next. If a pull request form needs the owner, push and carry on. **If a task fails twice, note why, leave it and go to the next.** At the end, list every task: branch, what passed, what failed.

## N1: V3-732 and V3-733 together, the Parking and Rubbish map views
Branch `goose/V3-732-map-views`. Follow G4 and then G5 above, both on this one branch, one pull request.

## N2: V3-734, fix the Rubbish help text
Branch `goose/V3-734-rubbish-help`. **File:** `sim/help_topics.gd` only. Replace the Rubbish entry's `text` with exactly:
"Homes, shops and industry make rubbish. Landfills, Recycling Centres, Zero Waste Towers and Waste Plants take it away. A very small town manages by itself. When there is not enough room for it, rubbish piles up and hurts health and the mayor's rating."
**Finished:** tests pass.

## N3 onwards: tests, one new file per task
For each row: branch `goose/<ID>-<name>-tests`, **one new file** `tests/test_goose_<name>.gd` (plus its `.uid`), `class_name TestGoose<Name>`. Change no other file.

**How:** read `sim/<name>.gd` from top to bottom. Copy the shape of `tests/test_min_heap.gd`. Where a world is needed use `SimWorld.new(42, 32, 32)`, and see how another file in `tests/` places roads, zones and buildings (`tests/test_road_actions.gd`, `tests/test_services.gd`). Write **at least 6 checks** of what the listed functions really do: the normal case, the empty case and a refused case where there is one. Each check must be able to fail (no `true` checks, no checking a value against itself). Start every message with the file's name, like "Fires: ...".

**If a check fails because the game code looks wrong:** do not change the game and do not bend the test to agree. Take that check out, and write in the pull request what you expected, what happened and the line in the code.

**Finished:** the whole test run passes apart from the two timing tests, with no `SCRIPT ERROR`.

| ID | name | functions to test |
|---|---|---|
| V3-735 | fires | ignite, step_day, engines |
| V3-736 | milestones | evaluate, is_unlocked, next_milestone, unlock_all |
| V3-737 | bus_lanes | plan, apply, stretches |
| V3-738 | side_walks | plan, apply, sides_of, decor_of |
| V3-739 | moving_out | rating_pressure, patience, average_tax, low_tax_room |
| V3-740 | lending | monthly_of, act, step_month, lent_out |
| V3-741 | districts | create, rename, remove, paint, district_at, to_dict and from_dict |
| V3-742 | missions | offered, take, drop, months_left |
| V3-743 | goals | title, met, open_goals, step_month |
| V3-744 | achievements | evaluate, is_unlocked (not load_store or save_store: they touch files) |
| V3-745 | traffic_clock | share, is_rush_hour |
| V3-746 | walk_paths | plan, apply, near, any |
| V3-747 | earthworks | plan, apply |
| V3-748 | repairs | break_road, is_hole, count, total_cost, step_day |
| V3-749 | road_wear | step_month, clear, apply |
| V3-750 | tolls | on_stretch, problem, click_cost, apply, month_income |
| V3-751 | civics | rating_word, life_expectancy, measure, step_month |
| V3-752 | pollution | step_month |
| V3-753 | transit_planner | best, forget |
| V3-754 | desirability | step_month |

## Running Godot on a shared laptop (Goose and OpenCode)

- **Give your own copy's full path after `--path`** in every Godot command, and check `project.godot` is there first. Never run Godot from a parent folder.
- **Never close Godot by name** (no `taskkill` by image name, no `Stop-Process -Name`). Stop only the process you started yourself, by its process id.
