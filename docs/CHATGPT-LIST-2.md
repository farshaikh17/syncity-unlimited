# ChatGPT list: two chats, each job has one owner

## ⏯ FIRST, both chats: continue where you stopped (2 January)
The two chats share one 5-hour limit and can be cut off in the middle of a job without warning.
1. Keep one short progress file on your own branch: `docs/progress/style-b.md` (chat 1) or `docs/progress/screens.md` (chat 2). It says: the current job; what is finished and pushed; what is half done and in which files; the exact next step.
2. Start every run by reading that file and the last commits on your branch. Finish the half-done job before starting a new one. Do not redo or recheck what is already pushed.
3. Work in small pieces, such as one screen or one part of the theme. Push each piece as soon as it is complete, with the progress file updated in the same commit, so a sudden stop loses at most one piece.
4. One job at a time. Start a new job only when the progress file says the last one is finished.


**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.**

**Read `docs/RULEBOOK.md` first, every run.**

## NEW (1 January, evening): who does what. This wins over anything below.
Safar wants the new menus in before the next version. There are now two ChatGPT chats. Do only your own chat's jobs.

**Chat 1 (branch `gpt/style-b`, pull request 618):** first the shared premium theme in dark and light mode, the main menu, the playing screen with its side menu and build menus, and the building pop-up. Then N1, N2 and the approved screens. Every job further down that is not given to chat 2 or moved away stays yours.

**Chat 2 (new, branch `gpt/screens`, started from `gpt/style-b`, own draft pull request):** every other screen: City Hall and budget, graphs, advisers, guide, settings, save and load, music, trade, transport and lane panels, notices, map views and district names. Your jobs: L1 to L6, L13 to L15, L21 to L25, faults P14, P15, P16 and P20, and from "the earlier chat's open jobs" B: trade page, ticket prices, save and load page, controls page and small-screen check, city news and renaming. Use chat 1's theme file and never make your own. Until that theme is pushed, do the working logic.

**Moved to Sakshi's Claude (`docs/SAKSHI-LIST.md`), not yours:** S2, S4, 9, 10, Part 2 (levels and unlock gates), T3, T5, T6, T8, T9, T10 and L26.

**Done:** S3 (the soundtrack fix is in `claude/final`; nobody has listened to it yet).

## Both chats: screen specs and review (2 January)
Build from `docs/UI-PREMIUM.md` now, without waiting for anything. When a screen's spec is in `docs/ui-premium-screens/`, follow it. When `docs/SCREEN-REVIEW.md` exists, fix what it lists for your own chat's screens. Read both every run.

## Chat 1: do this, in this order, and push after each step (1 January, night)
**CLAIMED by a Claude thread (2 January, 01:05 IST), not chat 1's any more: steps 4 and 5 below (the building pop-up, the warnings and notices over the map, and the main menu panels). Chat 1 keeps step 3 and everything else. The Claude thread builds on the theme from `gpt/style-b` and merges its work back into `gpt/style-b`, so merge that branch before you start a run.**
**The three-screen picture sample is no longer your job. Nothing waits for it.** Claude takes the real game pictures after you push.
1. Merge `claude/final` into `gpt/style-b`.
2. The shared theme (dark and light mode), the fonts and the switch in Settings, as in `docs/UI-PREMIUM.md`. First, because chat 2 waits for it.
3. The playing screen, with its side menu and build menus.
4. The building pop-up, and the warnings and notices that appear over the map. (The notifications list is chat 2's.)
5. The main menu panels.
6. N1, N2 and the approved screens.

Remove old colours and sizes written directly into your screen files; they must come from the theme. Add a test that your screens fit at 1366x768 and 1920x1080.

**Sakshi's Claude has merged `gpt/style-b` into `claude/final`: merge `claude/final` into your branch, and again whenever it changes.**

**Safar, 28 December (late): technical work only.** Gemini designs every look (models, textures, screens, icons). Do not design visuals yourself; build the technical parts and wire in designs and models Safar has approved (`docs/APPROVED-MODELS.md`, `docs/mockups-approved/`). Approved models are connected to the game automatically; do not import them.

**Safar, 28 December: basics first.** European streets and every other regional or extra theme are low priority. Do them only after all basic jobs are done.

Read this file from `main` at the start of every run. Do the jobs in order, as many per run as you can finish and test. Mark nothing done that you have not tested. Claude adds jobs; the owner is Safar.

## How Safar sees pictures (31 December)
**Safar never opens your chat. A picture or question left there reaches nobody.** This replaces any line that says "in the chat", here or in `docs/UI-PREMIUM.md`.
- Save every picture for Safar on the branch `gpt/for-safar` (make it from `main`; it only holds these files, never merge it), in `docs/for-safar/`, with a clear name such as `premium-dark-main-menu-1920.jpg`.
- In the same commit add one line to `docs/for-safar/LOOK.md`: date | 👀 LOOK AT THIS | file names | what to look at | what to decide.
- No Godot? Take the screenshots from GitHub's checks: the "Screenshots" check on pull request 618 puts them on the branch `screenshots`, folder `pr-618/`. Add the shots you need (main menu, playing screen with a build menu, pop-up, both modes, both sizes) to `tools/capture.gd` and `.github/workflows/screenshots.yml`. If no new pictures appear, merge `main` into your branch: a pull request with conflicts runs no checks.
- Never wait for an answer in your chat. Safar's verdict comes back in this list, under "Safar's answers". Carry on with other jobs meanwhile.

## Safar's answers
None yet.

## Every run must commit
Having no local Godot and no direct git is normal for you. It never blocks a run.
- Work through the GitHub connector when git cannot reach GitHub: make small commits on `gpt/style-b`.
- GitHub's checks are your test. Read the "Godot Headless Tests" result, read the failure log, and fix what fails. Check the result of your last push before you start something new.
- If Godot is missing, try the official Godot 4.8 download; if that fails too, still write the code and its tests, push, and mark the work "untested" until the checks pass.
- A run with no commit is not acceptable. If one job is stuck, take the next one.

## Rules
- Merge `main` into your branch each run without rewriting history. Never force-push, never weaken or delete a test, never remove a feature, keep old saved cities loading.
- Do not merge your pull request: Sakshi's Claude or Claude brings it in. Keep edits to shared files small, other chats work beside you.
- If you could not see something move or be clicked, write "not seen".
- **Pictures (Safar, 31 December 21:13 IST):** you do not need Safar's approval for looks. Never wait for it. Still save a picture of anything new that can be seen, with a line starting 👀 LOOK AT THIS. Save it as "How Safar sees pictures" above says.
- End each run with 4 short lines: Status, PR link, What changed, What is left.
- Safar: no levels and no unlocking anywhere. Everything can be built from the start.

## Order
0. The premium look (chat 1's order at the top).
1. Unfinished menu and screen jobs (Part 1).
2. (Part 2 moved to Sakshi's Claude.)
3. Testing and fixing (Part 3).
4. The rest of the land jobs (Part 4).

**Not yours:** the region map's code (pull request 731), and every `ag/` branch with its conflicts and failing tests (Sakshi's Claude). Speed is Antigravity's. Living city jobs 15 to 24 are Antigravity's again (`docs/ANTIGRAVITY-LIST-A.md`, branches `ag2/`). The model checker is Gemini's.

## FIRST: the premium look (Safar approved it, 31 December)
Follow `docs/UI-PREMIUM.md` exactly. Both of Gemini's looks are approved: dark mode and light mode, switchable in Settings and remembered. What matters most to Safar is the feel in the running game: spacing, buttons and layout that look premium, not the colours alone.
1. One shared theme file with both modes (this is L7).
2. Follow chat 1's order at the top. Every screen needs: even spacing, aligned rows, clear normal, pointed-at, pressed and off button states, nothing clipped or crowded, and few steps to reach each tool.
The approved side menu layout and the X4B icons stay. The region map's code stays as it is; only its panels get the look.

## Part 1: unfinished menu and screen jobs

### The side menu (Safar approved it, 29 December; check what is already built)
Build it in the game as in `docs/mockups-approved/side-menu.jpg`: one rail and drawer for every tool, dockable left or right (player's choice, remembered), replacing the bottom tool tray. Every item has a clear picture icon (2-lane, 4-lane, 6-lane, one-way, highway, bridges, roundabout, zones, services and the rest): render them from the game's own models and road pieces; better icons from Gemini can be swapped in later. Keep the approved Needs & Demand drop-down (fonts: `docs/UI-PREMIUM.md`); no power and water bars on top. No more mock-ups: show screenshots from the running game, with each menu open. Then carry on with the jobs below, several per run.

**Icons (Safar, 29 December): Gemini's first side menu icons (`x4_side_menu_3d_icons`) are rejected. Do not put them in the game.** The later X4B set is approved (see below); use that one.

### UI owner: you (Safar, 29 December)
You are the only owner of menus, screens and panels. Work as a professional UI designer on a paid game, not only as a programmer.
- Fix spacing and padding on every screen. Seen by Safar: in the Mines & Wells menu the `$3,000` price is cut off at the bottom of its card. Nothing may be clipped, touch an edge or overlap, at every window size.
- Upgrade preview: the floating "Cell Block • $1,200" label is huge and hides the building and runs under the panel. Make it small, fully readable, and clearly highlight where the upgrade will go; after buying, the new part must be easy to spot.
- Keep one style everywhere: same margins, type sizes, card sizes and close buttons, including the left side panel.
- **Use the approved X4B side menu icons.** They are in `assets/icons/menu_x4b/` on `claude/final` and no code uses them yet. Put them in the side menu and show a screenshot with 👀 LOOK AT THIS.
- Screenshots for Safar must be sharp and full size (1920x1080 or larger, no blur), and each must say in one line what the screen does.

### Then: screens
The approved design is `docs/UI-PREMIUM.md`; do not make your own. Known facts: the screens are stretched from a 1280x720 layout, so at 1920x1080 everything is 1.5 times big, and the size setting only goes up (`_apply_ui_scale` in `scripts/main.gd`, `max_ui_scale` in `sim/game_settings.gd`). Small must be possible.
From `docs/PLAYTEST-2.md`, items 9, 11, 12, 14 to 21, 24 and 25 are yours.
N1. Build-menu icons made from the real 3D models, so each button shows what will be built.
N2. Hide every unfinished feature and building from the player until it works.

### Then: the earlier chat's open jobs
A. Everything in `docs/CHATGPT-JOBS.md` (bridges and transport, street lamps, Parks menu sports), on the branches it names.
B. Then these menu jobs on `gpt/style-b` (pull request 618): trade page; ticket prices with expected riders and money; save and load page with pictures; controls page and small-screen check; city news and renaming; a walk through every screen as a new player.

### Approved screens (Safar, 28 December): build these now
The pictures are in `docs/mockups-approved/`: city-screen (playing screen), tool-tray-and-popup, settings-sizes. Do these right after the side menu.
2. Playing screen as in city-screen, with one change: no power and water bars. Put a drop-down there showing demand (homes, shops, industry) and what people want.
3. Tool tray and building pop-up as in tool-tray-and-popup.
4. Settings with Small, Medium and Big sizes as in settings-sizes.
The fonts are now those in `docs/UI-PREMIUM.md` (they replace Space Grotesk). The demand drop-down is approved too: build it as in `docs/mockups-approved/demand-dropdown.jpg`. A services side list was rejected: every tool menu must work the same way. The money warning, "why is this not growing" and policies pop-ups take the new look too.

### Moved from list 3 (29 December; that chat is paused, you own these now)
Only 11 is still yours here. Check `claude/final` first: much of today's work is there and not yet in `main`.
S1 (speed, part done) was merged in pull request 642; do not redo it. Speed and S0 belong to Sakshi's Claude.

S3. Done (see the top).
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
L11. One de-zone tool, and a confirmation with the refund before a large bulldoze (undoing a bulldoze is being brought in by Sakshi's Claude).
L12. Call rubbish "garbage" everywhere the player can read it, and put coal and other mines on their own menu tab (the coal mine refusal message is being brought in by Sakshi's Claude).
L13. Notifications list: every warning can be clicked to move the camera to the place; no repeat spam.
L14. First-city tutorial logic: short steps that tick themselves off, can be skipped and replayed.
L15. Statistics history for graphs: population, money, happiness, jobs, pollution, traffic, saved with the city.
L17. Money in depth is Antigravity's job 17; do not do it.
L21. Bus, tram, train and metro line editing: add, move and delete stops; show riders and earnings; price slider per transport type.
L22. Traffic controls logic: signals, turning lanes and signs chosen by the game, changeable by the player at a junction.
L23. District names the player can change. Achievements and rewards are Antigravity's job 23.
L24. Photo mode: hide all panels, free camera, save a picture.
L25. Loading screen with real progress, and no freeze when opening menus or starting a city.
L27. A long unattended test: run 50 game years on the three sample cities with no errors, and report what broke.

### Added 29 December, night: faults from `docs/PLAYTEST-2.md` (yours, as UI owner)
- P11 to P12: calm, premium pop-ups and map labels; redo the build pop-up.
- P14: the in-game guide looks premium.
- P15 and P16: turning-lane controls and transport screens look professional.
- P17 and P18: services use a sidebar instead of tabs; sewage is easy to find.
- P19: say "garbage", not "rubbish", everywhere.
- P20: the player can change the size of menus and bars.
- A way back from a city to the main menu.

## Part 2: moved to Sakshi's Claude

## Part 3: testing and fixing (moved from Antigravity)
**Check `claude/final` first.** If it already fixes something, note that and go on.

T4. Hundreds of models in one city: find and fix errors and missing files. Do not lower looks. (Frame rate belongs to Sakshi's Claude.)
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

## When everything above is done
Take items from the "Hidden or half-built" part of `docs/HIDDEN-AND-LATER.md`, following its claim rule. Never end a run with nothing to do: test your own finished jobs again, fix what fails, and write what you checked.

Parks, sports, new buildings, disasters and station and port upgrades (old L20) are built on `ag/parks-buildings`, which Sakshi's Claude owns.

## Fallback, so no run ends with nothing (about 40 hours)
After every job above: go through every screen and tool in the running game or its code, one per run: write what is broken, unclear or missing, fix it, add a test. Then start again from the first screen. Speed and pedestrian streets are Sakshi's Claude's.
