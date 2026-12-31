# ChatGPT list: one ordered list for the one ChatGPT chat

**Read `docs/RULEBOOK.md` first, every run.**

**A new look is coming (31 December).** New fonts, buttons, panels and pop-ups are being designed. Until Safar approves its picture, prepare the single shared theme file (L7) but do not restyle. This wins over any styling instruction further down.

**One chat (31 December).** You are the Style B chat, running every 1.5 hours, and the only ChatGPT schedule. The land and maps jobs from `docs/CHATGPT-LIST-4.md` are now in this list. Work on branch `gpt/style-b` with one draft pull request (618).

**Once Sakshi's Claude has merged `gpt/style-b` into `claude/final`, merge `claude/final` into your branch before going on.** Jobs that need code found only in `claude/final` need that merge first.

**Safar, 28 December (late): technical work only.** Gemini designs every look (models, textures, screens, icons). Do not design visuals yourself; build the technical parts and wire in designs and models Safar has approved (`docs/APPROVED-MODELS.md`, `docs/mockups-approved/`). Approved models are connected to the game automatically; do not import them.

**Safar, 28 December: basics first.** European streets and every other regional or extra theme are low priority. Do them only after all basic jobs are done.

Read this file from `main` at the start of every run. Do the jobs in order, as many per run as you can finish and test. Mark nothing done that you have not tested. Claude adds jobs; the owner is Safar.

## Every run must commit
Having no local Godot and no direct git is normal for you. It never blocks a run.
- Work through the GitHub connector when git cannot reach GitHub: make small commits on `gpt/style-b`.
- GitHub's checks are your test. Read the "Godot Headless Tests" result, read the failure log, and fix what fails. Check the result of your last push before you start something new.
- If Godot is missing, try the official Godot 4.8 download; if that fails too, still write the code and its tests, push, and mark the work "untested" until the checks pass.
- A run with no commit is not acceptable. If one job is stuck, take the next one.

## Rules
- Merge `main` into your branch each run without rewriting history. Never force-push, never weaken or delete a test, never remove a feature, keep old saved cities loading.
- Do not merge your pull request: anything visible waits for Safar. Keep edits to shared files small, other chats work beside you.
- If you could not see something move or be clicked, write "not seen".
- Pictures: Safar, the owner, makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line that starts "👀 LOOK AT THIS", put the picture right in the chat, and say in one short sentence what to look at and what to decide. If the picture cannot be shown, give a direct link to it, marked just as clearly.
- End each run with 4 short lines: Status, PR link, What changed, What is left.
- Safar: no levels and no unlocking anywhere. Everything can be built from the start.

## Order
1. Unfinished menu and screen jobs (Part 1).
2. Remove every level and unlock gate (Part 2).
3. Testing and fixing (Part 3).
4. The rest of the land jobs (Part 4).
5. Living city jobs 15 to 24 (Part 5).

**Not yours:** the region map and main menu (pull request 731, branch `claude/project-thread-pzx4kn`), and every `ag/` branch with its conflicts and failing tests (Sakshi's Claude). Speed is Sakshi's Claude's too.

## Part 1: unfinished menu and screen jobs

### FIRST: build the side menu (Safar approved it, 29 December)
Build it in the game as in `docs/mockups-approved/side-menu.jpg`: one rail and drawer for every tool, dockable left or right (player's choice, remembered), replacing the bottom tool tray. Every item has a clear picture icon (2-lane, 4-lane, 6-lane, one-way, highway, bridges, roundabout, zones, services and the rest): render them from the game's own models and road pieces; better icons from Gemini can be swapped in later. Keep the approved Needs & Demand drop-down and Space Grotesk; no power and water bars on top. No more mock-ups: show screenshots from the running game, with each menu open. Then carry on with the jobs below, several per run.

**Icons (Safar, 29 December): Gemini's first side menu icons (`x4_side_menu_3d_icons`) are rejected. Do not put them in the game.** Build the menu with the current simple icons as stand-ins, in a way that lets the new ones be dropped in once Safar approves them.

### UI owner: you (Safar, 29 December)
You are the only owner of menus, screens and panels. Work as a professional UI designer on a paid game, not only as a programmer.
- Fix spacing and padding on every screen. Seen by Safar: in the Mines & Wells menu the `$3,000` price is cut off at the bottom of its card. Nothing may be clipped, touch an edge or overlap, at every window size.
- Upgrade preview: the floating "Cell Block • $1,200" label is huge and hides the building and runs under the panel. Make it small, fully readable, and clearly highlight where the upgrade will go; after buying, the new part must be easy to spot.
- Keep one style everywhere: same margins, type sizes, card sizes and close buttons, including the left side panel.
- The new side menu icons (X4B) are approved. They arrive in `assets/icons/menu_x4b/` with the `oc/approved-buildings` branch; use them when they are there.
- Screenshots for Safar must be sharp and full size (1920x1080 or larger, no blur), and each must say in one line what the screen does.

### Then: screens
The mock-up pictures of fonts, spacing and sizes are made by Gemini. Do not make your own. Restyle only after Safar approves them on the board. Known facts: the screens are stretched from a 1280x720 layout, so at 1920x1080 everything is 1.5 times big, and the size setting only goes up (`_apply_ui_scale` in `scripts/main.gd`, `max_ui_scale` in `sim/game_settings.gd`). Small must be possible.
From `docs/PLAYTEST-2.md`, items 9, 11, 12, 14 to 21, 24 and 25 are yours.
N1. Build-menu icons made from the real 3D models, so each button shows what will be built.
N2. Hide every unfinished feature and building from the player until it works.

### First: the earlier chat's open jobs
A. Everything in `docs/CHATGPT-JOBS.md` (bridges and transport, street lamps, Parks menu sports), on the branches it names.
B. Then these menu jobs on `gpt/style-b` (pull request 618): trade page; ticket prices with expected riders and money; save and load page with pictures; controls page and small-screen check; city news and renaming; a walk through every screen as a new player.

### Approved screens (Safar, 28 December): build these now
The pictures are in `docs/mockups-approved/`: city-screen (playing screen), tool-tray-and-popup, settings-sizes. Do these right after the side menu.
2. Playing screen as in city-screen, with one change: no power and water bars. Put a drop-down there showing demand (homes, shops, industry) and what people want.
3. Tool tray and building pop-up as in tool-tray-and-popup.
4. Settings with Small, Medium and Big sizes as in settings-sizes.
Font approved on 29 December: Space Grotesk (open licence; add the font file and its licence to the repository), kept easy to swap. The demand drop-down is approved too: build it as in `docs/mockups-approved/demand-dropdown.jpg`. A services side list was rejected: every tool menu must work the same way, and a new menu design is coming from Gemini, so do not invent one. Do not restyle the money warning, "why is this not growing" or policies pop-ups yet; new mock-ups are coming.

### Moved from list 3 (29 December; that chat is paused, you own these now)
Order: S4, S3, S2, then 9, 10, 11. Check `claude/final` first: much of today's work is there and not yet in `main`.
S1 (speed, part done) was merged in pull request 642; do not redo it. Speed and S0 belong to Sakshi's Claude.

S2. Sample cities: ready-to-play finished cities that load from the New City screen, one small, one medium, one large, built by the game's own rules.
S3. Music: there are 10 tracks in `assets/music`, but Safar heard no soundtrack when playing. Find why, fix it, and check the volume setting.
S4. From `docs/PLAYTEST-2.md`, two technical faults are left: 5 (the view or panel turns when a new road is made) and 23. Faults 1 to 4, 6, 31 and 32 were seen fixed in code (`docs/TECHNICAL-FINISH.md` on `claude/final`).
9. City start repair (pull request 626, already in `claude/final`; fix what is still wrong there): a new city left alone for 24 months keeps its money; the starting highway looks like a highway and, with the railway, avoids lakes and beaches; the guide does not count the starting road; fix `tests/test_border_isolation.gd` line 68.
10. Kinds of farm: wheat, vegetable, rice paddy, orchard, vineyard, dairy, chosen when placing and changeable later. Models come in `assets/models/owner/farms` as `farm_TYPE_PIECE_near.glb`.
11. Make the model textures lighter: turn on compression for model textures, measure graphics memory before and after, show three views.

### More jobs (29 December)
Do these after the jobs above, in order. Check first: if the game already has it, test it, note that, and go on. Screens not yet approved by Safar get the working logic with the current plain look only.

L1. Save and load screen logic: named save slots with a small picture of the city, date and money, overwrite and delete with a confirmation, old saves still load.
L2. Autosave every few game months and on quit, keeping the last three; a damaged save must never crash the game.
L3. A real back way everywhere: Escape closes the top panel, then opens the pause menu; every panel has a close button.
L4. Settings that work and are remembered: window size and full screen, separate music and sound volume, day and night on or off, edge scrolling, camera speed.
L5. Keys: a controls list in Settings and rebindable keys for pause, speeds, bulldoze, rotate and map views.
L6. Interface scaling: text and panels stay readable at 1280x720, 1366x768, 1920x1080 and 2560x1440, with no overlap; show a screenshot of each.
L7. One shared theme file for colours, fonts and spacing, so an approved design can be swapped in without touching each screen.
L8. Demand and needs data for the new drop-down: homes, shops, industry, offices, power, water, fire and police, schools, and the top three things people want.
L9. Building pop-up data for every building type: what it does, cost, upkeep, workers, level, and why it is not growing, in few words.
L10. Cost preview while dragging roads and zones, with a red state when money is short.
L11. One de-zone tool, and a confirmation with the refund before a large bulldoze (undo itself belongs to another AI).
L12. Call rubbish "garbage" everywhere the player can read it, and put coal and other mines on their own menu tab (refusal messages belong to another AI).
L13. Notifications list: every warning can be clicked to move the camera to the place; no repeat spam.
L14. First-city tutorial logic: short steps that tick themselves off, can be skipped and replayed.
L15. Statistics history for graphs: population, money, happiness, jobs, pollution, traffic, saved with the city.
L17. Now job 17 in Part 5; if you already pushed work on it, finish it there.
L21. Bus, tram, train and metro line editing: add, move and delete stops; show riders and earnings; price slider per transport type.
L22. Traffic controls logic: signals, turning lanes and signs chosen by the game, changeable by the player at a junction.
L23. District names the player can change. Achievements and rewards are job 23 in Part 5.
L24. Photo mode: hide all panels, free camera, save a picture.
L25. Loading screen with real progress, and no freeze when opening menus or starting a city.
L26. Wire every approved screen's buttons to real actions; list any button that does nothing.
L27. A long unattended test: run 50 game years on the three sample cities with no errors, and report what broke.

### Added 29 December, night: faults from `docs/PLAYTEST-2.md` (yours, as UI owner)
- P11 to P12: calm, premium pop-ups and map labels; redo the build pop-up.
- P14: the in-game guide looks premium.
- P15 and P16: turning-lane controls and transport screens look professional.
- P17 and P18: services use a sidebar instead of tabs; sewage is easy to find.
- P19: say "garbage", not "rubbish", everywhere.
- P20: the player can change the size of menus and bars.
- A way back from a city to the main menu.

## Part 2: remove every level and unlock gate
Remove every level and unlock gate, so all buildings, roads and tools are available from the start; update the tests to match. None of it is done yet. Leave the unlock line in `tools/model_import/import_models.py` to Sakshi's Claude.

## Part 3: testing and fixing (moved from Antigravity)
**Check `claude/final` first.** If it already fixes something, note that and go on.

T3. Settings changes and first load never freeze the game: measure and fix the longest stalls. Do this with L25, once.
T4. Hundreds of models in one city: find and fix errors and missing files. Do not lower looks. (Frame rate belongs to Sakshi's Claude.)
T5. Random input test: every tool used on every kind of tile without errors.
T6. Every button and menu item that does nothing: list them and fix those that are not menu design. Do this with L26, once.
T7. Model checker: start from `tools/check_models.gd`. Every model has near, mid and far files, sits on the ground, faces the road, has textures and a sensible size; write a report.
T8. Undo and redo for every tool, with tests. Leave bulldoze to OpenCode if it has it.
T9. Keyboard, mouse and camera faults: stuck keys, clicks passing through panels, camera going under ground.
T10. Sound faults: missing, doubled or looping sounds; volume settings obeyed.
T11. Keep the Windows export working: check the export settings and that no file is missing. The last build was 1.53 GB, mostly imported model textures; say what can be made smaller without changing how anything looks.

Already done, do not redo: the full test suite, long 20 to 30 year runs and their errors, and building stages (all on `claude/final`). Deposits under the cheat brush and save and load round trips are on `ag/` branches that Sakshi's Claude is bringing in.

## Part 4: the rest of the land jobs
Checked in the code of `claude/final` and pull request 731 on 31 December (read, not played). `claude/final` already has the earlier `gpt/land-maps` work, so **read the code there before you write anything**, and build only what is listed as left. The numbers are the old job numbers.

1. Terraforming. Built: raise, lower, level, smooth, slope, river, lake, brush size and cost preview. **Left:** a strength control on the Land screen, and undo and redo for land tools.
2. Water and landforms. Built: digging rivers and lakes, raising hills. **Left:** tools for sea coast, mountains and cliffs; test that water, roads, bridges and buildings stay right.
4. Map maker. Built: the kind of land is chosen on the New City screen, and random region maps with a seed are in pull request 731. **Left:** let the player see and type the seed on the New City screen.
5. Heat maps. Built: the switcher, legend and views for traffic, pollution, land value, crime, fire, health, schools, power, water, noise and more. **Left:** happiness and fire risk.
6. Click a spot to see why. Built: service views show why a building is not covered. **Left:** a click explanation for the other views.
8. Region play. Built: buying and selling power and water and sending garbage away. **Left:** commuters between cities.

Done, do not redo: 3 (shaping land and planting forest is free before the city is founded) and 9 (buying land and extra road and rail exits; pull request 731 does it on the random maps).

## Part 5: living city jobs 15 to 24
Antigravity is out of limit; nobody else does these now. Job details are in `docs/ANTIGRAVITY-LIST-A.md`. Jobs 1 to 14 already have pull requests: do not redo them. Every `ag/` branch, its conflicts and its failing tests belong to Sakshi's Claude: do not touch them.

**List A jobs 15 to 24**, on your branch `gpt/style-b`, one or more commits each. Check first what already exists, including pull requests 635 (services and road response, for 19) and 666 (density, for 16), both already in `claude/final`. Jobs 17 and 23 now include L17 and L23 of Part 1; if you already pushed those, build on them.
15. Freight: stations, port and airport move goods and earn money.
16. City grows by itself into towers where land value, demand and transport allow; decline and abandonment where they do not.
17. Money in depth: income by zone and wealth, loans, bonds, bankruptcy and recovery.
18. Electricity, water and sewage networks with capacity, shortages and pollution that spreads and can be fixed.
19. Fire, police and health response by real road travel, and what happens when they are too slow.
20. Education and its effect on jobs, wealth and industry type.
21. Tourism: landmarks, airport and cruise port bring visitors and money.
22. Time and events: seasons, weekends, rush hours and city events that change traffic and demand.
23. City achievements and rewards that are recorded and saved. They unlock nothing.
24. A short report each game month: what changed, why, and what to do, as data the screens can show.
Build the working logic first; screens use the current plain look until the new one is approved.

## When everything above is done
Take items from the "Hidden or half-built" part of `docs/HIDDEN-AND-LATER.md`, following its claim rule. Never end a run with nothing to do: test your own finished jobs again, fix what fails, and write what you checked.

Parks, sports, new buildings, disasters and station and port upgrades (old L20) are built on `ag/parks-buildings`, which Sakshi's Claude owns.
