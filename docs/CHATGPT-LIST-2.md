# ChatGPT list (2 January)

**One chat only: "Style B", every 2 hours.** The screens chat is retired; what it pushed is already in `gpt/style-b`. Branch `gpt/style-b`, pull request 618. **Fetch first and start from the newest `gpt/style-b`.**

**The look of the game is now owned by the Claude thread "Redesign the game's menus".** Safar picks a design from mock pictures first. Until that design is on main, build what works, not how it looks.

## ▶ DO THIS NOW, in this order
1. Finish and push the road and bridge picture piece that is half done. **Then stop all visual work on screens** until the new design is on main.
2. **Policies, trade, and crop seasons with farm income:** connect Gemini Worker 5's code (marked NOT RUN), make it really work, and test it. Do not rewrite it from scratch. Then **building life**, the next one from Worker 5. Code: https://drive.google.com/drive/folders/1XAzjOdL5PPTOISgrbh2vjcqkDNKMDmUn (also see order 9 in SYNCITY QUEUE 11). Sakshi's Claude no longer does these.
3. **Fix the 18 faults** in Gemini's document BUG HUNT (https://docs.google.com/document/d/1FwOaLW0mRVW_aeS7TDMDKsymwt3hbtSZZO3HLXfudQ8/edit). Check each against the code first, and add a test for each. Skip roads and traffic.
4. Put **SCREEN_TEXTS.json** into the game: the short explanations on buttons and buildings. https://drive.google.com/file/d/1wOYdO5rzDWzW4kxxXS5x86XR12aZw4qB/view
5. **Make the screens work** (City Hall, trade, graphs, settings, new city): every button does something real, with a plain look for now. The Build confirm dialog still has the grey default look: list it in your progress file for the design.
6. **Only once the new design is on main:** apply it to all remaining screens, following Claude's finished playing screen.

**If you cannot open a Drive link:** write `NEEDS DRIVE FILES:` and the names at the top of your progress file, push, and go on to the next job. Claude will copy them into the repo.

The warnings and notices over the map, the building pop-up and the main menu panels are not yours.

## Every run
1. **Continue where you stopped.** A run can be cut off without warning. Read `docs/progress/style-b.md` (start it if missing) and your branch's last commits. Finish the half-done piece first. Do not redo or recheck what is pushed.
2. **Use the whole 5-hour limit well:** take a whole numbered job in a run where you can.
3. Push small pieces as soon as each works, with the progress file in the same commit: current job, what is pushed, what is half done and in which files, the exact next step.
4. Read `docs/NEXT-VERSION.md` (it wins over this list) and `docs/RULEBOOK.md`. Merge `claude/final` into your branch when it changes.
5. Colours, fonts and sizes come from the theme, never written into a screen file. Screens must fit at 1366x768 and 1920x1080, with a test.
6. No local Godot or git is normal: work through the GitHub connector and read the "Godot Headless Tests" result. If it cannot be run, write "untested". Never force-push, weaken or delete a test, or merge your pull request. Keep old saved cities loading.
7. No levels or unlocking anywhere.
8. **Job numbers in titles:** when a job is finished and merged, or finished on its branch, put "Job <number> done" in the pull request title, so the dashboard can be updated from it.

---

# Later, only after jobs 1 to 6

## Logic

L8. Demand and needs data for the new drop-down: homes, shops, industry, offices, power, water, fire and police, schools, and the top three things people want.
L10. Cost preview while dragging roads and zones, with a red state when money is short.
L11. One de-zone tool, and a confirmation with the refund before a large bulldoze (undoing a bulldoze is being brought in by Sakshi's Claude).
L12. Call rubbish "garbage" everywhere the player can read it, and put coal and other mines on their own menu tab (the coal mine refusal message is being brought in by Sakshi's Claude).
L27. A long unattended test: run 50 game years on the three sample cities with no errors, and report what broke.
11. Make model textures lighter (compression), measure graphics memory before and after.
A. Everything in `docs/CHATGPT-JOBS.md` (bridges and transport, street lamps, Parks menu sports).
T4. Hundreds of models in one city: find and fix errors and missing files. Do not lower looks. (Frame rate belongs to Sakshi's Claude.)
T11. Keep the Windows export working: check the export settings and that no file is missing. The last build was 1.53 GB, mostly imported model textures; say what can be made smaller without changing how anything looks.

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
L1. Save and load screen logic: named save slots with a small picture of the city, date and money, overwrite and delete with a confirmation, old saves still load.
L2. Autosave every few game months and on quit, keeping the last three; a damaged save must never crash the game.
L3. A real back way everywhere: Escape closes the top panel, then opens the pause menu; every panel has a close button.
L4. Settings that work and are remembered: window size and full screen, separate music and sound volume, day and night on or off, edge scrolling, camera speed.
L5. Keys: a controls list in Settings and rebindable keys for pause, speeds, bulldoze, rotate and map views.
L6. Interface scaling: text and panels stay readable at 1280x720, 1366x768, 1920x1080 and 2560x1440, with no overlap; show a screenshot of each.
L13. Notifications list: every warning can be clicked to move the camera to the place; no repeat spam.
L14. First-city tutorial logic: short steps that tick themselves off, can be skipped and replayed.
L15. Statistics history for graphs: population, money, happiness, jobs, pollution, traffic, saved with the city.
L24. Photo mode: hide all panels, free camera, save a picture.
L25. Loading screen with real progress, and no freeze when opening menus or starting a city.
B. Trade page; ticket prices with expected riders and money; save and load page with pictures; controls page and small-screen check; city news and renaming.
From `docs/PLAYTEST-2.md`: the in-game guide looks premium (14); the player can change the size of menus and bars (20); a way back from a city to the main menu (the button in the game, not the main menu panels themselves).

---

# Done or moved (do nothing here)
- **Done:** the theme; its look on saves, music and the notices list; S3 soundtrack fix (in `claude/final`, not yet listened to); S1 speed; land jobs 3 and 9.
- **Moved to the Claude thread "Redesign the game's menus":** how every screen looks, including the side menu, build menus, icons and hiding unfinished items from the menus.
- **Moved to Sakshi's Claude:** S2, S4, 9, 10, Part 2 (levels and unlock gates), T3, T5, T6, T8, T9, T10, L26.
- **Moved to other AIs:** L17 money, achievements, speed, the model checker, living city jobs.
- The longer history of this list is in git.
