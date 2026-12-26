# Syncity Unlimited: Plan V3

> **26 December (the owner): speed comes first and the style is the clean, slightly cartoonish Quaternius one, not realistic. See `docs/briefs/51-speed.md` and `53-quaternius-models.md`.**

Written 2026-12-22 from the owner's own answers. Updated 2026-12-23 with their second and third sets of answers. **This is the current plan.** Where it disagrees with any other file in `docs/`, this file wins. From `BUILD-SPEC-V2.md`, sections 1 (how to work), 2 (art direction), 9 (technical rules) and 10 (definition of done) still apply, except its "stop after Phase 1" rule and the changes listed here.

## 1. The game the owner wants

A relaxed SimCity 4 style city builder for Windows. The owner plays it first. If it turns out well, they may later sell it cheaply, for example on Steam.

- **Zone in blocks, like SimCity 4.** Drag out an area and the game suggests the plots and the small streets inside it. The small streets have an off switch. It must never feel like zoning is a strip stuck to a road.
- **Graphics aiming at Cities: Skylines 2, play and rules like SimCity 4, with a modern free camera** (turn, tilt and zoom, as in Cities: Skylines; decided 2026-12-23). Realistic, not a toy. **It must look real from every angle,** so nothing may only work from one side.
- **Ordinary graphics settings, from Low to Very high.** Low runs on modest computers. Higher settings may ask for more.
- **Everything in the game may be sold.** Art, music and fonts are original, or under a licence that allows selling (CC0; SIL OFL for fonts), with the source recorded in `assets/CREDITS.md`. No "non-commercial" or "personal use" licences. Nothing is signed up for, published or paid for without the owner's yes.
- **Traffic with the depth of Cities: Skylines.** Solving traffic is the main puzzle. People visibly go to work and come home. The player gets all five tools: **lane control, traffic lights, one-way roads, roundabouts and bus lanes.** The owner loved how much the NAM traffic mod for SimCity 4 could do, but found it overly complicated: keep the depth, make each tool one or two clicks.
- **Grid roads and curved roads, highways, public transport.**
- **Neighbouring cities that affect each other and trade,** with coal, oil and other resources, as in SimCity 2013. The computer may run some neighbours, with an on/off switch. The owner also builds neighbours of their own.
- **Coal and oil run out,** and a city can live off them. Running out has an on/off switch.
- **Futuristic buildings, travel and transport** that make a city easier to run and can be expanded piece by piece. They can be locked or unlocked. Farms, mines and wells can be upgraded too.
- **City themes,** for the whole city or for one district. This is what makes the game different. **European, American and Indian must all be in the first version and work properly.** Indian means bazaars, temples and mosques, chawls, auto-rickshaws. Africa and other continents follow later.
- **Weather and disasters.**
- **A cheat menu** with unlimited money, and resources, coal and oil included, placed at a chosen spot.
- **A page of options before a new game starts:** city growth, computer neighbours, coal and oil running out, disasters, futuristic things locked or unlocked, cheats.
- **Play, pause and speed.** Everything can be planned and built while the game is paused.
- **No difficulty levels and no pressure.** Money and services matter, and a sensible city never collapses. A badly run city struggles, lives on loans, and struggles more. After too many loans the state or federal authority asks the mayor to resign and leave.
- **Big cities and big maps:** 200,000 people in one city as the first goal, several map sizes, much bigger ones too, and maps that can grow to some extent.
- **Living space fits the city.** In a dense, expensive city a person has less room and pays more rent than in a quiet town.
- **Homes people can afford.** When homes cost too much, people become homeless and struggle, and slums appear by themselves near the places they work, as in Tropico 4 and 5. The player gets several ways to solve it, above all less unemployment and poverty, and good-looking affordable homes. Slums are on by default and can be switched off.
- **A never-ending game.** A rich city always has something to spend on: loans to other cities, regional projects, mega projects such as a space elevator, and tourism wonders of its own. Piling up money is fine.
- **Cheats are part of the game,** switched on and off at any time, so nobody needs an outside mod for them. Playing normally stays the default.
- **Outside mods and AI players are welcome:** mods can add content, and an AI can play through an MCP server.
- **Slim, modern menus with our own icons.** The owner said the present ones feel like a cheap phone game.
- **Calm background music** to work to, with a choice of tracks. Free music or our own.
- Following a person is a nice extra. This is a city game, not a life simulator.

All of this belongs to the first full version. The stages below are only the build order. Nothing in the list may be moved to "later", except themes from other continents.

**When something has to give,** lower the graphics first and keep the deep simulation. Settings must let the owner raise and lower the graphics.

### The owner's own test
The game is ready when these first 30 minutes work without a problem:
1. Start a new city, switch on unlimited money and **pause**.
2. Build a basic town while paused: homes, shops, industry, the roads that join them, and power lines.
3. Look at the maps and plan.
4. Un-pause, change the speed, watch the traffic flow and the city grow.
5. Keep expanding.

**Also wanted (25 December):** Mac and phones; plan in `docs/briefs/49-phones-and-mac.md`, first-release platforms not yet decided.

**Not needed:** Linux, multiplayer, difficulty levels.

### The look, decided 2026-12-23
The owner wants a **realistic** city, not a cartoon, and a game that feels finished, like one from a large studio. They judge today's graphics at about half of the way there. The graphics aim at Cities: Skylines 2; how the game plays and works follows SimCity 4. SimCity 4 and its HD building mods are also worth studying. Study them, never copy them. Ray tracing is out: the laptop's graphics chip has no hardware for it, so the realism comes from textures, shapes, light and detail that run on it. This replaces "clean low-poly" in `docs/ART.md`.

---

### Added by the owner on 2026-12-23 (evening, India time)
Planning mode, a mayor's advisor, a neighbourhood happiness page, a city history timeline, optional missions with rewards, more achievements, mega towers in the manner of SimCity 2013, pedestrians with a foot traffic map, and a cheat menu that is tucked away (V3-400 to V3-410). Free building stays. Transport challenges are not wanted. The name stays as it is until the owner decides: rename nothing.

---

## 2. Where the game stands

Updated 2026-12-23, 14:15 UTC, for `main` at PR #234. Newer than the table: the game never ends (#213), checkpoints (#218), before-and-after and journey explanations (#217, #220), a city history timeline and more achievements (#223). **Built is not the same as finished:** roads, traffic and transport (`docs/reviews/2026-12-23-roads-traffic-transport.md`) and growth, money and neighbours (`docs/reviews/2026-12-23-growth-money-neighbours.md`) were tested by running the game's code, and most of what they found has been fixed since. The other notes come from the builders' own pull requests, not from hands-on play.

| Wish | State | Still open |
|---|---|---|
| **Saving** | Both serious faults fixed | Loading no longer overwrites a save, and a failed save keeps the city open (#185, #187). Not yet tried in the Windows app |
| Zoning in blocks | Built | Small streets have a lasting off switch (#133). Needs hands-on play |
| SimCity 4 camera | Built | Played without a problem in the 30-minute test |
| Curved roads, interchanges | Built | Curves and the diamond work. New roads no longer cut bridges, highways or interchanges (#119) |
| Traffic | Built | All five tools exist, on one Traffic page (#137, #141). Drivers share routes, cars queue and drive home. Jams in big cities can now be solved (#165). Test cities of 200,000 people still have very long journeys to work |
| Public transport | Built in part | Changing lines, more kinds of rider and lines to other cities (#142, #149, #160). A line now gives people jobs across a gap in the roads (#193), and there is a sky train (#175) |
| **The look: graphics and menus** | **Better, not finished** | New style, main screen and windows (#155, #166), better land and buildings (#158, #167). The owner likes the landscape better and finds roads and other infrastructure still disappointing |
| Weather, disasters | Built | Disasters now break things and cost money (#129), and weather changes solar and wind power (#132). All numbers are first guesses |
| Neighbouring cities and trade | Built | Trade between the owner's own cities is real (#130), and computer towns have a switch (#135). Selling to a computer town has no upper limit yet |
| Coal, oil, supply chains | Built | Running out has a switch (#133). Farms, mines and wells can be upgraded (#139) |
| Taxes, loans and failure | Built | Taxes and popularity steer growth (#117). Too many loans end in a letter asking the mayor to resign (#125) |
| Themes | Built | European and American need a quality pass, then Indian |
| Futuristic buildings | Built | Tower with sections, and a lock/unlock choice (#136). More of them wanted |
| Options before a new game | Built | #136. Most options sit below the visible part of the page |
| City size | About 200,000 people in test games (#157) | Maps of 3 and 4 km (#173), and land can be bought at the edge (#179) |
| Homes, slums, mega projects | Built, first version | Home prices, living space, slums and their cures, regional projects (#190 to #202). Tourism wonders are in #205 |
| Mods and AI players | Built, first version | Outside mods (#162) and an MCP server (#169) |
| Music | Built | Ten calm tracks with a choice (#159). The owner has not judged them yet |
| Cheat menu | Built | Unlimited power and water work without a plant (#132) |
| Follow a person | Built | Camera jumps between stops. The person does not walk the route |
| Windows app | Builds on GitHub | Not known to have been opened on the owner's laptop |
| Speed on the laptop | Test is in Settings | **Never measured** |

The old review branch `task/T-020-review-fixes` is not needed and must not be started.

### The owner's laptop
Dell Inspiron 5594: Intel Core i7-10510U (4 cores), 16 GB memory, Intel UHD Graphics with no separate graphics card, Windows 11 Home. The owner has played GTA 5 on it.

**Since 2026-12-23 the laptop's speed test blocks nothing,** by the owner's choice: build the game properly, with graphics settings for different computers.
- **Low and Medium** stay light enough for a computer like this one: at most 1,000 draw calls and 700,000 triangles for each picture (`tools/draw_budget.gd`), at every zoom step. Default: Medium.
- **High and Very high** (called Ultra in the menu today) may go beyond that budget for more detail, and are tuned too.
- **Speed aims on Medium** (start, not measured on real hardware): 45 frames a second in a small town, 30 at 50,000 people.
- Very big maps say honestly that they may be slow.

---

## 3. Rules for building

**Two Claudes and GPT build together since 2026-12-23,** by the owner's choice. The "Sim City" project leads: it keeps this plan and `TASKS.md`, and it plays and tests the whole game.

| Team in `TASKS.md` | Who | Owns |
|---|---|---|
| **City** | Sim City project | Zoning, growth, simulation, money, power and services, resources, cheats, new-game options, speed and pause, saves, disasters, weather, neighbours |
| **Roads** | Sim City project | Roads, junctions, traffic, public and futuristic transport |
| **Controls** | Sim City project | Camera, controls, sound and music, Windows app, and testing the whole game |
| **Interface** | Sim City project | The new menus and windows, and the visual direction of the whole game |
| **Mods** | Sim City project | Outside mods, and AI players through an MCP server |
| **Graphics** | Sim City project, since 2026-12-23 | How everything looks, speed on the laptop, building styles, futuristic buildings |
| **Helper** | The Claude in the original Syncity project | Small, light tasks only, because it has less weekly limit |
| **GPT** | GPT, since 2026-12-23 | Realistic buildings and textures (after its first fixes, V3-300 to V3-306). The Graphics team leads the look. It does not merge: the Sim City project does |

- **`docs/WORKING-TOGETHER.md` says how to claim a task, leave a question and merge.** Read it first.
- Take only tasks of your own team. If your work must change another team's files, keep that change small and name it in the PR.
- Look at the open pull requests before you start. If one already does the work, leave it.
- A bug goes to the team that owns that part.

1. **One builder per task.** Before starting, open a draft PR at once with the task number in its title. That is your claim. The Sim City project updates `TASKS.md`, so two branches never fight over it.
2. One branch and one PR per task, always from the latest `main`, never stacked. Never commit to `main`.
3. Aim for under 400 changed lines. Split a big task into parts `a`, `b`, `c`, each working by itself.
4. **Testing is kept small** (the owner, 2026-12-23): Claude teams check that the project loads and the tests of what they changed pass, and the GitHub check must be green. When all technical work is merged, one round with real clicks and the owner's 30-minute test, then fix what fails. No repeated rounds before that.
5. Say in the PR what was not tried.
6. Old saves must still open. Add a save version and defaults for anything new.
7. New rules go in `sim/` with no drawing code, and numbers go in `data/`. Player actions go through `CommandBus`.
8. **Tested before it counts.** A task is `done` only after it has been played, at the latest in the final test (V3-92). Keep building your next task meanwhile.
9. Original or CC0 work only. Never use names, models, pictures, sounds or text from SimCity, Cities: Skylines or any other commercial game.
10. If something is unclear, ask in an issue. Do not guess, and do not mark anything done that you have not seen working.

Numbers marked (start) are first guesses to tune by playtest.

---

## 4. Build order

### Stage 0: Make it visible and playable on the laptop

**V3-01 Curved roads can be seen**
- In `game/road_mesh_builder.gd`, `_ribbon_seg` lists its corners in the wrong order. Change `[a0, a1, b1, a0, b1, b0]` to `[a0, b1, a1, a0, b0, b1]`.
- Done when: a test checks that every curved, diagonal and straight road surface faces up, and `tools/capture_roads.gd` pictures `curves` and `overview` show the roads.

**V3-02 A Windows app to double-click**
- A GitHub Action builds `Syncity.exe` on every merge to `main` and keeps it as a download. Commit an export preset without secrets (`.gitignore` blocks it today). Include `data/` and `mods/`, an icon and a version number.
- Done when: the exe opens on the owner's PC without Godot, and a new city can be built, saved and loaded.

**V3-03 Speed test in the menu**
- A "Speed test" button that runs `tools/benchmark.gd` scenes inside the game and shows laptop model, graphics chip, memory, average and lowest frame rate for each quality level, with a "Copy result" button.
- Done when: the owner can send the result. Choose the default quality from it. The goals are in section 2.

**V3-04 Close the old review**
- Add one test for each of the 8 old review items in `docs/reviews/2026-12-22-T005-T020.md` (branch `claude/project-thread-ndzvcv`) that does not have one. Fix only what fails.
- Add a test that a basic town without services levels off and does not shrink year after year.

### Stage 1: It feels like SimCity 4

**V3-10 Block zoning** (most important task in this plan)
- Dragging a zone fills the whole rectangle. If the area is too deep for the roads around it, the game lays small streets inside it and joins them to the nearest road at the edge.
- Depth between streets: 4 tiles for low density, 6 for medium, 8 for high (start). A cross street every 16 tiles (start). Streets run along the longer side.
- Plots may be as deep as the block needs: 2 tiles for low, 3 for medium, 4 for high. Any zoned tile left over in the middle joins the plot in front of it as a garden, yard or car park.
- Before releasing the mouse, the player sees plots, streets, direction and total price. Shift: zone only, no streets. Alt: turn the street direction.
- Zoning is allowed with no road nearby. The block waits until a road reaches it.
- Files: `sim/lot_subdivider.gd`, a new `sim/block_planner.gd`, `game/tool_controller.gd`, `game/zone_overlay.gd`.
- Done when: a 20 x 20 zone beside one street uses at least 95 % of its land for plots and streets, every plot reaches a road, and blocks 4 to 12 deep between two streets leave no dead land.

**V3-11 SimCity 4 camera**
- Default view: four fixed directions (Q and E turn 90 degrees), six zoom steps, a fixed tilt for each step, streets running diagonally across the screen. Use a narrow lens (field of view 15 to 20 degrees) so buildings hardly change shape across the screen.
- The present free camera stays as an option in Settings and on one key.
- A narrow lens puts the camera much further away. Haze, shadow distance and building detail use distance today, so change them to use the visible size.
- Done when: pictures of all six zoom steps in all four directions are clean, moving is smooth, and clicking a tile picks the right one in every view.

**V3-12 The look at playing height**
- Judge from zoom steps 3 and 4 with the new camera. Fix what is weak today: pale empty ground between buildings, washed-out colours from far away, water icons on top of the city, sparse streets.
- Yards, car parks, plazas and trees fill the plots. Tall buildings need clear tops. Far away, a city must still read as homes, shops and industry.
- Portraits, news strip and World button can be hidden with one key, and are hidden in photo mode.
- Done when: day, sunset and night pictures of a 15,000 person city score 4 or more on the V2 list for scale, variety, grounding, far-away reading and night.

**V3-13 Growth worth watching**
- Buildings go up in stages, blocks fill in a believable order, and downtown grows taller over time.
- Playtest goals (start): 8,000 to 15,000 people after 10 years, about 50,000 after 30 years on a large plot. Growth is held back by things the player can see and solve.
- Growth, unlocks and money must stay in step. The playtest city now has $421,302 after 10 years with little to spend it on.

**V3-14 Undo and clear feedback**
- Undo and redo for at least 30 building actions, with money returned. The Query tool says in one sentence why a plot is not growing.

### Stage 2: Roads and traffic worth solving

**V3-20 Roads can cross over roads**
- Allow one ground road and one raised road on the same tile. This changes the base of `sim/road_graph.gd`, so also update path finding, bulldoze, saves, drawing, cars and transit.
- Do this before any other Stage 2 task. Nothing in the game may treat the two levels as joined except at a ramp.
- Done when: a highway passes over an avenue with traffic on both, it survives save and load, and removing one level leaves the other.

**V3-21 Real highways**
- Two separate carriageways, one tile for each direction. Smooth entry and exit lanes instead of a ramp tile. Minimum curve size.
- Ready-made interchanges that can be turned before placing: diamond, T-junction and cloverleaf, original designs.

**V3-22 Better curves**
- Draw curves with three clicks (start, bend, end), chain them without kinks, snap to existing roads and to 45 degrees. Junctions with curved roads look clean.
- Plots stay square, as in SimCity 4. Wedge-shaped gaps beside a curve are filled with trees, paving or small parks, not left empty.

**V3-23 All kinds of trips**
- Add shopping, school and freight to the present work trips. Morning trips go to work, evening trips go home, and the road load follows that. Freight runs from industry to shops, ports, rail and the map edge.
- Keep the present method (groups of trips on the road network). Do not simulate every person or car.
- Cars on screen must match: trucks near industry, full roads into downtown in the morning.

**V3-24 Junctions and queues**
- Every junction has a limit, set by its type: no signs, stop signs, traffic lights, roundabout, free-flowing ramp. A full junction delays every road into it, and cars visibly queue.
- Drivers share out between routes when one gets slow. Results must stay the same for the same city (no flicker between months).

**V3-25 Tools to solve traffic**
- Click a road to see how full it is, what kinds of trips use it, and the homes and jobs at each end, drawn on the map.
- Change road type in place without knocking down buildings. Turn a one-way road around. Set stop signs or lights at a junction. Ban trucks on a road.
- A "worst places" list with the ten slowest junctions. Click to go there.
- Done when: a jammed test town gets clearly faster after a bypass, a roundabout or a bus line, each shown with before and after numbers.

**V3-26 Public transport check**
- The five kinds exist. Play each one with a real line. Add shopping and school riders, stations where people change between lines, and lines to neighbouring cities.
- Done when: a metro through a dense downtown carries at least 25 % of its trips (start) and the roads show it.

### Stage 3: A region of living cities

**V3-30 One landscape**
- One land for the whole region. Each plot is cut from it, so rivers, hills and coasts carry on across borders and match the region map. Medium plots are 2 x 1 on the region map but square inside today: make them 256 x 128 tiles.
- The city view shows the real neighbouring land and skyline beyond the edge.
- Cities already saved keep their old land.
- Done when: the height difference along every shared border is under 0.1 m.

**V3-31 One neighbour system**
- Replace the four invented cities with the plots next door. A road, railway, power line or pipe that reaches a border appears at the same spot on the other side.
- Towns the computer runs have simple real numbers: people, jobs, power, water, goods.

**V3-32 Real trade**
- Deals for power, water, rubbish, workers, coal, oil, ore, food and goods. The seller must really have it and the buyer must really use it. Goods travel on the road, railway or port, and add traffic.
- A city the owner leaves keeps its deals running at its last known numbers. When the owner returns, it has been paid or billed.
- A region screen shows who sells what to whom, with lines between cities.
- Done when: city A makes power for city B, B runs with no plant of its own, and losing A's plant is felt in B.

**V3-33 Cities that affect each other**
- Jobs, shops, dirty air and tourists cross borders. One region project that several cities supply together, such as an international airport, built over time.

### Stage 4: Resources

**V3-40 Deposits:** coal, oil, ore and rich farmland in the ground, placed by the region's landscape and shown in a data view. Big enough to last many years.

**V3-41 Mines and wells:** coal mine, oil field, ore mine, each expandable with the present extension system (`sim/extensions.gd`), with visible trucks, piles and dirt.

**V3-42 Supply chains:** coal and oil feed power plants, ore and coal make steel, oil makes plastics, both make goods and electronics. Join this to `sim/specialisations.gd` and do not build a second system. A plant with no local fuel buys it from the world market by itself at a higher price, so the lights never go out by surprise.

**V3-43 A coal town, an oil town, a trade town:** each speciality changes how the city looks and earns. One playtest for each.

### Stage 5: Themes and the future

**V3-50 Theme system**
- `data/themes.json`: building looks, colours, roofs, shop signs, street lamps, trees and fences for each theme. Mods can add themes.
- Choose a theme for the whole city at the start, change it later, and give any district its own. "Mixed" uses several by share.
- Changing a theme repaints slowly, block by block, and never changes people or jobs.
- Replaces the four district looks. Old saves are translated.

**V3-51 to V3-55 The first five themes,** one task each, in this order:
1. **Indian:** flat-roof houses with terraces and water tanks, painted low-rise flats with balconies, busy shop rows with signs, sandstone and modern glass offices.
2. **American:** wooden suburbs, brick walk-ups, main street, stepped towers.
3. **European:** joined townhouses with steep roofs, courtyard blocks, corner cafes, squares, few towers.
4. **Glass:** modern glass and steel at every size.
5. **Single colour:** the player picks a colour, and buildings use shades of it.
- Each theme needs at least 12 different buildings: 3 small homes, 2 middle, 2 tall, 3 shops, 2 offices.
- Done when: five pictures of the same city, one for each theme, can be told apart at a glance from zoom step 4.

**V3-56 Future city**
- Late-game buildings that turn the streets around them futuristic. A giant tower built section by section (homes, shops, offices, park, power), up to 8 sections, plus a clean power plant, a sky train and a research campus. Original designs and names.
- Uses the extension system. The change spreads outward and can be switched off for each district.

### Stage 6: Extras and finish

**V3-60 Cheat menu:** its own button. Unlimited money, add money, unlimited power and water, unlock everything, always-high demand, disasters on or off, finish building at once, and a brush that puts coal, oil, ore or water at a chosen spot.

**V3-61 Follow a person:** click someone on the street or a home to see a name, home, job and journey, and follow them with the camera. Made up from the building's real data when clicked. Nothing is stored for each citizen.

**V3-62 Weather and disasters check:** play each one from start to end in a big city, with warnings, damage, emergency response and rebuilding. Fix what does not read clearly from the normal camera.

**V3-63 Long play:** a region of four connected cities with different themes and at least 100,000 people in total, played for 50 game years. No crash, no lost save, no month-end pause, and the speed goal from V3-03 still holds.

### Stage 7: The owner's second answers, and ready to launch

**V3-70 Options before a new game** (City)
- One page: city growth speed, computer neighbours, coal and oil running out, disasters, weather, futuristic things locked or unlocked, small streets in zones, unlimited money. Sensible defaults, so "Start" works at once.
- Saved with the city. Everything except the land can be changed later.

**V3-71 Loans and being asked to resign** (City)
- A city in debt struggles more with each loan. The game warns clearly and early. After too many loans (start: all four loans running and the city still losing money for a year) a letter from the state asks the mayor to resign, and the city is left.
- The saved city stays, so the owner can go back to an earlier save. A sensible city never gets there: show it with the playtest table. Never happens with unlimited money.

**V3-72 Computer neighbours switch** (City): off means only the owner's own cities are next door, and no deal depends on an invented one.

**V3-73 Coal and oil running out switch** (City): off means deposits never empty. The cheat menu can also refill coal, oil and ore.

**V3-74 Taxes and happiness steer growth** (City): higher taxes and unhappy people visibly slow growth, lower taxes speed it up. Before and after table.

**V3-75 Disasters that matter** (City): they cost money and damage roads and power plants, and the city can rebuild. Includes the check in V3-62.

**V3-76 Upgradeable farms, mines and wells** (City): extensions through `sim/extensions.gd`, at least two each. Graphics team makes the models.

**V3-77 Small streets switch** (City): a button on the zone tool that stays off until switched on again. Shift keeps working.

The Roads tasks below come from a hands-on review: `docs/reviews/2026-12-23-roads-traffic-transport.md`.

**V3-80 Roads never cut a bridge or highway by accident** (Roads): the preview warns, or the road passes under. A highway joins on cleanly from the end of a bridge or interchange. A roundabout on a crossroads replaces the crossing.

**V3-81 Drivers share out between routes** (Roads): a bypass really takes traffic, and a jam costs real time that slows the city. Completes V3-24.

**V3-82 Morning and evening** (Roads): people drive home in the evening, the load follows the clock, and cars slow down and queue where a road is full. Completes V3-23.

**V3-83 Bus lanes** (Roads): buses pass a jam, and cars lose that lane.

**V3-84 Lane control** (Roads): choose which way each lane may turn at a junction. The game always picks sensible lanes by itself, and one button resets them.

**V3-85 Traffic tools stay simple** (Roads): lanes, lights, one-way, roundabout and bus lanes on one page, one or two clicks each, with the effect shown.

**V3-87 More bridges, tunnels and highways** (Roads): tunnels under roads, bridges over junctions, several roads and other bridges, twin carriageways without a gap. Completes V3-21.

**V3-88 Transit and freight that reach everyone** (Roads): changing between lines, shoppers and pupils on board, lines to neighbours, freight on many routes, to ports and neighbours. Completes V3-26.

**V3-86 Futuristic transport** (Roads): a sky train first, that is really faster. Locked or unlocked by V3-70.

**V3-90 Menus and controls fit and make sense** (Controls): at 1366x768 and 1920x1080, with text at normal and 125 %.

**V3-91 The owner's own test** (Controls): play the first 30 minutes in section 1, repeat after every batch, and send each problem to its team.

**V3-92 Launch check** (Controls): everything in section 1 played from a new city to 50,000 people, saves reopened, no open serious bug. The speed test is not a condition.

**V3-100 European style works properly** (Graphics, first), **V3-101 American style works properly** (Graphics, first)
- Homes, shops, offices, industry and yards at every size. Streets, lamps and trees fit. Pictures from zoom steps 2, 3 and 4, by day and night.

**V3-102 Speed and graphics settings** (Graphics): the targets in section 2, and Low must be clearly faster than Medium.

**V3-103 Futuristic buildings** (Graphics): more of them, each making the city easier in some way, with sections to add.

**V3-104 Indian style in depth** (Graphics, needed for the first version): bazaars, temples and mosques, chawls, auto-rickshaws.

**V3-106 Fog and night roads from far away** (Graphics, first): fog thins out as the camera goes up, and busy roads at night are not white strips. See `docs/reviews/2026-12-23-look-and-speed.md`.

**V3-105 Other continents** (Graphics, after the first full version): Africa first.

### Stage 8: A game that looks good and is finished

The owner is not happy with how the graphics and the menus look, and wants a major upgrade of both. The goal is still SimCity 4 or better, seen from the normal playing camera: **a detailed model city photographed outdoors**, not a toy.

Rules for every Graphics task here:
- Same place, same camera, before and after, at zoom steps 1, 3 and 5, by day and night. Look at the pictures, write down the three weakest things, fix them, look again.
- Stay inside the laptop budget in section 2: at most 1,000 draw calls and 700,000 triangles on Medium. Better colours, textures and shapes first, more triangles last. Check with `tools/draw_budget.gd`.
- `docs/LOOK.md` gives the direction. Where it says nothing, section 2 of `docs/BUILD-SPEC-V2.md` counts.
- Made by us or CC0, listed in `assets/CREDITS.md`.

What pictures of the 47,000-person city show today: rows of the same tower, red and white boxes with small repeated windows, large empty green areas inside blocks, buildings standing in grass with no path to the road, one flat green land colour, pinkish trees that look dead, and a grey-green picture from far away.

**V3-108 Light, colour and sky** (Helper, already claimed): warm sun, clear shadows with some blue, rich but natural colours, no grey veil in clear weather. Noon, evening and night each look good. The exposure numbers in `BUILD-SPEC-V2.md` section 2 are checked by a test.

**V3-109 Land, water and trees** (Graphics): several kinds of ground that change with height, slope and wetness, visible from every zoom step. Shores, river banks and water that moves and reflects the sky. Healthy trees of at least six kinds, in natural groups.

**V3-110 Buildings look real, and no twins side by side** (Graphics): walls, windows, doors, roofs and tops with depth and believable size. Entrances face the street. No two buildings that look the same within the same view of a street at zoom step 2. Tall buildings have different outlines, not only different colours.

**V3-111 Roads and streets look finished** (Graphics): asphalt, markings, kerbs, pavements, crossings, lamps and street trees that differ by road type. Bridges, ramps and interchanges look built, not laid on the grass.

**V3-112 Blocks look full** (Graphics): the space between buildings is garden, yard, car park, path or square, and every building is joined to its street. Empty zoned land looks like a building plot.

**V3-113 The city from far away** (Graphics): at zoom steps 4 to 6 homes, shops and industry can be told apart, the centre stands out, and buildings do not turn into noise. Includes the neighbours' land and skyline.

**V3-114 Cars and people** (Graphics): more kinds of cars, trucks and buses in the right size, lights on at night, and people who fit the street. The Roads team decides how they move.

**V3-115 Public buildings, plants and mines** (Graphics): each can be recognised at zoom step 3.

**V3-116 Weather, seasons and damage can be seen** (Graphics): rain, snow, fog, storms, dry summers, broken roads and buildings, without hiding the city.

**V3-117 Coal, oil and trade towns look different** (Graphics): dust and piles, tanks and pipes, warehouses and cranes.

**V3-200 Direction for the look of the whole game** (Interface): mock-ups of the main screen, one window and the start menu, plus a short picture guide for the Graphics team. The owner sees them first.

**V3-201 One new style** (Interface): colours, letters, icons and buttons in one place (`ui/ui_theme.gd`), readable at 1366x768, with the colour-blind choice.

**V3-202 Main screen** (Interface): the city stays visible. Money, people, date, speed and demand at a glance. Building something takes at most two clicks.

**V3-203 Windows** (Interface): city hall, buildings, traffic, lines and advisers in the same style, the answer first and the details below.

**V3-204 Start menu, new city, load, settings, world map** (Interface): all new-game options can be found without searching.

**V3-205 First steps and help** (Interface): match the new screens, and can be switched off.

**V3-78 Balance for a long game** (City): a 30-year game stays interesting. Money, loans, disasters, trade and resources are tuned by playtest, and selling to a computer town is limited by its size.

**V3-79 Why many buildings empty at once** (City): find the cause of the drops in years 21, 24 and 26, and fix it or explain it to the player.

**V3-89 Roads and traffic in a big city** (Roads): a sensible city of 50,000, of 100,000 and later of 200,000 has jams that good roads and transit can solve, shown with before and after numbers. The slowest work step at 50,000 people is back where it was at `7139f20`.

**V3-93 A long game by hand to 50,000 people** (Controls): played with real clicks, including jams, taxes, a loan, a disaster and two cities that trade.

**V3-94 Calm background music with a choice of tracks** (Controls): calm music that suits working, in a few moods, with a small player to pick, skip or switch off tracks and its own volume. Our own or CC0, licence checked on its own page and listed in `assets/CREDITS.md`. City, traffic, nature and weather sounds follow what is on screen.

**V3-95 Saves, crashes and the Windows app** (Controls): saves from older versions open, automatic saving works, and a crash loses little. The app starts on the owner's laptop.

**V3-96** (dropped as a launch condition on 2026-12-23): if the owner ever sends a speed test result, the Graphics team uses it.

### Stage 9: Big, alive and never-ending

From the owner's third answers on 2026-12-23. All of it belongs to the first version. Numbers marked (start) are first guesses.

**V3-210 Cities of 200,000 people** (City, first)
- Find out why growth stands still near 50,000 and remove the cause, or tell the player clearly what holds the city back.
- Goal: 200,000 people in one city, by way of 100,000, on a plot size that fits. The speed limits in the tests stay as they are for 50,000, and get their own measured limits for the bigger sizes.

**V3-211 Home prices and homeless people** (City)
- Every home has a price that follows land value, demand and how many homes are free. People with low pay who can't afford one lose it and become homeless. The number is shown, with the reason and the places.
- Homeless people work less, are ill more often and are unhappy, and the mayor's rating feels it. A sensible city has few.

**V3-212 Slums appear by themselves** (City)
- When enough homeless people work in an area, simple homes appear on free land near their work, without the player zoning them. They grow and shrink with the problem.
- They bring fire, health and crime trouble, and workers for nearby jobs. Shown with respect: these are people's homes.
- On by default, with an off switch among the city options. The cheat menu can remove slums and homelessness at once.

**V3-213 Ways to solve it** (City), each with a clear price and effect:
- **less unemployment and poverty:** more jobs that fit the people, training and schools, fair pay, buses to where the work is
- affordable homes that look good, as a zone rule or a public building
- shelters, and help with rent (a policy "Rent Help" exists)
- improve a slum in place with water, power, paths and clinics, so it turns into a normal neighbourhood
- homes outside the city, in a neighbouring city, with transport to work
- clear a slum, which only moves the people unless they get homes
- Done when: a test city with a slum gets rid of it in at least three of these ways, shown with before and after numbers.

**V3-218 More map sizes, bigger maps, and maps that can grow** (City): small to very large, chosen before the start. A city can buy land at its edge, up to a limit. Saves, region map and neighbours stay right. Each size is measured, and the page says which ones suit this computer. Graphics and Roads check that their parts keep up.

**V3-219 Living space for each person** (City): square metres per person follow living standard, wealth, rent and density. The home panel shows space and rent for each person, a map view shows both, and crowding makes people unhappy. Dense, expensive centres hold many people in small homes, villas hold few.

**V3-214 Lend and invest** (City): lend money to other cities in the region at interest, with a small risk that they pay late, and put money into regional projects that pay back.

**V3-215 Regional and mega projects** (City): very expensive, built in stages over years, some shared by several cities. A space elevator first (start), then two or three more, original in name and design. Each changes how the city or the region works. Uses the present region project, and respects the futuristic lock.

**V3-216 Tourism wonders** (City): only one of each in the whole region, bringing visitors, and with them traffic, hotels and jobs.

**V3-217 A game that never ends** (City): no final goal and no forced end. New goals and projects keep coming, and a city of 100 years still runs well.

**V3-220 Outside mods** (Mods): a mod is a folder that adds or changes buildings, styles, numbers, music and texts. The start menu lists mods and switches them on and off. A broken mod is skipped with a clear message, never a crash or a damaged save. Say plainly whether mods can run code, and if so, ask before the first run.

**V3-221 An AI can play the game** (Mods): an MCP server through which an AI reads the city and acts through the same `CommandBus` as the player, so it can't cheat unless cheats are on. Off by default, reachable only from the same computer, with a clear sign on screen while an AI plays and a button to stop it. Also useful for our own long play tests.

**V3-123, V3-124 Models for the projects, wonders, slums and affordable homes** (Graphics): simple stand-ins come with the rules, the real models follow.

**More Helper tasks:** V3-125 help topics for what #157 to #175 added, such as Deep Wells and "Nowhere left to build". V3-126 cars that look squashed near a crossing. V3-127 the road beside a disaster hole ends in a turning circle.

**GPT's tasks,** from its review of `main` at `9e72b58` (2026-12-23). The line numbers are from that version.
- **V3-300** Loading reads and checks the chosen save before anything is written. The city being left goes to a separate recovery slot. A damaged target leaves the current city playable.
- **V3-301** Save and quit, closing the window and leaving a city only go on after a save succeeded. Otherwise offer Try again, Save under another name, and Leave without saving.
- **V3-302** Recovery copies can never share a file name with a city the player named.
- **V3-303** A transit line can give people jobs that no road reaches, within its capacity, and travel time counts the way they really go.
- **V3-304** Cutting transit funding makes waits longer in the route choice too.
- **V3-305** Menus and the first-steps guide work with the keyboard, with a visible outline. The guide can be brought back and shows its progress.
- **V3-306** No long stalls in big cities: measure traffic, month end and saving separately, then make both timing checks pass.
- **V3-307** Named checkpoints and a rolling history, so a bad change can be undone.
- **V3-308** Before and after for a road or line: commute time, jobs reached, riders, upkeep, queues.
- **V3-309** Why a chosen resident travels the way they do, matching the route really used.

**Small tasks for the Helper:** V3-118 lamps on traffic lights show the colour cars obey. V3-119 a broken road shows a hole. V3-120 better models for farm, mine and well upgrades. V3-121 help topics for everything new since #120. V3-122 benches, bins, signs and fences that fit each style.

---

## 5. What is not known yet
- Why 100 to 190 buildings emptied at once in years 21, 24 and 26 of a 30-year test city. It recovered by itself. (City)
- Real speed on the owner's laptop. The speed test in Settings answers this once the Windows app runs there.
- How the new systems feel together in a long game played by hand.
