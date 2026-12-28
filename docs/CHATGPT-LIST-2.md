# ChatGPT list A: bridges, menus, then parks and buildings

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
Fonts are not approved yet: keep the font easy to swap. Do not restyle the money warning, "why is this not growing" or policies pop-ups yet; new mock-ups are coming.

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
Last, when Safar asks: speed. An empty new map runs at about 19 frames a second on Safar's laptop (Intel UHD graphics). Find what changed since the faster versions, fix it, and give numbers before and after. Say what you could not measure.
