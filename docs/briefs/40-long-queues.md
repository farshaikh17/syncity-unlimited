# 40. Long queues for Goose and OpenCode chat 5 (24 December)

Do the tasks in the order below, one after another. **Do not stop between tasks, do not wait for a review or a merge, and do not use anything that needs the owner to press a button or answer a question.** Each task gets its own new branch from the latest `main` and adds only its own test file (plus its `.uid` if Godot made one). Never edit game code, data, another test or the test runner. Never merge.

Every check must show something change or a real value: not "it does not crash", and never a check that accepts two opposite results ("saved or burns out"). If you believe a check fails because the **game** is wrong, do not weaken it: do not push that task, write down what you saw, and go on to the next. The final report lists every task with its branch and result.

## Goose (one chat)

Push the branch only. **Do not open pull requests** (the plan thread opens them). Run the whole test suite before every push, with 900 seconds; the two 50,000-population timing checks may fail on this laptop. If a run times out, run it once more; if it times out again, stop. Give your copy's full path after `--path` and never close Godot by name.

1. **V3-735** on the existing branch `goose/V3-735-fires-2`: in `tests/test_goose_fires.gd` call `world.services.recompute(world)` after placing the fire station and the house, before `ignite()`; check `saved_total == 1`, `lost_total == 0` and the building still exists. Add a second new world with no fire station and check the fire ends with `lost_total == 1` and the building gone. Remove "saved or burns out".
2. Then, each on `goose/<task>-<name>-2` with `tests/test_goose_<name>.gd`, at least 6 checks. The functions are listed in brief 34 (V3-736 to 754) and `sim/` (760 to 762):
   V3-736 milestones, V3-738 side_walks, V3-748 repairs, V3-749 road_wear, V3-752 pollution, V3-753 transit_planner, V3-754 desirability, V3-760 road_extras, V3-761 neighbours, V3-762 land_gen.
   Older tries at some of these are on GitHub and failed: write them fresh. After changing services or roads, refresh whatever the code reads (for example `services.recompute`) or step days with `world.tick()`.

## OpenCode chat 5: tests that protect the release

No Godot on the laptop: the draft pull request's GitHub check is the test run. Open each draft pull request yourself with `gh`, body's first line `Claimed by: OpenCode`. Wait for its check; if red, fix at most twice, then leave it as a draft, write why in the body, and go on. Files are `tests/test_oc_<name>.gd`, class `TestOC...` with `static func run(assert_fn: Callable) -> void`, built like `tests/test_oc_bus_lanes.gd`.

1. **V3-820** `town_lives`: a new city with roads, the three zones, power and water, run for 24 months with `world.tick()`: people arrive, and the population at the end is above zero and not far below its peak.
2. **V3-821** `place_services`: every entry in `data/services.json` that a player can build is placed on flat land through the command bus, costs money, and undo gives the money back and removes it.
3. **V3-822** `data_links`: every file in `data/` parses, and every name one file uses from another (unlocks, upgrades, costs) exists.
4. **V3-823** `help_and_cards`: every build card and tool a player sees has a name and a help topic in `sim/help_topics.gd`.
5. **V3-824** `undo_roads_zones`: roads, zoning, bulldozing and terrain tools each cost what they say and undo back to the same map and money.
6. **V3-825** `money_long_run`: loans are taken and repaid, taxes change the monthly income, and funds never become non-numbers over 120 months.
7. **V3-826** `disasters_recover`: each disaster damages something, and the city still ticks for 12 months afterwards with people in it.
8. **V3-827** `wide_world`: the public functions of `sim/wide_world.gd`.

A red check here may be a real fault. Say which in the report instead of bending the test.
