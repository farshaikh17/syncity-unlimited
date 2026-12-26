# Testing register (V3-881)

**Every AI reads this before testing anything.** One register so nothing is tested twice. Brief: `docs/briefs/47-testing-and-sample-cities.md`.

Rules:
1. Test only rows you own. To take a free row, put your name in Owner in your draft pull request first; an open pull request on a row means it is taken.
2. When done, write the version tested (the short commit of `main`), the date and the result (**pass** or **fail**), in the same pull request as the test.
3. A fault gets the next free `V3-9xx` number. Write it in Fault and add it to "Faults" with who fixes and who rechecks (the fixer fixes and reruns the test; the plan thread's review is the recheck).
4. A row with a result is **not run again** unless a file in "Covers" changed since the version tested: `git log <version>..origin/main -- <files>` shows nothing means skip it. GitHub already reruns every `tests/test_*.gd` on each pull request, so never rerun those by hand.

## Checks

| ID | What | Covers | Owner | Version | Result | Fault |
|---|---|---|---|---|---|---|
| T01 | New city on every map type and Mumbai, each start option | `sim/land_gen.gd`, `sim/map_types.gd`, `sim/city_options.gd` | OpenCode | | | |
| T02 | Save, load, autosave, checkpoints | `sim/save_load.gd`, `sim/save_files.gd` | OpenCode | | | |
| T03 | Undo and redo of every tool | `sim/undo_history.gd`, `sim/command_bus.gd` | OpenCode | | | |
| T04 | Every menu button and card does what it says | `ui/` | free, **wait for the new menus** (V3-880) | | | |
| T05 | Help topics match the game | `sim/help_topics.gd` and what each topic names | OpenCode | | | |
| T06 | Zoning and density over 10 game years | `sim/growth.gd`, `sim/lot_subdivider.gd` | ChatGPT | `108e505` (25 December) | pass ([#541](https://github.com/farshaikh17/syncity-unlimited/pull/541)) | |
| T07 | Roads and transit over 10 game years | `sim/road_*`, `sim/transit*` | ChatGPT | `108e505` (25 December) | pass ([#544](https://github.com/farshaikh17/syncity-unlimited/pull/544)) | |
| T08 | Utilities and services over 10 game years | `sim/utilities.gd`, `sim/services.gd`, `sim/civics.gd` | ChatGPT | | | |
| T09 | Money and loans | `sim/budget*`, `sim/lending.gd` | ChatGPT | | | |
| T10 | Research | `sim/research.gd` | ChatGPT | | | |
| T11 | Ages (after V3-702) | ageing files | ChatGPT | | | |
| T12 | Seasons and disasters | `sim/weather.gd`, disaster files | ChatGPT | | | |
| T13 | Speed at 50,000 and 200,000 people | `sim/` | ChatGPT | | | |

## Already covered by automatic tests (do not repeat)
V3-828 to V3-833 (scenarios, buildable land, transit modes, city styles, cheats, mod loader), V3-802 (sample city runs a year), V3-850 to V3-862 and V3-871 to V3-873 (module tests). V3-863 to V3-870 are claimed by ChatGPT (#533, #534).

## Faults

| Task | From | What is wrong | Fixes | Rechecks | State |
|---|---|---|---|---|---|

## Open green draft PRs

All PRs below are open drafts with GitHub Headless Tests green. None are merged or passed before merge.

| Pull request | State |
|---|---|
| #459 | in draft review — CI green |
| #482 | in draft review — CI green |
| #497 | in draft review — CI green |
| #500 | in draft review — CI green |
| #506 | in draft review — CI green |
| #509 | in draft review — CI green |
| #545 | in draft review — CI green |
| #547 | in draft review — CI green |
| #548 | in draft review — CI green |
| #550 | in draft review — CI green |
| #551 | in draft review — CI green |
| #552 | in draft review — CI green |
| #553 | in draft review — CI green |
| #554 | in draft review — CI green |
| #555 | in draft review — CI green |
| #556 | in draft review — CI green |
| #557 | in draft review — CI green |
| #558 | in draft review — CI green |
| #559 | in draft review — CI green |
