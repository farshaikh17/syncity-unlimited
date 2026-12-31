# ChatGPT list A: bridges, menus, then parks and buildings

**Read `docs/RULEBOOK.md` first, every run.**

**Safar, 28 December (late): technical work only.** Gemini designs every look (models, textures, screens, icons). Do not design visuals yourself; build the technical parts and wire in designs and models Safar has approved (`docs/APPROVED-MODELS.md`, `docs/mockups-approved/`). When your jobs run out, wire approved models into the game.

**Safar, 28 December: basics first.** European streets and every other regional or extra theme are low priority. Do them only after all basic jobs are done.

Read this file from `main` at the start of every run. Do one or two jobs per run, in order, on one branch and one draft pull request. Mark nothing done that you have not tested. Claude adds jobs at the bottom; the owner is Safar.

## Rules
- Merge `main` into your branch each run without rewriting history. Never force-push, never weaken or delete a test, never remove a feature, keep old saved cities loading.
- Do not merge your pull request: anything visible waits for Safar. Keep edits to shared files small, other chats work beside you.
- If you could not see something move or be clicked, write "not seen".
- Pictures: Safar, the owner, makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line that starts "👀 LOOK AT THIS", put the picture right in the chat, and say in one short sentence what to look at and what to decide. If the picture cannot be shown, give a direct link to it, marked just as clearly.
- End each run with 4 short lines: Status, PR link, What changed, What is left.

**29 December, Safar's goal for today: approved menus working in the game.** Order: M1 to M3, then the approved screens, then the faults (S4), music (S3) and sample cities (S2) under "Moved from list 3", then N1 and N2, then everything else. Run Godot and look at your own screenshots; do as many jobs per run as you can finish and test.

## FIRST: build the side menu (Safar approved it, 29 December)
Build it in the game as in `docs/mockups-approved/side-menu.jpg`: one rail and drawer for every tool, dockable left or right (player's choice, remembered), replacing the bottom tool tray. Every item has a clear picture icon (2-lane, 4-lane, 6-lane, one-way, highway, bridges, roundabout, zones, services and the rest): render them from the game's own models and road pieces; better icons from Gemini can be swapped in later. Keep the approved Needs & Demand drop-down and Space Grotesk; no power and water bars on top. No more mock-ups: show screenshots from the running game, with each menu open. Then carry on with the jobs below, several per run.

**Icons (Safar, 29 December): Gemini's first side menu icons (`x4_side_menu_3d_icons`) are rejected. Do not put them in the game.** Build the menu with the current simple icons as stand-ins, in a way that lets the new ones be dropped in once Safar approves them.

## UI owner: you (Safar, 29 December)
You are the only owner of menus, screens and panels. Work as a professional UI designer on a paid game, not only as a programmer.
- Fix spacing and padding on every screen. Seen by Safar: in the Mines & Wells menu the `$3,000` price is cut off at the bottom of its card. Nothing may be clipped, touch an edge or overlap, at every window size.
- Upgrade preview: the floating "Cell Block • $1,200" label is huge and hides the building and runs under the panel. Make it small, fully readable, and clearly highlight where the upgrade will go; after buying, the new part must be easy to spot.
- Keep one style everywhere: same margins, type sizes, card sizes and close buttons, including the left side panel.
- The new side menu icons (X4B) are approved. They arrive in `assets/icons/menu_x4b/` with the `oc/approved-buildings` branch; use them when they are there.
- Screenshots for Safar must be sharp and full size (1920x1080 or larger, no blur), and each must say in one line what the screen does.

## Not yours from 29 December, night: the region map and main menu
Safar asked for these two screens to be rebuilt from scratch. Sakshi's Claude owns them now (branch `claude/region-rebuild`). Do not work on the region map or main menu jobs below (M1 to M3 and the main menu), even where this list says top priority. All other menus and screens stay yours.

**Later:** when `claude/region-rebuild` has a finished pull request, or has had no push for a full day, the region map and main menu are yours again. Then make the map a generic land of coast, river, hills and forest (Mumbai not the default, old saves still load), continuing from that branch.

## Jobs

## TOP PRIORITY: the main menu is the region map
Safar will not play again until this works. Do it before every other job here. Branch `gpt/region-menu`.
M1. When the game starts, the main menu is a large 3D or painted map of the last played region, like SimCity 4: Mumbai with land, sea, highways and railways running through it (for example Andheri, Malad, Borivali), and the cities already built visible as they look now.
M2. The player picks a block of land to start a city, or picks a sample city and plays it (sample cities come from the ChatGPT chat on list 3; use what exists meanwhile). From inside a city there is a clear way back to this map.
M3. New game, load, settings and quit sit on top of the map without covering it.

## Then: screens
The mock-up pictures of fonts, spacing and sizes are made by Gemini. Do not make your own. Restyle only after Safar approves them on the board. Known facts: the screens are stretched from a 1280x720 layout, so at 1920x1080 everything is 1.5 times big, and the size setting only goes up (`_apply_ui_scale` in `scripts/main.gd`, `max_ui_scale` in `sim/game_settings.gd`). Small must be possible.
From `docs/PLAYTEST-2.md`, items 9, 11, 12, 14 to 21, 24 and 25 are yours.
N1. Build-menu icons made from the real 3D models, so each button shows what will be built.
N2. Hide every unfinished feature and building from the player until it works.

## First: the earlier chat's open jobs
A. Everything in `docs/CHATGPT-JOBS.md` (bridges and transport, street lamps, Parks menu sports), on the branches it names.
B. Then these menu jobs on `gpt/style-b` (pull request 618): trade page; ticket prices with expected riders and money; save and load page with pictures; controls page and small-screen check; city news and renaming; a walk through every screen as a new player.

## Then, on branch `gpt/parks-buildings`
1. Park tool: drag a park area of any size (4x4, 8x4 and so on); grass and paths fill in.
2. Inside a park, add, move, upgrade and remove benches, trees, lamps, fountain, gazebo, playground, flower garden, community garden and pond, each with price and upkeep.
3. Happiness by age from a park's contents and size, with a reach shown on the map: gazebo for families and elderly, basketball for children and adults, tennis for adults. Land value rises nearby, with a limit.
4. Sports grounds beyond the three in the Parks menu (those belong to the menus chat): softball, skate park, athletics, swimming pool, with the same age effects.
5. Zoo and botanical garden.
6. Places of worship (church, cathedral, mosque, Hindu temple, gurdwara, synagogue, Buddhist and Jain temple): unlock, cost, benefit.
7. Court house, city jail, TV and film studio, stock exchange, convention centre.
8. Quick money with a cost in happiness or pollution: prison for hire, toxic waste dump, nuclear waste store, military base (the casino exists).
9. A buildable hydro dam, then geothermal and tidal power.
10. Upgrade stages: passenger station (also freight) to grand station; ferry terminal to car ferry, harbour, cruise port.
11. Badges and rewards for building these.
12. A screen showing which ages and districts lack something to do.

Use models from `assets/models/owner` where they exist, otherwise clear simple shapes. Upgrades of police, fire, health and school buildings belong to another AI.

## Approved screens (Safar, 28 December): build these now
The pictures are in `docs/mockups-approved/`: main-menu (Mumbai region), city-screen (playing screen), tool-tray-and-popup, settings-sizes. Do these right after M1 to M3.
1. Main menu as in main-menu, including a way back to it from a city (PLAYTEST-2 item 8).
2. Playing screen as in city-screen, with one change: no power and water bars. Put a drop-down there showing demand (homes, shops, industry) and what people want.
3. Tool tray and building pop-up as in tool-tray-and-popup.
4. Settings with Small, Medium and Big sizes as in settings-sizes.
Font approved on 29 December: Space Grotesk (open licence; add the font file and its licence to the repository), kept easy to swap. The demand drop-down is approved too: build it as in `docs/mockups-approved/demand-dropdown.jpg`. A services side list was rejected: every tool menu must work the same way, and a new menu design is coming from Gemini, so do not invent one. Do not restyle the money warning, "why is this not growing" or policies pop-ups yet; new mock-ups are coming.

## Moved from list 3 (29 December; that chat is paused, you own these now)
Order: S4, S3, S2, then 9, 10, then 1 to 8 and 11, 12. Speed stays last, when Safar asks.
S1 (speed, part done) was merged in pull request 642; do not redo it. S0 belongs to Sakshi's Claude; do not work on it.

S2. Sample cities: ready-to-play finished cities that load from the New City screen, one small, one medium, one large, built by the game's own rules.
S3. Music: there are 10 tracks in `assets/music`, but Safar heard no soundtrack when playing. Find why, fix it, and check the volume setting.
S4. From `docs/PLAYTEST-2.md`, technical faults 1 to 6, 23, 31 and 32 are yours. The speed item there waits. Do S0, S2, S3 and S4 before the disasters; speed waits.
1. Volcano. Read `sim/disasters.gd` first. Every disaster needs a warning, a chosen place and strength, effects, damage, service response, recovery, an off switch and tests. No robots or monsters.
2. Lightning storm.
3. Hurricane.
4. Tsunami.
5. Blizzard.
6. Drought.
7. Landslide.
8. Sinkhole.
9. City start repair (pull request 626, branch `gemini/city-start`, now yours): a new city left alone for 24 months keeps its money; the starting highway looks like a highway and, with the railway, avoids lakes and beaches; the guide does not count the starting road; fix `tests/test_border_isolation.gd` line 68.
10. Kinds of farm: wheat, vegetable, rice paddy, orchard, vineyard, dairy, chosen when placing and changeable later. Models come in `assets/models/owner/farms` as `farm_TYPE_PIECE_near.glb`.
11. Make the model textures lighter: turn on compression for model textures, measure graphics memory before and after, show three views.
12. Forest fire, flood and earthquake: improve the ones that exist.
Speed is not yours: since 31 December it is in `docs/CHATGPT-LIST-4.md`.

## More jobs (29 December)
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
L16. Map view data with a legend: traffic, pollution, land value, water, power, crime, fire risk, education, health.
L17. Moved on 31 December to list 4 (job 17) unless you already pushed work on it; if so, finish it.
L18. Region play: cities in one region trade power, water, garbage and commuters; buy extra road and rail connections.
L19. Buy land step by step until the city reaches its neighbour.
L20. Station and airport and ferry terminal upgrades in parts, each raising capacity, with tests.
L21. Bus, tram, train and metro line editing: add, move and delete stops; show riders and earnings; price slider per transport type.
L22. Traffic controls logic: signals, turning lanes and signs chosen by the game, changeable by the player at a junction.
L23. District names the player can change. Achievements and rewards moved on 31 December to list 4 (job 23) unless you already pushed work on them.
L24. Photo mode: hide all panels, free camera, save a picture.
L25. Loading screen with real progress, and no freeze when opening menus or starting a city.
L26. Wire every approved screen's buttons to real actions; list any button that does nothing.
L27. A long unattended test: run 50 game years on the three sample cities with no errors, and report what broke.

Never end a run with nothing to do: when every job here is done, test your own finished jobs again in the running game, fix what fails, and write what you checked.

## Handed over on 29 December (not yours any more; do not work on them)
To `docs/CHATGPT-LIST-4.md`: L16 map views, L18 region play, L19 buying land.
To `docs/CHATGPT-LIST-5.md`: the parks, sports and new building jobs 1 to 12 under `gpt/parks-buildings`, the disaster jobs 1 to 8 and 12 under "Moved from list 3", and L20 upgrades.
If you already pushed work on one of these, finish that one job, then leave the rest.
Also from Safar: no levels and no unlocking anywhere; everything can be built from the start.

When every job in this list is done, take items from the "Hidden or half-built" part of `docs/HIDDEN-AND-LATER.md`, following its claim rule.

## Added 29 December, night: faults from `docs/PLAYTEST-2.md` (yours, as UI owner)
- P11 to P12: calm, premium pop-ups and map labels; redo the build pop-up.
- P14: the in-game guide looks premium.
- P15 and P16: turning-lane controls and transport screens look professional.
- P17 and P18: services use a sidebar instead of tabs; sewage is easy to find.
- P19: say "garbage", not "rubbish", everywhere.
- P20: the player can change the size of menus and bars.
- A way back from a city to the main menu, and the region map is obvious to find.

## Testing and fixing, moved from Antigravity (31 December)
Do these after all the jobs above, and before the "Hidden or half-built" items. Antigravity is out of limit and nobody else does these now.
**Check `claude/final` first** (today's combined version, not yet in `main`). If it already fixes something, note that and go on. Start your branch for these jobs from `claude/final`.

T1. Finish two red pull requests on their own branches: flyover refusals shown before release (695, `ag/flyover-refusal-preview`) and three-tile zoning (702, `ag/fault4-zoning-three-tiles`). Their tests fail. Make them pass. If `claude/final` already contains the work, leave it.
T2. Find why the view or panel turns when a new road is made (PLAYTEST-2 fault 5).
T3. Settings changes and first load never freeze the game: measure and fix the longest stalls. Do this with L25, once.
T4. Hundreds of models in one city: find and fix errors and missing files. Do not lower looks. (Frame rate belongs to list 4.)
T5. Random input test: every tool used on every kind of tile without errors.
T6. Every button and menu item that does nothing: list them and fix those that are not menu design. Do this with L26, once.
T7. Model checker: start from `tools/check_models.gd`. Every model has near, mid and far files, sits on the ground, faces the road, has textures and a sensible size; write a report.
T8. Undo and redo for every tool, with tests. Leave bulldoze to OpenCode if it has it.
T9. Keyboard, mouse and camera faults: stuck keys, clicks passing through panels, camera going under ground.
T10. Sound faults: missing, doubled or looping sounds; volume settings obeyed.
T11. Keep the Windows export working: check the export settings and that no file is missing. The last build was 1.53 GB, mostly imported model textures; say what can be made smaller without changing how anything looks.

Already done, do not redo: the full test suite, long 20 to 30 year runs and their errors, building stages (`claude/final`), deposits under the cheat brush (694) and save and load round trips (704).

