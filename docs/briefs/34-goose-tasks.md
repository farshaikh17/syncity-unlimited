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
