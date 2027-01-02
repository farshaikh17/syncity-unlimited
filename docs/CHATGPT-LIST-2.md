# ChatGPT list (2 January)

**One chat only: "Style B", every 2 hours.** The screens chat is retired; what it pushed is already in `gpt/style-b`. Branch `gpt/style-b`, pull request 618. **Fetch first and start from the newest `gpt/style-b`.**

**Merge `claude/final` into your branch before you do anything else.** The old left rail and drawer are gone: drop any half-done work on them, including the road and bridge picture piece.

## ▶ FEATURES FIRST (2 January, from Safar)
This section comes before everything below. The page is `docs/FEATURES-LEFT.md`. Prove your own feature works with one small test before it joins `claude/final` (an unproven fix stopped all power in new cities). No long soak runs, speed work or general bug hunts until your feature jobs are done.
**Faults Safar reports after playing tonight's build go here and come first (none yet).**

1. F1 place of worship and the other civic buildings: each unlocked, gives a benefit, visibly changes the city.
2. F2 prison and toxic waste dump you can build: money in, land value down nearby, removable.
3. F3 the passenger station also handles freight and upgrades into a grand station.
4. F4 one ferry terminal upgraded step by step: cars, harbour, cruise ships.
5. F5 to F7: advisers' to-do list (`sim/adviser_todo.gd`), building ageing (`sim/building_life.gd`), player-made policies (`sim/policy_maker.gd`).
6. F8 to F10: connect Gemini's commuters, land tools, and map seed and views from Drive.
7. F11 district styles, F12 car-free streets, F13 volcano.
8. V1 menus: larger pictures, descriptions for the 66 long-named tools, sewage pictures. One button for near-copies only after Safar agrees.
9. Then jobs 5 and 6, the Later list, and last the bug hunt (job 4).

Gemini writes F1 to F4 and F11 to F13 whole (Drive, Results 2 / GAME_CODE / JOB F-number, order 18): connect its code, and write it yourself only if it is not there yet. Skip L14 (the plan says no tutorial). Mega projects, regions, heritage, stations' crowds, sound and the Indian version are Sakshi's: leave them.

## Older run order (after FEATURES FIRST)
Do these in order. Go straight on to the next job without stopping, and push after each. After a limit, continue with the exact next step in your progress file.

Jobs 1 to 3 (policies, trade, farming seasons) are **DONE** and pushed on `gpt/style-b`.

4. **The rest of BUG HUNT, before job 7.** Faults 1 to 26 are reviewed (fixed or handed on). **Continue from 27:** 27 to 29, then every later entry (W1-01-A onwards). Copy on `main`: `docs/gemini-code/BUG-HUNT.txt`; the Drive document may hold newer ones. Check each against the code first, with a test. Skip roads and traffic.
5. **SCREEN_TEXTS.json:** explanations for every button and building, kept as data that any screen can read.
6. **Working logic, plain look,** for: the trade page; a controls list and own keys; history for graphs; a clickable list of warnings.
7. Then the rest of **Later** below, from the top.

Building ageing follows when Gemini has finished it.

**Styling:** apply the wheel look (`docs/UI-PREMIUM.md`) to the **Build confirm dialog only**, then go on with the bug hunt. All other old screens (settings, graphs, advisers, guide, trade, new city and the rest) belong to Sakshi's screens chat (`claude/screens-*`): stop styling them. **No text may touch or nearly touch the edge of its box or circle**, also with the longest names at 1366x768.

**Do not touch** the playing screen, the wheel, the top line, the building pop-up, City Hall (Sakshi's screens chat restyles it), save and load, autosave, remembered settings (already done), the map views (the screens chat too), or roads and traffic. Put data and functions in `sim/` or in their own screen files, so nothing clashes.

**Gemini's files:** Drive, SYNCITY QUEUE 11 order 9: https://drive.google.com/drive/folders/1XAzjOdL5PPTOISgrbh2vjcqkDNKMDmUn . BUG HUNT: https://docs.google.com/document/d/1FwOaLW0mRVW_aeS7TDMDKsymwt3hbtSZZO3HLXfudQ8/edit . SCREEN_TEXTS.json: https://drive.google.com/file/d/1wOYdO5rzDWzW4kxxXS5x86XR12aZw4qB/view . If you cannot open Drive, use the copies on `main`: `docs/gemini-code/policies/`, `docs/gemini-code/trade/`, `docs/gemini-code/farming/`, `docs/gemini-code/BUG-HUNT.txt` and `docs/gemini-code/SCREEN_TEXTS.json` (reference only, NOT RUN).

## The week (to 9 January): never stop
**Faults from Safar's play test go here, and come before everything below (none yet).**
After the jobs above and **Later**:
- W1. Connect and test Gemini's code as it appears in Drive, Results 2 / GAME_CODE: commuters, land tools, map seed and views (these replace writing the matching Later land jobs yourself).
- W2. Connect and test Gemini's mega project rules and district styles. The building sets and regions themselves are not yours.
- W3. Phones and Mac: follow Gemini's PHONES AND MAC PLAN, one screen or input at a time, without breaking Windows.
- **Standing job, so a run is never empty:** pick the weakest part of your own area (a screen that does nothing useful, a logic path with no test, a fault in BUG HUNT added since last time), fix it, and add a test. Do not redo finished work.

## Every run
1. **Continue where you stopped.** A run can be cut off without warning. Read `docs/progress/style-b.md` (start it if missing) and your branch's last commits. Finish the half-done piece first. Do not redo or recheck what is pushed.
2. **Use the whole 5-hour limit well:** take a whole numbered job in a run where you can.
3. Push small pieces as soon as each works, with the progress file in the same commit: current job, what is pushed, what is half done and in which files, the exact next step.
4. Read `docs/NEXT-VERSION.md` (it wins over this list) and `docs/RULEBOOK.md`. Merge `claude/final` into your branch when it changes.
5. Colours and fonts come from `WheelStyle` (`ui/wheel_style.gd`), never written into a screen file. Screens must fit at 1366x768 and 1920x1080, with a test.
6. No local Godot or git is normal: work through the GitHub connector and read the "Godot Headless Tests" result. If it cannot be run, write "untested". Never force-push, weaken or delete a test, or merge your pull request. Keep old saved cities loading.
7. No levels or unlocking anywhere. No speed or texture-lightening work: a Claude speed chat owns it. Never start several background file loads at once: Godot 4.8 can freeze for good.
8. **Job numbers in titles:** when a job is finished and merged, or finished on its branch, put "Job <number> done" in the pull request title, so the dashboard can be updated from it.

---

# Later, only after jobs 1 to 6

## Logic

L8. Demand and needs data for the new drop-down: homes, shops, industry, offices, power, water, fire and police, schools, and the top three things people want.
L10. Cost preview while dragging roads and zones, with a red state when money is short.
L11. One de-zone tool, and a confirmation with the refund before a large bulldoze (undoing a bulldoze is being brought in by Sakshi's Claude).
L12. Call rubbish "garbage" everywhere the player can read it, and put coal and other mines on their own menu tab (the coal mine refusal message is being brought in by Sakshi's Claude).
L27. A long unattended test: run 50 game years on the three sample cities with no errors, and report what broke.
11. **Moved to the speed chat:** lighter textures. Do not do it.
A. Everything in `docs/CHATGPT-JOBS.md` (bridges and transport, street lamps, Parks menu sports).
T4. Hundreds of models in one city: find and fix errors and missing files. Do not lower looks. (Frame rate belongs to Sakshi's Claude.)
T11. Keep the Windows export working: check the export settings and that no file is missing. (Making the build smaller belongs to the speed chat.)

Land jobs, also later:
Checked in the code of `claude/final` and pull request 731 on 31 December (read, not played). `claude/final` already has the earlier `gpt/land-maps` work, so **read the code there before you write anything**, and build only what is listed as left. The numbers are the old job numbers.

1. Terraforming. Built: raise, lower, level, smooth, slope, river, lake, brush size and cost preview. **Left:** a strength control on the Land screen, and undo and redo for land tools.
2. Water and landforms. Built: digging rivers and lakes, raising hills. **Left:** tools for sea coast, mountains and cliffs; test that water, roads, bridges and buildings stay right.
4. Map maker. Built: the kind of land is chosen on the New City screen, and random region maps with a seed are in pull request 731. **Left:** let the player see and type the seed on the New City screen.
5. Heat maps. Built: the switcher, legend and views for traffic, pollution, land value, crime, fire, health, schools, power, water, noise and more. **Left:** happiness and fire risk.
6. Click a spot to see why. Built: service views show why a building is not covered. **Left:** a click explanation for the other views.
8. Region play. Built: buying and selling power and water and sending garbage away. **Left:** commuters between cities.

Done, do not redo: 3 (shaping land and planting forest is free before the city is founded) and 9 (buying land and extra road and rail exits; pull request 731 does it on the random maps).

## Saving, settings and help
L3. A real back way everywhere: Escape closes the top panel, then opens the pause menu; every panel has a close button.
L5. Keys: a controls list in Settings and rebindable keys for pause, speeds, bulldoze, rotate and map views.
L6. Interface scaling: text and panels stay readable at 1280x720, 1366x768, 1920x1080 and 2560x1440, with no overlap; show a screenshot of each.
L13. Notifications list: every warning can be clicked to move the camera to the place; no repeat spam.
L14. First-city tutorial logic: short steps that tick themselves off, can be skipped and replayed.
L15. Statistics history for graphs: population, money, happiness, jobs, pollution, traffic, saved with the city.
L24. Photo mode: hide all panels, free camera, save a picture.
L25. **Moved to the speed chat:** loading progress and freezes. Do not do it.
B. Trade page; ticket prices with expected riders and money; controls page and small-screen check; city news and renaming.
From `docs/PLAYTEST-2.md`: the in-game guide looks premium (14); the player can change the size of menus and bars (20); a way back from a city to the main menu (the button in the game, not the main menu panels themselves).

---

# Done or moved (do nothing here)
- **Done:** the theme; its look on saves, music and the notices list; S3 soundtrack fix (in `claude/final`, not yet listened to); S1 speed; land jobs 3 and 9.
- **Moved to the Claude thread "Redesign the game's menus":** the wheel menu.
- **Moved to Sakshi's "big push" chat:** save and load, autosave, remembered settings.
- **City Hall** is Sakshi's screens chat's job.
- **Moved to Sakshi's Claude:** the map views.
- **Moved to Sakshi's Claude:** S2, S4, 9, 10, Part 2 (levels and unlock gates), T3, T5, T6, T8, T9, T10, L26.
- **Moved to other AIs:** L17 money, achievements, speed, the model checker, living city jobs.
- The longer history of this list is in git.
