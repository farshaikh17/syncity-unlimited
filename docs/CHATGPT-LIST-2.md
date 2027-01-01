# ChatGPT list (2 January)

**Safar plays this evening. Every screen must be pushed by 2:00 PM IST on 2 January. The look first, extras later. Push each finished screen at once.**

**Both chats: fetch first and start from the newest `gpt/style-b`.** The main menu panels and the building pop-up are **DONE** and merged into it (pull request 810), together with `gpt/screens` as it stood then.

## ▶ DO THIS NOW: chat 1 (branch `gpt/style-b`, pull request 618)
1. ~~Theme, fonts and dark/light switch.~~ **DONE** (pushed 00:44 IST). Do not redo.
2. The playing screen, with the side menu and every build menu. **Fault to fix: in dark mode the news ticker at the bottom stays white and cannot be read.**
3. The transport, road and lane panels, then map views and district names (taken over from chat 2).
4. N1, N2 and the approved screens (details below).

## ▶ DO THIS NOW: chat 2 (branch `gpt/screens`, own draft pull request)
1. ~~Theme on saves, music and the notices list.~~ **DONE** (pushed 00:51 IST). Do not redo.
2. City Hall with budget, taxes and ordinances; settings; new city; graphs; advisers; guide; trade; loading screen.
3. Then your other open jobs (details below).

Use chat 1's theme file and never make your own. Merge `gpt/style-b` into your branch for the theme.

## ✋ Taken: neither chat touches these
The **main menu panels**, the **building pop-up**, and the **warnings and notices over the map** belong to the Claude thread "Build the new main menu look". (The notifications list stays with chat 2.)

**CLAIMED by a Claude thread (2 January, 01:05 IST), not chat 1's:** the warnings and notices over the map. The building pop-up and main menu panels, claimed with them, are **done** (pull request 810). **Merge `gpt/style-b` before you start a run.**
**DONE (2 January, 02:00 IST):** all three are in `gpt/style-b` (pull requests 810 and the warning-banner one after it). Merge that branch before you start a run. Seen while testing, for chat 1: the news ticker at the bottom stays white and unreadable in dark mode.

## Every run, both chats
1. **Continue where you stopped.** The two chats share one 5-hour limit and can be cut off without warning. Read your progress file (`docs/progress/style-b.md` or `docs/progress/screens.md`; start it if it is missing) and your branch's last commits. Finish the half-done piece first. If a job is marked done or taken, go to the next one. Do not redo or recheck what is pushed.
2. Work in small pieces (one screen, one part). Push each as soon as it is complete, with the progress file in the same commit: current job, what is pushed, what is half done and in which files, the exact next step.
3. Read `docs/NEXT-VERSION.md` (it wins over this list) and `docs/RULEBOOK.md`. Merge `claude/final` into your branch when it changes.
4. Follow `docs/UI-PREMIUM.md`; do not invent looks. When a screen's spec is in `docs/ui-premium-screens/`, follow it. When `docs/SCREEN-REVIEW.md` exists, fix what it lists for your screens. Do not wait for either, or for Safar.
5. Colours, fonts and sizes come from the theme, never written into a screen file. Your screens must fit at 1366x768 and 1920x1080, with a test.
6. No local Godot or git is normal: work through the GitHub connector and read the "Godot Headless Tests" result. If it cannot be run, write "untested". Never force-push, weaken or delete a test, or merge your pull request. Keep old saved cities loading.
7. No levels or unlocking anywhere.

---

# Job details

## Chat 1
N1. Build-menu icons made from the real 3D models, so each button shows what will be built.
N2. Hide every unfinished feature and building from the player until it works.

**The side menu** (`docs/mockups-approved/side-menu.jpg`): one rail and drawer for every tool, dockable left or right and remembered, replacing the bottom tool tray. Every item has a picture icon; use the approved set in `assets/icons/menu_x4b/`. Keep the Needs & Demand drop-down (`demand-dropdown.jpg`); no power and water bars on top. Every tool menu works the same way. Nothing clipped or overlapping (the `$3,000` price in Mines & Wells was cut off). Make the upgrade preview label small and readable. "Why is this not growing" and policies pop-ups over the map are taken (above).

**Approved screens** (`docs/mockups-approved/`): the playing screen as in `city-screen`, without power and water bars; the tool tray as in `tool-tray-and-popup`; Small, Medium and Big sizes as in `settings-sizes` (chat 2 builds the Settings page, you make the sizes work on your screens).

L7. One shared theme file for colours, fonts and spacing, so an approved design can be swapped in without touching each screen. (done)
L21. Bus, tram, train and metro line editing: add, move and delete stops; show riders and earnings; price slider per transport type.
L22. Traffic controls logic: signals, turning lanes and signs chosen by the game, changeable by the player at a junction.
L23. District names the player can change. Achievements and rewards are Antigravity's job 23.

**Chat 1, later (after the look is done):** 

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

## Chat 2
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
- **Done:** the theme (chat 1); its look on saves, music and the notices list (chat 2); S3 soundtrack fix (in `claude/final`, not yet listened to); S1 speed; land jobs 3 and 9.
- **Moved to the Claude thread "Build the new main menu look":** main menu panels, building pop-up (including L9 and faults P11 and P12), warnings and notices over the map.
- **Moved to Sakshi's Claude:** S2, S4, 9, 10, Part 2 (levels and unlock gates), T3, T5, T6, T8, T9, T10, L26.
- **Moved to other AIs:** L17 money, achievements, speed, the model checker, living city jobs.
- **Dropped:** the three-screen picture sample. Claude takes the game pictures.
- The longer history of this list is in git.
