# Syncity Unlimited: Plan V3

Written 2026-12-22 from the owner's own answers. **This is the current plan.** Where it disagrees with any other file in `docs/`, this file wins. From `BUILD-SPEC-V2.md`, sections 1 (how to work), 2 (art direction), 9 (technical rules) and 10 (definition of done) still apply, except its "stop after Phase 1" rule and the changes listed here.

## 1. The game the owner wants

A relaxed SimCity 4 style city builder for the owner's personal use, on their own Windows laptop.

- **Zone in blocks, like SimCity 4.** Drag out an area and the game makes the plots and the small streets inside it. It must never feel like zoning is a strip stuck to a road.
- **SimCity 4 camera and look, or better.** Not a toy, and not a heavy high-end 3D game.
- **Traffic with the depth of Cities: Skylines.** Solving traffic is the main puzzle. People visibly go to work and come home.
- **Grid roads and curved roads, highways, public transport.**
- **Neighbouring cities that affect each other and trade,** with coal, oil and other resources, as in SimCity 2013.
- **Futuristic buildings** that can be expanded piece by piece.
- **City themes:** Indian, American, European, glass, single colour. This is what makes the game different.
- **Weather and disasters.**
- **A cheat menu** with unlimited money, and resources placed at a chosen spot.
- **No difficulty levels and no pressure.** Money and services matter, but a sensible city never collapses.
- Following a person is a nice extra. This is a city game, not a life simulator.

All of this belongs to the first full version. The stages below are only the build order. Nothing in the list may be moved to "later".

**Not needed:** Mac, Linux, phone, selling, multiplayer, difficulty levels.

## 2. Where the game stands

Checked on `main` at `7349f10` by running the tests, the ten-year playtest, small test towns and real pictures. "Built" means it is in the code. It does not mean every screen was played by hand.

| Wish | State | What was found |
|---|---|---|
| Zoning in blocks | **Missing** | Only land within 2 tiles of a road is used. A 20 x 20 zone on one street used 40 of its 400 tiles, and no inner streets were made. A block 8 deep between two streets used 50 % |
| SimCity 4 camera | **Partly** | Free 3D camera with 45 degree turn keys. No fixed views, no zoom steps |
| Curved and diagonal roads | **Built but broken** | The mesh faces down, so these roads are invisible from above and cars seem to drive on grass. One-line fix, tested (V3-01) |
| Highways | **Partly** | Straight and curved highways and ramps exist. Nothing can cross over an existing road, so real interchanges are impossible |
| Traffic | **Partly** | Home-to-work trips slow down on full roads. No shopping, school or freight trips, junctions have no limit, and rush hour is only a visual effect |
| Public transport | **Built** | Bus, tram, metro, train, ferry, with riders and fares |
| Weather, disasters | **Built** | Rain, storm, fog, snow, seasons; fire, tornado, earthquake, flood, meteor |
| Neighbouring cities | **Partly** | A region map with 29 plots exists, but touching plots do not share land (13.7 m height step at one border), and trade is with invented partners. A city with no power plant could agree to sell power |
| Coal, oil, resources | **Missing** | No deposits or mines. Power plants need no fuel |
| Futuristic buildings | **Missing** | Nothing |
| Themes | **Partly** | Four district looks that reuse the same few buildings. No Indian, American or European set |
| Cheat menu | **Missing** | Nothing |
| Follow a person | **Missing** | People on the street are decoration |
| City growth | **Works, slow** | The playtest city grew every year, to 2,602 people after 10 years. A basic town without services slowly shrank from 220 to 157 in 5 years |
| Windows app | **Missing** | It only runs from the Godot editor. Speed on the owner's laptop has never been measured |

### The 8 fixes from the earlier review
Do **not** start the branch `task/T-020-review-fixes`. That work is out of date: PRs #6 to #21 are merged and later PRs changed the same code.
- Re-tested and fixed: towns no longer die (1), and a loaded city continues exactly like the original for 12 months (5).
- The overlap (2), path (4) and new-city (6) problems have later fixes or tests in the code. Rebuilds (3), parks (7) and dense industry (8) were not re-tested one by one. V3-04 closes all of these with tests.

### Where the current game conflicts with the vision
1. **Zoning** follows the Skylines rule (plots only beside a road). Stage 1 changes it.
2. **Roads** allow one road per tile, so nothing can pass over anything. Stage 2 changes this at the base, before more road work is added.
3. **Region** has two separate systems, `sim/region.gd` (plots) and `sim/neighbours.gd` (four invented cities). Stage 3 joins them.
4. **Map:** the old plan's single 2 km map becomes one plot in a region. 2 km (256 tiles) stays the largest plot until the laptop's speed is known.
5. **Look:** "simple, low-detail" is dropped. The target is SimCity 4 or better from the normal playing height, not close-up realism.

## 3. Rules for building

1. **One builder per task.** Before starting, set the task to `in-progress` with your name in `TASKS.md`, in the task's own branch, and open a draft PR at once. If an open PR already has that task, take the next one.
2. One branch and one PR per task, always from the latest `main`, never stacked. Branch name `task/V3-XX-short-name`. Never commit to `main`.
3. Aim for under 400 changed lines. Split a big task into parts `a`, `b`, `c`, each working by itself.
4. **Look at the picture.** Every visible task needs pictures of the running game in the PR, taken from the normal playing camera. The invisible curved roads passed every test.
5. **Play it.** Every rules change needs the `tools/playtest.gd` table, before and after.
6. Old saves must still open. Add a save version and defaults for anything new.
7. New rules go in `sim/` with no drawing code, and numbers go in `data/`. Player actions go through `CommandBus`.
8. **Stop at the end of each stage.** The Claude in the owner's "Sim City" project plays and tests it before the next stage starts.
9. Original or CC0 work only. Never use names, models, pictures, sounds or text from SimCity, Cities: Skylines or any other commercial game.
10. If something is unclear, ask in the PR. Do not guess, and do not mark anything done that you have not seen working.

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
- Done when: the owner can send the result. Choose the default quality from it. Goal: 60 fps in a small town and 30 fps or more at 50,000 people.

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

---

## 5. What is not known yet
- Speed and graphics on the owner's laptop. V3-03 answers this, and larger maps and heavier graphics wait for it.
- Whether 256 tiles is a large enough plot. Decide after V3-03. The region already gives much more land.

## 6. Message for the builder

```
Plan V3 is now the plan for Syncity Unlimited. Run git fetch and read docs/PLAN-V3.md, AGENTS.md and TASKS.md on main. It replaces the older plans.
You are the only builder. Gemini has stopped.
First finish and merge your open Syncity pull requests. Start nothing else from the old plan.
Then build Stage 0: V3-01, V3-02, V3-03, V3-04, in that order. One branch and one pull request per task, each from the latest main, with pictures of the running game for every visible change.
Merge each one when its tests pass and you have checked it. When Stage 0 is finished, stop and tell me. The Claude in my Sim City project tests each stage before the next one starts.
```
