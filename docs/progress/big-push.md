# Big push, 2 January (thread "Finish Syncity for today's build")

Goal: everything finished, tested and merged into `claude/final` before 2:30 PM India time goes into the Windows build.
Jobs come from the 2 January brief (education and the farming town are done by another chat; not here).

## How to test here
CI does NOT run on pull requests into `claude/final` (it runs only for `main`), so run the tests yourself:
1. Godot 4.8 to `~/.local/bin/godot`; run CI's `sed` on `assets/**/*.import` (compress mode 2 to 0), then `godot --headless --path . --import --quit` (about 40 minutes the first time, 10 the second).
2. `godot --headless --path . --script res://tools/run_tests_wait.gd -- test_a.gd test_b.gd` runs only the named files and waits for tests that wait for frames. Never `git add -A` (thousands of `.import` files change).

## Job status
1. Save and load and settings: **merged** (PR 861): already in claude/final, checked against the list (see below); no code change needed.
2. Complete region: **merged** (PR 862).
3. Big buildings rise in stages: **merged** (PR 863).
4. City Hall in the wheel look: **skipped**, `docs/UI-PREMIUM.md` on main does not say "Corrected 2 January" at the top.
5. Last check: **done** (PR for `claude/push-5-check`): `tools/final_check.gd` (region, new city, build, 12 months, save and quit, load, all four sample plots) passes; full suite: parts 1 and 3 pass, part 2 only fails the two 50k-city speed benchmark lines (slow machine, known). Pictures: `tools/final_pictures.gd`.

## Job 1: what exists (read in the code, then the save/settings tests run)
- Named saves: `SaveFiles.named_path`, menu row "Save named copy"; save cards show the city picture, date, people and money (`MainMenu._save_card`).
- Replace asks first (`Main._request_manual_save`); Delete asks first (`MainMenu._confirm_delete_save`).
- Autosave every 3 game months or 3 minutes and on quit, last 3 automatic copies kept (`AUTOSAVE_MONTHS`, `SaveFiles.AUTOSAVE_HISTORY_KEPT`).
- Old saves load; a damaged save is refused with a message and nothing is replaced (`tests/test_load_city_safety.gd`).
- Settings in `user://settings.json`: full screen, window size (a list of sizes, not a free drag), music, sound, ambience and effects volume, edge scrolling, camera speed.
- Not there: a window size the player drags to by hand is not remembered, only the listed sizes.

## Job 2: the region
- `sim/region_samples.gd`: four samples put on plots once per region (3 town plots + the smallest empty plot); `RegionMap.samples_done` is saved.
- Opening one on the region map (`RegionWorld.sample_requested` -> `WorldHost.open_sample` -> `Main._load_city(path, plot)`) copies it to the player's saves, binds it to that plot and starts it paused.
- New files: `assets/showcase/grown_harvest_vale.city` (farming town, 320 people, 23 farms) and `grown_ironworks.city` (industrial city, about 890 people), made by `tools/make_region_samples.gd` (MODE=farm or industrial, SAVE=1). Both also appear in the New City sample list.
- Test: `tests/test_region_samples.gd`.

## Job 3: rising buildings
- `BuildingView.rising_stage_of` / `rise_fraction`: a big new building (density 2 or more, or 9 m and taller; not a small home) is drawn at a quarter, half, three quarters and nine tenths of its height in four steps, then full height. The scaffolding is unchanged.
- Test: `tests/test_rising_buildings.gd`.
