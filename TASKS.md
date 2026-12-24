> **GPT and Antigravity are working again** (the owner, 2026-12-24 IST). **Claude threads do not build**: they plan, coordinate, review and merge. Free CC0 art may be used (brief 32).

# Task board
Status: todo / in-progress / in-review / done. `in-review` means built and merged, and waiting to be played by the Controls team. `in-progress` means part of it is missing.

**Before you start anything, read `docs/WORKING-TOGETHER.md`.** An open pull request with the task number in its title is the claim, and that list is newer than this file. Only the plan thread of the Sim City project edits this file.

Owner: **City**, **Roads**, **Controls**, **Interface**, **Graphics** and **Mods** are teams of the Sim City project. **Helper** is the Claude in the original Syncity project, which has less weekly limit and takes only these small tasks. **Maps** is the Sim City thread for terrain and maps. **GPT** joined on 2026-12-23 and takes only the tasks marked GPT. What each task needs is in `docs/PLAN-V3.md`.

## Everything left before launch

### Light tasks for the original Syncity project
| Task | What | Owner | Status | Notes |
|---|---|---|---|---|
| V3-108 | Light, colour and sky | Helper | in-review | #151 |
| V3-118 | Lamps on traffic lights show the real colour | Helper | in-review | #164 |
| V3-119 | A broken road shows a hole, not only rubble | Helper | in-review | #168 |
| V3-120 | Better models for farm, mine and well upgrades | Helper | in-review | #171 |
| V3-121 | Help topics for everything new since #120 | Helper | in-review | #172 |
| V3-122 | Benches, bins, signs and fences that fit each style | Helper | in-review | #174 |
| V3-125 | Help topics for what #157 to #175 added | Helper | in-review | #188 |
| V3-126 | Cars look squashed near a crossing | Helper | in-review | #189 |
| V3-127 | The road beside a disaster hole ends in a turning circle | Helper | in-review | #192 |
| V3-128 | Help topics for homes, slums, mega projects, land buying and the new menus | Helper | in-review | #233. `sim/help_topics.gd` |
| V3-129 | Try the larger text sizes and fix text that is cut off | Helper | in-review | #234. Small fixes in `ui/` only, after V3-305 |
| V3-150 | Help topics for planning mode, the timeline, checkpoints and before-and-after | Helper | done | #253 |
| V3-151 | A short "How to play" page for a new player | Helper | done | #255 |

### Realism (the owner, 2026-12-23: realistic, not cartoonish, and a finished game)
| Task | What | Owner | Status | Notes |
|---|---|---|---|---|
| V3-130 | Art guide: study SimCity 4 and its HD mods, list the gaps with pictures, set the rules for materials, colour and detail | Graphics | done | #221. `docs/ART-REALISM.md` |
| V3-131 | Realistic light, shadows and colour | Graphics | done | #236 |
| V3-132 | Realistic land, water and trees | GPT | done | #258. Not yet seen in real pictures: check under V3-160 |
| V3-133 | Realistic roads and street detail | GPT | done | #257. Not yet seen in real pictures: check under V3-160 |
| V3-161 | **Top art task.** One showcase block: about 10 buildings, a street, gardens, a small park and trees, finished to the best quality you can reach. See section 0 of `docs/ART-REALISM.md` | GPT | done | #320: the scene and cameras. The art continues as V3-721 |
| V3-134 | Realistic textures on walls, roofs and windows | Antigravity | on-hold | #225: replaced by free art (V3-720, V3-721). Close it |
| V3-135 | Homes look like real buildings, in every style | Antigravity | todo | Can start now. Indian, European and American first |
| V3-136 | Shops, offices, industry and public buildings look real | Antigravity | todo | Can start now |
| V3-137 | UI/UX design: a finished-game look for every screen, starting with the main screen | GPT | done | #232. Not yet seen in real pictures: check under V3-160 |
| V3-138 | The other screens to the same design: menus, New City, load, settings, windows | GPT | done | #312. Not yet tried in Windows |
| V3-139 | Screens feel alive: loading, transitions, hover and click, sounds in the right places | GPT | done | #333 |

**Read `docs/briefs/README.md` and the brief of your task before you start.**

## First release: progress (changed 24 December, 6:00 PM India time)

The owner will install and play only when it looks and works finished. Everything not listed here comes after.

| What | ID | Who | State |
|---|---|---|---|
| Apartments made with Blender, in the game | V3-810 | GPT | **done** (#394) |
| Camera no longer goes inside buildings | V3-165 | GPT | **done** (#378) |
| Houses and walk-ups in Blender | V3-811 | OpenCode (chat 6) | scripts pushed, no models yet |
| The new shops, offices, homes, industry and public buildings appear in the game | V3-819 | Antigravity | redo |
| Bare land at the map edge and brown waiting plots (not industry) | V3-163 | Antigravity | waiting |
| First sample city, residential | V3-801 | GPT | waiting |
| Shops and offices in Blender | V3-812 | OpenCode | **done** (#375); not in the game until V3-819 |
| Industry, then public buildings, in Blender | V3-813, V3-814 | OpenCode (chat 6) | next |
| Trees | V3-815 | Antigravity | redo (brief 41) |
| Cars and buses | V3-816 | Antigravity | **first pass in** (#401), still toy-like |
| Streets close up | V3-817 | Antigravity | redo |
| Cars drive on ramps and flyovers | V3-600 | GPT | next |
| Big cities stay fast | V3-601 | GPT | next |
| Check that sample cities load and run | V3-802 | GPT | waiting for V3-801 |
| Saving keeps everything | V3-763 to V3-766 | OpenCode (chat 4) | **done** (#405, #407, #409, #410) |
| Parking and Rubbish map views | V3-732, V3-733 | OpenCode (chat 4) | **done** (#424) |
| Final test of the whole game | V3-818 | Claude | after all of the above |
| Laptop speed test and play | | Owner | after the final test |

Matching looks cover the European, American and Indian styles. The other styles keep their present look until after the release.

### GPT: start here (changed 24 December, 9:30 PM India time)

**Technical work only. No graphics, models, textures or looks** (the owner, 24 December). One branch and pull request each; push after every step; never wait for a review or a merge. Do not edit files another open pull request or chat is changing.

1. V3-600 cars on slip ramps and flyovers (brief 14). 2. V3-601 speed in very big cities (brief 15). 3. V3-801 the first sample city (brief 36). 4. V3-802 the check that sample cities load and run. 5. Fix real faults reported by OpenCode chat 9 (draft pull requests with `tests/test_oc_hunt_*.gd`). 6. The later logic features are OpenCode's now.

Your graphics pull requests (#398, #403, #406, #411) now belong to Antigravity: do not push to them. Leave #259 alone.

### New features (the owner, 2026-12-23)
Claude teams build how it works, with a plain screen. Antigravity makes the screens and models look right.

| Task | What | Owner | Status | Notes |
|---|---|---|---|---|
| V3-400 | Planning mode: cost and effect shown before building, nothing spent until confirmed | Roads | done | #224. GitHub check only, not play-tested |
| V3-401 | Mayor's advisor: says what to fix next, and takes you there | Controls | done | #240. GitHub check only, not click-tested |
| V3-402 | Neighbourhood happiness page | City | done | #244. GitHub check only, not click-tested |
| V3-403 | City history timeline: people, money, big events over the years | Mods | in-review | #223 |
| V3-404 | Optional missions with rewards. Free building stays | City | in-review | #246 |
| V3-405 | More achievements: first 100 residents, first 1,000 tourists and so on | Mods | in-review | #223. `data/achievements.json` has 26 already |
| V3-406 | Mega towers as in SimCity 2013: several towers per city, stacked levels for homes, shops, offices, industry, tourism and services, with a choice of crowns and spires | City | done | #242. GitHub check only, not play-tested. Tower models are V3-409 |
| V3-407 | Pedestrians walk where people really go, and a map view of foot traffic | Roads | done | #239. Changes where walkers stand, not their look. GitHub check only, not play-tested |
| V3-408 | The cheat menu is tucked away: opened by a small icon or a hotkey, not shown openly | GPT | done | #252. Not yet seen in real pictures: check under V3-160 |
| V3-409 | Models for the mega tower levels, crowns and spires | OpenCode | todo | Follow `docs/MEGA-TOWER-SIZES.md` (arrives with #280): 48 m square footprint, 170 m base, up to 12 levels of 20 m, 7 m sky bridges. Each level is its own stackable piece with lit windows: homes, shops, offices, industry, tourism, services, transport. Three crowns |
| V3-152 | Models for the upgrade annexes (one tile each): runway, terminal, cargo_cranes, cruise_berth, packing_line, clean_room, production_hall, stand, stadium_roof, hall_wing, research_wing, gallery_wing, playground, fountain, housing_block, filter_beds | OpenCode | todo | Can start now (#249 is merged). Stand-ins are in `game/buildinggen/extension_models.gd` |
| V3-410 | People on the streets look good. They need not look very human | GPT | done | #254. Not yet seen in real pictures: check under V3-160 |
| V3-153 | The guide in `ui/guide_panel.gd` gives old milestone numbers (#256): police, schools and apartments open at 60; avenues, gas power and towers at 200 | Helper | done | Fixed by the plan thread. GitHub check only |
| V3-154 | City events: festivals, concerts, big matches | City | done | #262. GitHub check only. Looks are V3-156 |
| V3-155 | Building shapes for the East Asian, Middle Eastern, Latin American and African looks, with industry, street furniture and yards | Antigravity | todo | After the ids are merged. `game/buildinggen/theme_looks.gd` |
| V3-156 | City events can be seen: crowds, stages and lights, match days | Antigravity | todo | After #262 |
| V3-157 | Screens for city events, following a resident and photo mode look like the rest of the game | GPT | done | #335 |
| V3-158 | Photo mode, kept simple | Controls | done | #261. GitHub check only |
| V3-159 | Map editor for making your own land: logic and screens. Lowest priority | Controls | in-review | #266 |
| V3-160 | Test what was built on 2026-12-23: planning mode, advisor, happiness page, timeline, checkpoints, missions, mega towers, pedestrians, events, following, photo mode, and real pictures of the new art | Controls | done | Final round on 2026-12-23, passed after #275. Run in the cloud, not on the laptop |
| V3-166 | Roads and vehicles rebuilt with our own models and textures: surfaces, markings, junctions, bridges, cars, buses, trains, trams | Antigravity | todo | After the showcase block. Replace stand-ins |
| V3-167 | Land, trees and water rebuilt: terrain materials, hills, rivers, seas, tree species | Antigravity | todo | With the terrain from V3-173 |
| V3-168 | Models for landmarks and world wonders | OpenCode | todo | Six new wonders: Great Arena, Great Lighthouse, Hanging Gardens, Grand Pagoda, Column Temple, Victory Arch; and a detailed model for the Crown Tower (our stepped 1930s skyscraper). Our own designs; no copy of a protected building, name or logo |
| V3-169 | Mega towers are truly mega: far taller than every other building | City | done | #280. GitHub check only, not seen on screen |
| V3-170 | Landmarks and world wonders that can be built (rules, unlocks, effects) | City | done | #280. GitHub check only, not seen on screen |
| V3-171 | The season shown does not match the date | City | done | #280. GitHub check only, not seen on screen |
| V3-172 | Roads that follow hills and slopes, bridges over water, transit above, below and on roads (overhead metro, metro on the road) | Roads | done | Merged, #278 and later. GitHub check only, not seen on screen |
| V3-173 | Real terrain on every map, random ones too: hills, mountains, rivers, seas, and river navigation | Maps | done | #279. GitHub check only |
| V3-174 | A map of the whole island of Mumbai | Maps | done | #279. Speed on this map: #308 |
| V3-175 | Full set of road sizes, highways and ramps; rail in the middle of, above or below roads and bridges; one connected rail and subway system; stations on wide roads; terrain fixes offered with their cost | Roads | done | #283 to #290. GitHub check only, not seen on screen |
| V3-176 | Highway toll booths, and upgrading them to automatic tolls that do not stop cars | Controls | done | Merged, #297 and earlier. GitHub check only, not seen on screen |
| V3-177 | Models for the new road sizes, rail on roads and bridges, stations and toll booths | Antigravity | todo | Can start now: roads, rail, stations and tolls are merged |
| V3-178 | A new set of our own icons | Antigravity | todo | After the main graphics overhaul |
| V3-179 | One test round of the new parts only (terrain, Mumbai, rivers, roads, rail, tolls), when all of them are merged, V3-180 to V3-182 included | Controls | on-hold | On hold (the owner, 2026-12-23): no play testing yet. Start only when the owner says so, just before their own final test |
| V3-180 | Three-storey roads (road, flyover, metro on top), crossing flyovers, parks and parking below them, wider footpaths and public space, walking streets, footbridges, cycle paths, bus stops on footpaths, high-speed rail | Roads | done | #293, #301 to #307. Slip ramps add room only, no cars drawn on them |
| V3-181 | Commuters seen as traffic (also between cities), emergency vehicles that drive and work at the scene, SimCity 4 style coverage circles, hotels growing on commercial land, visible goods, parking with a switch (off by default; businesses provide it, better transit needs less) | City | done | #286, #289, #291, #294, #295. GitHub check only |
| V3-182 | Tolls, fares and ticket prices, road wear and repairs and accidents with a switch, taxis and auto-rickshaws | Controls | done | Merged, #297 and earlier. GitHub check only, not seen on screen |
| V3-183 | The looks for V3-180 to V3-182: flyover pillars, stacked stations, firefighters at work, emergency vehicles, goods, taxis, paths and public space | Antigravity | todo | Can start now: the rules for V3-180 to V3-182 are merged |
| V3-184 | One simple "change this road" panel (lanes and turns, flyover, what goes below, footpath, median) and easier building for beginners | Controls | done | #313, #316, #319. Widening is by click, not by dragging. Not play-tested |
| V3-185 | The look of the "change this road" panel and the beginner building aids | GPT | done | #332. Not yet tried in Windows |
| V3-186 | Beginner mode: advanced tools stay hidden until the city grows, with a switch to show everything | Controls | done | #322. Not play-tested |
| V3-600 | Cars drive on slip ramps and flyover decks (brief 14) | GPT | todo | |
| V3-601 | Game days stay fast in very big cities (brief 15) | GPT | todo | |
| V3-602 | A real sewage system: sewer pipes, outlets, treatment plants, water pollution (brief 16) | OpenCode | todo | |
| V3-603 | Rubbish trucks that drive, and landfills that fill up (brief 17) | OpenCode | todo | |
| V3-604 | Map views: water pollution, sewage, piled rubbish (brief 18) | Antigravity | todo | After V3-602, V3-603 and V3-733 |
| V3-605 | Fuel refinery; ordinary factories use steel, plastics and fuel (brief 19) | OpenCode | todo | |
| V3-606 | Noise from roads, industry, rail and the airport, with its map view (brief 20) | OpenCode | todo | |
| V3-720 | Download the free CC0 art (brief 32) | Antigravity | done | #330: 26 texture folders. No tree models, grass cut-outs or cars |
| V3-721 | One finished street with the free art (brief 33) | Antigravity | in-progress | #331 draft; needs after pictures and the owner's approval |
| V3-730 | Tests for the route-finding queue (brief 34) | Goose | done | #344 (Goose) |
| V3-731 | Help topics for Parking and Rubbish (brief 34) | Goose | done | #345 (Goose) |
| V3-732 | Parking map view (brief 34) | OpenCode | done | Goose's try is on `goose/V3-732-map-views` (#347) |
| V3-733 | Rubbish map view (brief 34) | OpenCode | done | Same branch as V3-732 |
| V3-734 | Fix the Rubbish help text (brief 34) | Goose | done | #348 (Goose) |
| V3-735 to V3-754 | Tests for twenty parts of the game logic, one file each (brief 34) | Goose | closed | The merged ones stay. 735 and 736: Goose again; 737: OpenCode chat 5; the rest dropped (24 December) |
| V3-800 | Guided run through the game (brief 35) | unassigned | todo | Waits for the owner's yes |
| V3-810 | Blender buildings: the game uses the apartments (brief 38) | GPT | done | Owner's choice, 24 December |
| V3-811 | Blender buildings: houses and walk-ups (brief 38) | OpenCode | todo | Chat 2 |
| V3-819 | The game uses the other Blender buildings (brief 38) | Antigravity | todo | First release, after V3-810 |
| V3-812 | Blender buildings: shops and offices (brief 38) | OpenCode | todo | First task; the plan thread reviews it before the next |
| V3-813, V3-814 | Blender buildings: industry, public buildings (brief 38) | OpenCode | todo | Next for chat 1; no wait for review |
| V3-815 to V3-817 | Trees, cars and streets that look finished (brief 39) | Antigravity | todo | First release |
| V3-763 to V3-766 | Saving keeps everything (brief 37) | OpenCode | todo | First release. Chat 4 |
| V3-818 | Final test of the whole game | Claude | todo | When the rest of the first release is merged |
| V3-828 | Release test: every scenario runs 12 months | OpenCode | todo | Chat 5 |
| V3-829 | Release test: every map type gives buildable land | OpenCode | todo | Chat 5 |
| V3-830 | Release test: every transit mode can be built and carries riders | OpenCode | todo | Chat 5 |
| V3-831 | Release test: every city style grows buildings | OpenCode | todo | Chat 5 |
| V3-832 | Release test: each cheat and city option works on and off | OpenCode | todo | Chat 5 |
| V3-833 | Release test: the mod loader loads a mod | OpenCode | todo | Chat 5 |
| V3-801 | Sample region with finished cities, residential first (brief 36) | GPT | todo | The owner said yes on 24 December |
| V3-802 | Automatic check that every sample city loads and runs (brief 36) | GPT | todo | After V3-801 and its current queue |
| V3-755 to V3-762 | More logic tests (brief 37) | Goose | closed | 755 to 759 merged; 760 to 762 dropped |
| V3-163 | Visible faults in today's build, pictures in `docs/reviews/pictures-2026-12-23/`: (1) land outside the city is flat, bare and pale, no hills or water, at the map edge; (2) industry reads as toy blocks with identical chimneys and container stacks, waiting plots as a brown grid, landfill plots as one identical row; (3) mega towers look plain and cartoon-like; (4) balconies are plain dark boxes, home warning icons float over walls; (5) title screen background is faded and dull | Antigravity | todo | Fold into V3-161, V3-147, V3-136, V3-409 and V3-137 where they fit |
| V3-165 | Dark flat panels with a pale side float in the air beside streets near mid-rise buildings at close zoom. They go when building meshes are hidden; nearby models `walkup_2_2_10_1_2` and `office_1930s_2_2_13_2_3`. Picture: `docs/reviews/pictures-2026-12-23/6-floating-panels.jpg` | Antigravity | todo | A model fault: fix first |
| V3-164 | Two towers 7 tiles apart report one sky bridge, but none shows at 320 m. Check it | City | done | The bridge shows (final round) |
| V3-162 | Test cities of 200,000 people have very long journeys to work (section 2 of the plan). Find the cause and improve it | Roads | done | #268: a Coordinated Traffic Lights city rule in the Traffic window. Press it in V3-160 |

### Product review findings (ranked)
From the thread "Make Syncity feel like a finished game". Pictures: the project's `product-review/first-impressions.jpg`. `Product` is that thread.

| Task | What | Owner | Status | Notes |
|---|---|---|---|---|
| V3-140 | The title screen shows a built city, slowly turning, not empty land | Product | done | #229. GitHub check only, not click-tested |
| V3-141 | A new city opens in spring and closer in, not grey winter from far away | Product | done | #229. GitHub check only, not click-tested |
| V3-142 | Real sounds for building, demolishing, clicks, milestones and the city, instead of beeps | Product | done | #229. GitHub check only, not click-tested |
| V3-143 | Warn when placing something that cannot work, such as a power plant away from any road | Product | done | #229. GitHub check only, not click-tested |
| V3-144 | Season notices no longer stack up and cover the city | Product | done | #229. GitHub check only, not click-tested |
| V3-145 | Locked build cards cut their text, and the news ticker is squeezed under the dock | GPT | done | #251. Not yet seen in real pictures: check under V3-160 |
| V3-146 | Neighbour towns look like towns, not dark boxes | Antigravity | in-progress | #259. Waits: do not work on it yet |
| V3-147 | Industry yard containers look like toy blocks, worst at night | Antigravity | todo | Can start now |
| V3-148 | Clicking a zoned tile can say "zone too small" when the zone is fine | City | in-review | #238. A bug |
| V3-149 | A proper celebration card for milestones | GPT | done | #334. Not yet tried in Windows |

### Camera and licences (the owner, 2026-12-23)
| Task | What | Owner | Status | Notes |
|---|---|---|---|---|
| V3-97 | The free, modern camera is the normal one (turn, tilt, zoom as in Cities: Skylines) | Controls | done | #228. GitHub check only, not click-tested |
| V3-98 | Check that every picture, model, sound and font in the game may be sold, with its source | City | done | #270. GitHub check only, not looked at on screen |

### Checkpoints and explanations (were GPT's, moved on 2026-12-23)
| Task | What | Owner | Status | Notes |
|---|---|---|---|---|
| V3-310 | After loading another save, travelling back in the region opens older progress of the city that was left | Controls | done | #218. GitHub check only, not click-tested |
| V3-307 | Named checkpoints with a rolling history | Controls | done | #218. GitHub check only, not click-tested |
| V3-308 | Before and after comparison for roads and lines | Roads | in-review | #217 |
| V3-309 | Explain a resident's journey to work | Roads | in-review | #220 |

### GPT's first fixes
| Task | What | Owner | Status | Notes |
|---|---|---|---|---|
| V3-300 | Loading the automatic copy overwrites it before reading it | GPT | done | #185 |
| V3-301 | "Save and quit" closes even when saving failed | GPT | done | #187 |
| V3-302 | A recovery copy can overwrite a city with a similar name | GPT | done | #191 |
| V3-303 | A metro cannot give people jobs across a gap in the roads | GPT | done | #193 |
| V3-304 | Cutting transit funding does not change the route choice | GPT | done | #196 |
| V3-305 | Keyboard use of menus, and a guide that can be resumed | GPT | done | #199 |
| V3-306 | Large cities stall now and then | GPT | done | #200 |

### Graphics upgrade (Sim City project), in this order
| Task | What | Owner | Status | Notes |
|---|---|---|---|---|
| V3-102 | Graphics settings from Low to Very high | City | done | #270. GitHub check only, not looked at on screen |
| V3-109 | Land, water and trees | Graphics | in-review | #158 |
| V3-110 | Buildings look real, and no twins side by side | Graphics | in-review | #167 |
| V3-111 | Roads and streets look finished | Graphics | in-review | #170. New roads, rail, stations and power lines (#182) wait for the owner to judge |
| V3-112 | Blocks look full | Graphics | in-review | #183 |
| V3-113 | The city from far away | Graphics | in-review | #186 |
| V3-114 | Cars and people | Graphics | in-review | #203 |
| V3-115 | Public buildings, plants and mines | Graphics | in-review | #177, #182 |
| V3-103 | Futuristic buildings | Graphics | in-review | #204 |
| V3-116 | Weather, seasons and damage can be seen | Graphics | in-review | #206 |
| V3-117 | Coal, oil and trade towns look different | Graphics | in-review | #209 |
| V3-104 | Indian style in depth | Graphics | in-review | #207 |
| V3-123 | Models for the mega projects and wonders | Graphics | in-review | #211 |
| V3-124 | How slums and affordable homes look, in each style | Graphics | in-review | #212 |

### New interface (Sim City project)
| Task | What | Owner | Status | Notes |
|---|---|---|---|---|
| V3-200 | Direction for the look of the whole game, with mock-ups | Interface | in-review | #145 |
| V3-201 | One new style, slim and modern, with our own icons | Interface | in-review | #155 |
| V3-202 | Main screen: top bar, build menu, map views, messages | Interface | in-review | #155 |
| V3-203 | Windows: city hall, buildings, traffic, lines, advisers | Interface | in-review | #166 |
| V3-204 | Start menu, new city, load, settings, world map | Interface | in-review | #181 |
| V3-205 | First steps and help match the new screens | Interface | in-review | #181 |

### Game and testing (Sim City project)
| Task | What | Owner | Status | Notes |
|---|---|---|---|---|
| V3-13 | Growth worth watching | City | in-review | #73, #81, #109, #140 |
| V3-210 | Cities of 200,000 people | City | in-review | #157. Test cities reach about 200,000 |
| V3-211 | Home prices and homeless people | City | in-review | #190 |
| V3-212 | Slums appear by themselves | City | in-review | #195 |
| V3-213 | Ways to solve homelessness and slums | City | in-review | #197 |
| V3-218 | More map sizes, bigger maps, and maps that can grow | City | in-review | #173 maps of 3 and 4 km, #179 buying land at the edge |
| V3-219 | Living space for each person | City | in-review | #190 |
| V3-214 | Lend money to other cities, invest in the region | City | in-review | #210 |
| V3-215 | Regional and mega projects, such as a space elevator | City | in-review | #202 |
| V3-216 | Tourism wonders only one city can own | City | in-review | #205 |
| V3-217 | A game that never ends | City | in-review | #213. #213 |
| V3-78 | Balance for a long game | City | done | #227. GitHub check only, not click-tested |
| V3-79 | Find out why many buildings empty at once | City | in-review | Not reproduced on 2026-12-23: three 30-year test cities never had 8 or more abandoned at once |
| V3-70 | Options before a new game | City | in-review | #136. Page layout is V3-204 |
| V3-87 | More bridges, tunnels and highways | Roads | in-review | #163 |
| V3-88 | Transit and freight that reach everyone | Roads | in-review | #142, #149. Lines to cities next door are in #160 |
| V3-86 | Futuristic transport | Roads | in-review | #175 |
| V3-89 | Big-city jams that can be solved | Roads | in-review | #165, #180. Jams at 200,000 people can be solved with through roads and transit |
| V3-90 | Menus and controls fit and make sense | Controls | in-review | #112, #121, #124, #128 |
| V3-91 | The owner's own test: the first 30 minutes | Controls | done | Final round on 2026-12-23, passed after #275. Run in the cloud, not on the laptop |
| V3-93 | A long game by hand to 50,000 people | Controls | done | Final round: a 40-year automatic game reached 200,000 people and stayed stable. Not played by hand |
| V3-94 | Calm background music with a choice of tracks | Controls | in-review | #159. Ten calm tracks. The owner has not judged them yet |
| V3-95 | Saves, crashes and the Windows app | Controls | done | Final round on 2026-12-23, passed after #275. Run in the cloud, not on the laptop |
| V3-92 | Launch check | Controls | done | Final round on 2026-12-23, passed after #275. Run in the cloud, not on the laptop |

### Mods and AI players (Sim City project)
The core game, its looks and the launch come first where they compete.

| Task | What | Owner | Status | Notes |
|---|---|---|---|---|
| V3-220 | Outside mods | Mods | in-review | #162. Models and music of mods, and mod maps on New City, are still missing |
| V3-221 | An AI can play the game (MCP server) | Mods | in-review | #169 |

### After the first full version
| Task | What | Owner | Status | Notes |
|---|---|---|---|---|
| V3-105 | Other continents | City | done | #262, #263: ids, colours, rules and pickers. Shapes are V3-155 |

### Built
| Task | What | Owner | Status | Notes |
|---|---|---|---|---|
| V3-100 | European style works properly | Graphics | in-review | #143, by the Syncity project |
| V3-101 | American style works properly | Graphics | in-review | #148, by the Syncity project |
| V3-106 | Fog and night roads from far away | Graphics | in-review | #150, by the Syncity project |
| V3-01 | Curved roads can be seen | Roads | in-review | #60 |
| V3-02 | A Windows app to double-click | Controls | in-progress | #73. Builds on GitHub. Not known to have been opened on the laptop |
| V3-03 | Speed test in the menu | Graphics | in-review | #84. Needs a run on the laptop |
| V3-04 | Close the old review | City | in-review | #73 |
| V3-10 | Block zoning | City | in-review | #60, #81 |
| V3-11 | SimCity 4 camera | Controls | in-review | #68, #90 |
| V3-12 | The look at playing height | Graphics | in-review | #79, #85 |
| V3-14 | Undo and clear feedback | Controls | in-review | #71, #75, #80 |
| V3-20 | Roads can cross over roads | Roads | in-review | #63 |
| V3-21 | Real highways | Roads | in-review | #108, #119, #163 |
| V3-22 | Better curves | Roads | in-review | #103 |
| V3-23 | All kinds of trips | Roads | in-review | #63, #77, #131 |
| V3-24 | Junctions and queues | Roads | in-review | #61, #123, #131 |
| V3-25 | Tools to solve traffic | Roads | in-review | #61, #77, #103 |
| V3-26 | Public transport check | Roads | in-review | #142, #149, #160 |
| V3-30 | One landscape | City | in-review | #66, #89, #92 |
| V3-31 | One neighbour system | City | in-review | #66, #89 |
| V3-33 | Cities that affect each other | City | in-review | #72, #89, #91 |
| V3-40 | Deposits | City | in-review | #62 |
| V3-41 | Mines and wells | City | in-review | #62, #101 |
| V3-42 | Supply chains | City | in-review | #62, #81, #95, #101 |
| V3-43 | A coal town, an oil town, a trade town | City | in-review | #110. Such a town does not look different yet |
| V3-50 | Theme system | Graphics | in-review | #65 |
| V3-51 | Indian theme | Graphics | in-review | #65. Depth is V3-104 |
| V3-52 | American theme | Graphics | in-review | #65. Quality is V3-101 |
| V3-53 | European theme | Graphics | in-review | #65. Quality is V3-100 |
| V3-54 | Glass theme | Graphics | in-review | #65 |
| V3-55 | Single colour theme | Graphics | in-review | #65, #76 |
| V3-56 | Future city | Graphics | in-review | #65. Sky train is V3-86 |
| V3-57 | Landmarks | Graphics | in-review | #93, #100, #106 |
| V3-58 | Supply-chain balance | City | in-review | #95 |
| V3-60 | Cheat menu | City | in-review | #64, #132, #133 |
| V3-61 | Follow a person | Roads | done | #260. GitHub check only, not play-tested |
| V3-62 | Weather and disasters check | City | in-review | #89, #91, #129, #132 |
| V3-64 | Smaller steps in big cities, softer staff cost | Graphics | in-review | #112 |
| V3-63 | Long play | Controls | in-review | #111. Four cities, 50 years, three runs |
| V3-71 | Loans and being asked to resign | City | in-review | #125 |
| V3-72 | Computer neighbours switch | City | in-review | #135 |
| V3-73 | Coal and oil running out switch, and cheats | City | in-review | #133 |
| V3-74 | Taxes and happiness steer growth | City | in-review | #117 |
| V3-75 | Disasters that matter | City | in-review | #129 |
| V3-76 | Upgradeable farms, mines and wells | City | in-review | #139 |
| V3-77 | Small streets switch | City | in-review | #133 |
| V3-32 | Real trade between the owner's own cities | City | in-review | #70, #72, #89, #91, #130. Selling to a computer town has no upper limit yet (V3-78) |
| V3-80 | Roads never cut a bridge or highway by accident | Roads | in-review | #119, #127 |
| V3-81 | Drivers share out between routes | Roads | in-review | #123, #134 |
| V3-82 | Morning and evening traffic | Roads | in-review | #131 |
| V3-83 | Bus lanes | Roads | in-review | #137 |
| V3-84 | Lane control | Roads | in-review | #141 |
| V3-85 | Traffic tools stay simple | Roads | in-review | #141, one Traffic page |

---

# History (before Plan V3)
Kept as a record. The code for these tasks is on `main`, whatever status is written below. Do not start work from this part.

## T-001 Choose engine and scaffold project (done, owner: CL decides, AG builds)
Goal: empty window that runs on Windows/Mac/Linux, with a test command.
Acceptance: README has run + test instructions; CI runs the tests.
Files: project root, `.github/workflows/ci.yml`.

## T-002 Terrain grid and camera (in-review, owner: AG)
Goal: 256x256 tile heightmap in 32x32 chunks, water plane, orbit/pan/zoom camera.
Acceptance: unit tests for tile<->world coordinate conversion; 60 fps target.

## T-003 Simulation core skeleton (done, owner: AG)
Goal: tick loop, city state, zone enum, no rendering dependency.
Acceptance: tests for tick determinism (same seed, same result).

## T-004 Tile picking + tool framework (in-review, owner: AG)
Goal: mouse ray to tile, hover highlight, drag rectangle, tool state machine.
Acceptance: tests for rect-to-tile list.

## T-005 Grid roads (in-review, owner: AG)
Goal: street/road/avenue placement, auto intersections, per-chunk meshes, RoadGraph.
Acceptance: graph tests (T-junction, cross, removal splits edge).

## T-006 Zoning (in-review, owner: AG)
Goal: paint R/C/I x low/med/high near roads, subdivide 1x1..4x4 lots on road frontage.
Acceptance: zoning tests, lots always touch a road.

## T-007 Building definitions + placeholder buildings (in-review, owner: AG)
Goal: data/buildings.json, placeholder colored boxes, MultiMesh per model per chunk.
Acceptance: 10,000 buildings batched cleanly for 60 fps.

## T-008 Demand + growth (in-review, owner: AG)
Goal: implement SIMULATION §3 & §12, RCI bars in top UI.
Acceptance: fixed map tests (R stops without jobs; I restores R demand).

## T-009 Power and water (in-review, owner: AG)
Goal: power plants, power lines, water towers/pumps, pipes, underground toggle, §9 flood-fill + capacity.
Acceptance: tests for connected, disconnected, and over-capacity farthest-drops-first.

## T-010 Budget + taxes (in-review, owner: AG)
Goal: monthly budget (§11), tax sliders per zone & tier, budget panel.
Acceptance: budget tests with known buildings.

## T-011 Land value, pollution, crime layers (in-review, owner: AG)
Goal: implement §4-7 with 4x4 coarse diffusion grid.
Acceptance: coal plant raises nearby pollution and lowers land value.

## T-012 Services (in-review, owner: AG)
Goal: police, fire, clinic, elementary school, park; road-network coverage + capacity (§10).
Acceptance: coverage tests (road falloff, disconnected zero, capacity scaling).

## T-013 Commute + traffic (in-review, owner: AG)
Goal: worker trip assignment, BPR congestion, unemployment, abandonment (§8).
Acceptance: tests (blocked road -> longer commute; jobs out of range -> unemployment/abandonment).

## T-014 Sampled cars (in-review, owner: AG)
Goal: visual cars along computed paths via MultiMesh, 1 per 20 trips.
Acceptance: 2,000 cars updated cleanly within 60 fps frame budget.

## T-015 Info views (in-review, owner: AG)
Goal: heatmap overlays for power, water, land value, pollution, traffic, crime, and services.
Acceptance: color/texture verification across view modes.

## T-016 Building info panel + problems icons (in-review, owner: AG)
Goal: click building to inspect stats/problems; floating icons for no power/water/jobs.
Acceptance: building inspection and problem icon tests.

## T-017 Milestones + unlocks (in-review, owner: AG)
Goal: data-driven population thresholds unlocking roads, zones, utilities, and services.
Acceptance: milestone progression and unlock gating tests.

## T-018 Save/load + autosave (in-review, owner: AG)
Goal: JSON v1 serialization with base64 layers (§13) and autosave hook.
Acceptance: save -> load -> state_hash() equal.

## T-019 Day/night + lighting pass (in-review, owner: AG)
Goal: WorldEnvironment ACES tone mapping, SSAO, sun cycle, emissive street lights.
Acceptance: day/night lighting, SSAO, and toggle tests.

## T-020 Settings + main menu (in-review, owner: AG)
Goal: new city (seed, map size), load, graphics quality presets, key bindings list.
Acceptance: settings preset/persistence and custom city tests.

## T-021 Performance pass (in-review, owner: AG)
Goal: time-slice monthly pass and 50k-pop 256x256 12-month benchmark.
Acceptance: < 50 ms/tick average at 50k pop.

## T-022 First real art (done, owner: AG)
Goal: replace placeholder boxes with original CC0 low-poly .glb models, document assets/CREDITS.md, and add 2-level LOD + distance culling.
Acceptance: all data/buildings.json model_paths load as real meshes; CREDITS.md present; full/box LOD and distance culling verified.

## T-023 Abandonment recovery (in-review, owner: AG)
Goal: recover abandoned buildings after 2 OK months, add 6-month / powered-job-zone unemployment grace period, and ensure abandoned buildings never count in population/jobs/tax/service demand.
Acceptance: R zoned first, I zoned 4 months later -> after 12 months most houses are occupied; explicit recovery and exclusion tests pass.

## T-024 Remove frame hitches (in-review, owner: AG)
Goal: split services recompute and traffic step across ticks (or WorkerThreadPool with deterministic apply) so no single tick spikes above 33 ms.
Acceptance: 50k-pop benchmark asserts worst single tick < 33 ms and prints it.

## T-025 New-player clarity (in-review, owner: AG)
Goal: no-power block hint + red zoned-lot overlay, missing toolbar buttons (R-Med, C-Med, C-High, I-Med, I-High, Gas, Wind, Water Tower), road placement failure reasons, scaled RCI bars, and "Next: <name> at <pop>" milestone label.
Acceptance: UI/logic tests covering all five clarity fixes.

## Build Spec V2 — Phase 1: One beautiful neighbourhood (STOP after P1-9)
- **P1-1 Capture and playtest tools** (`in-review`, owner: AG): `tools/showcase_builder.gd`, `tools/capture.gd` (10 fixed 1920x1080 Forward+ cameras + exposure metrics), `tools/playtest.gd` (command-only 10-year run), baseline "before" captures.
- **P1-2 Light, sky and exposure** (`in-review`, owner: AG): fix sRGB & over-exposure, 4-split zoom-scaled sun shadows, sky with drifting clouds & cloud shadows, aerial haze + extended terrain skirt, ACES/AgX, 12-min day cycle + time-of-day lock, moonlit-blue night.
- **P1-3 Terrain, water and nature** (`in-review`, owner: AG): 5-material dual-scale PBR terrain shader, shoreline wet sand/foam & scrolling Fresnel water, 6 tree species × 3 sizes (15k+ MultiMesh LOD + wind sway), near-camera tufts/bushes/rocks, clearing & regrowth.
- **P1-4 Roads that look like roads** (`in-review`, owner: AG): sloped terrain-following meshes, street/road/avenue cross-sections, rounded corners/T/cross/dead-end/mixed joins, PBR asphalt + jointed concrete sidewalks, markings/signals/furniture/bridges, night warm light pools.
- **P1-5 Procedural building generator** (`done`, owner: AG): `game/buildinggen/` real-scale metric generator, 8 styles × 8+ variants, interior-parallax per-window night lighting, designed road-facing lots, >= 85% frontage fill, 3-level LOD, construction/abandonment/demolition visuals.
- **P1-6 Landmark models** (`in-review`, owner: Claude): detailed police, fire, clinic, school, park, playground, coal plant, wind turbine (spinning), water tower, water pump, and lattice power pylons with sagging cables.
- **P1-7 Life** (`in-review`, owner: Claude): 8+ multi-part vehicle body types with curved lane paths/headlights/brake lights, near-camera pedestrians, chimney/plant smoke, birds, flags, boats driven by sim state.
- **P1-8 Zone overlay** (`in-review`, owner: Claude): visible only during zoning/road/bulldoze tool or zones view, clean lot outline + facing arrow, compact clustered "No power" icons.
- **P1-9 Performance and presets** (`in-review`, owner: Claude, combines PRs 35 to 38): Low/Medium/High/Ultra presets, automatic detail reduction, sky re-bake throttling, noise texture, chunked trees and street props, boats and birds, `tools/benchmark.gd`. 60 fps on Intel UHD is NOT confirmed until the benchmark is run on the owner's PC.

## Phase 2: A game you can play from start to finish
- **P2-1 Playable** (`in-review`, owner: Claude): start and pause menu, named saves, build menu with prices, tool hints, guide, warnings, new camera, roads carry power and water, stable growth and budget, exact saves, no month-end freezes.

## Antigravity's queue
Rules: section 9 of `docs/WORKING-TOGETHER.md`. One small pull request each.

**Graphics only** (24 December, 11:30 PM India time). **One piece at a time: open a draft pull request with before and after pictures close, at play height and far, then stop until the plan thread has reviewed it.** In this order, by what changes the whole view most:
1. Ground and distance: the land (brief 41, ground) together with light and far views, so nothing is flat, pale or washed out.
2. Trees (brief 41, tree), used everywhere trees stand.
3. Shops and offices in the game (V3-819, from `gpt/V3-819-commercial-buildings`): offices must not be near-black.
4. Houses, industry and public buildings remade in Blender (V3-811, 813, 814).
5. Streets close up (V3-817), then cars.
One Blender or Godot run at a time.

## OpenCode's queue
**Newest lists: 24 December, 11:30 PM India time. They replace everything said earlier.** Find your chat number and work down your list without stopping or asking. **OpenCode makes no new designs** (no models, textures or shaders): stop any you are doing and leave the pull request as it is.

**Rules for every chat:** get the latest `main`; one branch `oc/<task>-<name>` and one draft pull request per task, commit and push after every step, never merge, never close Godot by name. Fix a red GitHub check at most twice, then write why in the pull request and go on. A task is **claimed** once any pull request carries its number. When your list ends, take the top unclaimed task of the **Shared spare list** (code chats, top first): V3-604 (brief 18, once V3-602 and 603 have pull requests; branch from them) · V3-838 test: the automatic copy and named checkpoints load back the same city · V3-839 test: saves made by the current `main` still open after your branch's changes to saving · V3-840 test: every advisor message and warning appears in a city that has that problem.

**Chat 3 (code; no Godot).** 1. Fix #448 (V3-704). 2. Fix #437 (V3-603). 3. Fix #387 (V3-605): the help text says power plants and buses burn fuel, and the code does not do that; make the text say only what happens. 4. V3-703 (brief 26). 5. V3-700 and V3-701 (brief 31).

**Chat 7 (code; no Godot).** 1. Fix #425 (V3-606). 2. Fix #443 (V3-706). 3. Fix #446 (V3-602). 4. V3-709 (brief 24, rules only). 5. V3-710 (brief 29).

**Chat 8 (code; no Godot).** 1. V3-711: the rest of the chain, #431, then #432, then #449 (#429 is merged): keep each building on the one before and get each green. 2. V3-702 (brief 23). 3. V3-707 (brief 27).

**Chat 6 (repair only).** 1. #388 (V3-811): make each roof of `home_house_euro`, `home_house_us` and `home_walkup_euro` one closed surface sitting on the walls, with no piece loose. Change nothing else. Check it by measuring the model (brief 42, points 3 and 4), not only by looking. 2. Then take the Shared spare list.

**Chat 9 (no Godot).** Hunt for faults a new player would hit, in this order: roads near water and hills; money running out and loans; power and water shortages and their warnings; saving, autosaving and loading; bulldozing and undo; a new city with each map and option. For each real fault, a failing test in `tests/test_oc_hunt_*.gd` and a plain explanation in a draft pull request. No game code. #447 is stopped.

**Chat 4 (code; no Godot).** 1. Fix #444 and #445 (save tests); if something really is lost on saving, fix `sim/save_load.gd`. 2. V3-705 (brief 25, rules only). 3. V3-834: undo gives back money and map for every command in `sim/command_bus.gd` (`tests/test_oc_undo_all.gd`). 4. V3-835: every entry of `data/extensions.json` can be applied and survives saving. 5. V3-836: every milestone unlock names something that exists and can then be built. 6. V3-837: a 10-year city on each map type keeps people and money numbers sane.

**Chat 5 (code; no Godot).** 1. Fix #414. 2. Fix #415: it must check that every build card has a help topic. 3. Strengthen #436 (build and check every transit mode), #438 (really grow buildings in each city style) and #441 (really load a mod and check what it changed). 4. V3-708 (brief 22).

**Chat 10 (no Godot needed).** Build the automatic model check of `docs/briefs/42-model-check.md`. GitHub's check is the test run. #455 is stopped.

**Chat 11 (no Godot).** V3-819, **shops only**: the two shop models already on `main` appear in the game. Take the loading, fitting and tests from `gpt/V3-819-commercial-buildings`; leave offices as they are today. A test shows that a shop lot uses the new model. #452 and #457 are stopped.

**Shared spare list** (code chats, top first): V3-604 (brief 18, once V3-602 and 603 have pull requests; branch from them) · V3-838 test: the automatic copy and named checkpoints load back the same city · V3-839 test: saves made by the current `main` still open after your branch's changes to saving · V3-840 test: every advisor message and warning appears in a city that has that problem.

**Chat 3 (code; no Godot).** 1. Fix #448 (V3-704). 2. Fix #437 (V3-603). 3. Fix #387 (V3-605): the help text says power plants and buses burn fuel, and the code does not do that; make the text say only what happens. 4. V3-703 (brief 26). 5. V3-700 and V3-701 (brief 31).

**Chat 7 (code; no Godot).** 1. Fix #425 (V3-606). 2. Fix #443 (V3-706). 3. Fix #446 (V3-602). 4. V3-709 (brief 24, rules only). 5. V3-710 (brief 29).

**Chat 8 (code; no Godot).** 1. V3-711: the rest of the chain, #431, then #432, then #449 (#429 is merged): keep each building on the one before and get each green. 2. V3-702 (brief 23). 3. V3-707 (brief 27).

**Chat 6 (repair only).** 1. #388 (V3-811): make each roof of `home_house_euro`, `home_house_us` and `home_walkup_euro` one closed surface sitting on the walls, with no piece loose. Change nothing else. Check it by measuring the model (brief 42, points 3 and 4), not only by looking. 2. Then take the Shared spare list.

**Chat 9 (no Godot).** Hunt for faults a new player would hit, in this order: roads near water and hills; money running out and loans; power and water shortages and their warnings; saving, autosaving and loading; bulldozing and undo; a new city with each map and option. For each real fault, a failing test in `tests/test_oc_hunt_*.gd` and a plain explanation in a draft pull request. No game code. #447 is stopped.

**Chat 4 (code; no Godot).** 1. Fix #444 and #445 (save tests); if something really is lost on saving, fix `sim/save_load.gd`. 2. V3-705 (brief 25, rules only). 3. V3-834: undo gives back money and map for every command in `sim/command_bus.gd` (`tests/test_oc_undo_all.gd`). 4. V3-835: every entry of `data/extensions.json` can be applied and survives saving. 5. V3-836: every milestone unlock names something that exists and can then be built. 6. V3-837: a 10-year city on each map type keeps people and money numbers sane.

**Chat 5 (code; no Godot).** 1. Fix #414. 2. Fix #415: it must check that every build card has a help topic. 3. Strengthen #436 (build and check every transit mode), #438 (really grow buildings in each city style) and #441 (really load a mod and check what it changed). 4. V3-708 (brief 22).

**Chat 10 (graphics: trees).** Look at your own pictures before pushing (brief 38, hard rule). 1. The one-tree trial of `docs/briefs/41-trees-ground.md`: push it with its pictures and a draft pull request. 2. While it waits for review, do not make more trees. Make Blender models only, in `assets/models/blender/props/`, with line-up pictures: hedges and bushes (they are lumps today), then benches, street lamps, bins, bus shelters and fences. No game code.

**Chat 11 (graphics: ground).** Look at your own pictures before pushing (brief 38, hard rule). 1. The one-ground-patch trial of brief 41: push it with its pictures and a draft pull request. 2. While it waits for review, Blender models only, in `assets/models/blender/land/`, with line-up pictures: rocks, grass tufts, reeds, fallen logs, field rows and beach pieces. No game code.

**Shared spare list** (top first): V3-604 (brief 18, once V3-602, 603 and 733 have pull requests; branch from them) · V3-834 test: undo gives back money and map for every command in `sim/command_bus.gd` (`tests/test_oc_undo_all.gd`) · V3-835 test: every entry of `data/extensions.json` can be applied and survives saving · V3-836 test: every milestone unlock names something that exists and can then be built · V3-837 test: a 10-year city on each map type keeps people and money numbers sane.

## Goose's queue
**One chat only** (24 December). Rules: section 10 of `docs/WORKING-TOGETHER.md` and **brief 40**, which has the whole queue: fix V3-735 on `goose/V3-735-fires-2`, then V3-736, 738, 748, 749, 752, 753, 754, 760, 761, 762. Push each branch and go straight on; the plan thread opens the pull requests.

## Later (wanted by the owner, low priority)
A solid general game that looks and feels good comes first. Other ideas are in the table below. Then: Indian festivals; monsoon with flooding and drains; Mumbai style local trains and markets.

## Ideas waiting to be assigned
The owner's answers of 2026-12-23. Assigned to Antigravity on 2026-12-24, after its earlier queue. Listed by what the game gains most. Sizes are estimates: S about one pull request, M two or three, L more.

| Order | ID | Idea (read the brief) | Size | Suggested builder | Needs first |
|---|---|---|---|---|---|
| 1 | V3-711 | Cost, benefits and risks before confirming, extending planning mode (brief 21) | M | Antigravity | |
| 2 | V3-708 | Advisors with agendas, who can be fired, rewarded or bribed, propose projects and build after approval (brief 22) | L | Antigravity | V3-711 |
| 3 | V3-702 | People are born, grow up and grow old; needs for each age (brief 23) | L | Antigravity | |
| 4 | V3-709 | Empty land gains or loses value and looks it; nature lovers and complainers (brief 24) | M | Antigravity (logic), Antigravity (looks) | |
| 5 | V3-705 | A waterfront people use: beaches, promenade, riverfront, marina, sea views (brief 25) | L | Antigravity (logic), Antigravity (looks) | V3-607; better after V3-709 |
| 6 | V3-703 | Dams with a flood risk, flood walls, geothermal (brief 26) | L | Antigravity | V3-711 |
| 7 | V3-704 | Seasons by region change power and water need; cheap seasonal looks (brief 30) | M | Antigravity | |
| 8 | V3-700, V3-701 | Unlockable technology, research centre, unlimited top steps, top upgrades, cheat unlocks (brief 31) | L | Antigravity | V3-711 |
| 9 | V3-710 | Nature sanctuaries, wildlife, forestry, tourism (brief 29) | M | Antigravity | V3-709 |
| 10 | V3-707 | Cemeteries and crematoriums (brief 27) | S to M | Antigravity | V3-702 |
| 11 | V3-706 | Casinos (brief 28) | S | Antigravity | |

The owner settled: a goal opens technology and a research centre researches it; top resource steps are unlimited, costly and risky; dams can flood the city, with a preview, warning and off switch; seasonal looks only if they cost little speed and memory; ageing is real; advisors have agendas; waterfront is drawn along the shore; sea-view homes grow dear.

**Still open:** painted campus, park and industry areas (undecided; until then one extractor and one refinery with upgrades should meet demand).

**Left out:** long goods chains and elections (not wanted); running your own freight routes (unsure). Monsoon stays under "Later".

| ID | Fault | Owner | Status | Notes |
|---|---|---|---|---|
| V3-607 | A seaport can be placed inland: it must stand on the shore | Goose | done | #342 (Goose) |
