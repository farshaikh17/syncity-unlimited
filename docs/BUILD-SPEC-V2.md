# Syncity Unlimited: Build Spec V2

> **Out of date in places.** `docs/PLAN-V3.md` is the current plan and wins wherever the two disagree.

This is the full instruction for the next stage. It replaces "GEMINI-ROUND-2". Where it disagrees with `docs/GDD.md`, `docs/ART.md`, `docs/ARCHITECTURE.md` or `docs/BACKLOG.md`, this file wins. If you already started Round 2, finish and push the task you are on, then switch to this.

Re-read the relevant section before starting each task. Do not work from memory.

---

## 0. The situation

The simulation works and is well tested. The game does not look or feel like a city builder anyone would choose to play. The owner is disappointed and may abandon the project. More systems on top of the current presentation will not fix that.

The standard is a game that stands next to SimCity 4 in depth and charm, with modern 3D lighting. A stranger who sees one screenshot must recognise a living city, not a prototype.

**"Tests pass" is not "done".** Every visible task is judged by looking at pictures of the running game. You are expected to look at them yourself, criticise them honestly, and redo the work until they are good.

### What is wrong today (checked in the code and on screen by Claude)

| # | Problem | Where |
|---|---|---|
| 1 | Every building is painted one flat green, blue or yellow. A shared `material_override` and a zone tint replace the model's own material | `game/building_view.gd` `_material`, `_building_color` |
| 2 | 27 building types share 11 models. Models are normalised to a unit cube and stretched to fit, so proportions are wrong | `game/building_view.gd` `_rebuild_chunk`, `data/buildings.json` |
| 3 | Beyond 420 m every building becomes a plain coloured box. Normal play is often further out than that | `DEFAULT_LOD_FULL_DISTANCE` |
| 4 | Buildings never turn to face their road. There is no lot: no lawn, path, parking, fence or tree | `game/building_view.gd` |
| 5 | The ground is one untextured vertex-colour mesh, over-bright and pastel. Vertex colours are authored as sRGB but `vertex_color_is_srgb` is not set. That alone does not cure the over-exposure, so find the remaining cause | `game/map_view.gd`, `game/day_night.gd` |
| 6 | There is not one tree on the map | nowhere |
| 7 | Roads are flat grey rectangles with no markings, kerbs, sidewalks or crossings. They are flat per tile, so they do not follow slopes | `game/road_mesh_builder.gd` |
| 8 | Street lamps are floating 45 cm cubes that give no light | `game/day_night.gd` |
| 9 | The zone grid and red "no power" squares are always drawn at full strength over the city | `game/zone_overlay.gd` |
| 10 | Police, fire, clinic, school, park and power plants are coloured boxes | `game/service_view.gd`, `game/utility_view.gd` |
| 11 | The horizon is a brown-black band where the map ends. No haze, no clouds | `scenes/main.tscn` |
| 12 | The interface is a row of default grey text buttons. No icons, prices, tooltips or categories | `ui/toolbar.gd` |
| 13 | There is no sound at all | nowhere |
| 14 | Buildings pop in instantly. No construction, no smoke, no people | nowhere |
| 15 | 48 people live in a "duplex" on a 16 x 16 m lot. Numbers do not match what you see | `data/buildings.json` |

---

## 1. How you must work

### 1.1 Build the camera before the scenery
First task: `tools/capture.gd`, run as `godot --path . --script res://tools/capture.gd -- <set>`. It must use the real renderer (Forward+), not `--headless`.

It builds a fixed **showcase city** from a seed: downtown, suburb, industry, a waterfront, a hill and a park, about 15,000 people. It then saves 1920x1080 PNGs into `captures/<task-id>/` from these fixed cameras:

1. `street`: 25 m above a residential street, noon
2. `suburb`: 120 m, 40 degree pitch, morning
3. `downtown`: 250 m, afternoon, long shadows
4. `overview`: 900 m, whole city
5. `waterfront`: 150 m, sunset
6. `industry`: 180 m, overcast
7. `night_street`: 60 m, night
8. `night_overview`: 700 m, night
9. `ui_build`: default play view with a build menu open
10. `ui_data`: default play view with a data view open

Keep `captures/` out of git except the final set for each PR, saved as JPG in `docs/captures/<task-id>/`.

### 1.2 The look, criticise, redo loop
For every visible task:
1. Capture. Open every image and actually look at it.
2. Write down at least five specific faults per image ("tree shadows are pure black", "kerb floats 10 cm above the lawn").
3. Fix them and capture again.
4. Repeat at least **three** full rounds. Stop only when every rubric line below scores 4 or 5.
5. Put the first and last capture side by side in the PR, with the scores and the faults that remain.

**Rubric, 1 to 5 each:** colour and exposure; sense of scale; variety (no visible repetition); grounding (nothing floats, clips or hovers); detail at street level; readability from far away; night; overall "would I click on this on Steam".

Score honestly. Claude re-scores from the same images and sends back anything inflated.

### 1.3 Play it like a person
`tools/playtest.gd` drives the game through the **same commands and tool controller a player uses**. It must never call `spawn_building`. It starts with the default money, builds a sensible town, runs 10 years, and logs population, jobs, money, abandonment and the top complaints each year. Run it for every simulation or balance change and paste the table into the PR.

### 1.4 Branches, PRs, stopping
- One branch and one PR per task, stacked, each based on the previous one. Never commit to `main`. Never merge.
- All tests pass before each PR. Never weaken or skip a test to get green.
- **STOP after Phase 1 and wait for the owner.** Phase 1 is one beautiful neighbourhood, and the owner decides from it whether the project continues. After approval, run Phases 2 to 6 without stopping.
- If you run out of budget mid-phase, push what you have and state exactly which task you were on.

### 1.5 Shortcuts that are not allowed
- Boxes, single flat colours or default Godot widgets as a finished result
- One model stretched to several sizes
- "Placeholder for now" in anything called done
- Listing a feature as complete when it has no button, no feedback or no visible effect
- Tests that only check that a node or a file exists
- Claiming something looks good without opening the capture

### 1.6 Legal
Original work or CC0 only. Record each asset in `assets/CREDITS.md` with name, author, URL, licence and date. Open the licence on the asset's own page before downloading. Never use files, textures, models, sounds, names, logos or text from SimCity, Cities: Skylines or any other commercial game, and do not trace their buildings.

---

## 2. Art direction

**Look:** a sunny, slightly idealised real city, like a detailed architectural model photographed outdoors. Realistic proportions and materials, rich small detail, warm light. Not a toy, not neon, not flat-shaded low-poly.

**Palette:** grass is muted olive green, never mint. Asphalt is dark warm grey. Roofs are terracotta, slate, tar and gravel. Walls are brick, cream render, concrete, sandstone and blue-grey glass. Bright colours only on signs, awnings, cars and playgrounds.

**Exposure targets, measured in the noon `suburb` capture (8-bit sRGB):** sunlit grass averages between (85,105,50) and (125,145,85). Asphalt between 60 and 100 grey. Sunlit white walls below 245. Under 1 % of pixels fully white. Shadows stay readable, above 15. Add these as an automatic check in `tools/capture.gd`.

**Assets to use** (check the licence on each page first):
- Surfaces and skies: Poly Haven, ambientCG
- Vehicles and props: Kenney (kenney.nl), Quaternius (quaternius.com)
- Kenney City Kit (Suburban, Commercial, Industrial, Roads) can supply small props. Do not use its toy-style buildings as the main buildings, because they do not match this look.

---

## 3. PHASE 1: One beautiful neighbourhood, then STOP

Goal: a 48 x 48 tile area with about 12 blocks that looks finished. Real terrain, real roads, houses, a shopping street, a few mid-rise buildings, a park, a police station, trees, cars, day and night. Everything goes through the real game renderers, so it carries over to the full game. It is not a separate demo scene.

### P1-1 Capture and playtest tools
As in 1.1 and 1.3. Commit "before" captures first.

### P1-2 Light, sky and exposure
- Find and fix the over-exposure. Meet the targets in section 2.
- `DirectionalLight3D` sun with 4 shadow splits, soft edges and a tuned bias, so there is no shadow acne and no floating shadows. Shadow distance scales with zoom.
- Physical or HDRI sky, visible drifting clouds, and soft cloud shadows moving over the land.
- Aerial haze that blends the map edge into the sky. The brown-black horizon must be gone. Extend terrain visually past the playable edge.
- AgX or ACES tone mapping, subtle SSAO, bloom only on real light sources, slight colour grading.
- A day lasts 12 real minutes at 1x by default, with a "time of day" lock in settings (morning, noon, sunset, night, cycle).
- Night is moonlit blue and readable, never black.

### P1-3 Terrain, water and nature
- Terrain shader blending at least 5 PBR materials (short grass, dry grass, soil, sand, rock) by height, slope and noise. Two texture scales so tiling is not visible from any capture camera.
- Shoreline: wet sand band, shallow-to-deep colour change, soft foam edge.
- Water: two scrolling normal maps, Fresnel reflection, sun glint, depth-based transparency.
- Trees: at least 6 species with 3 sizes each. Natural clumps from noise, denser near water and on slopes, never in rows. Wind sway in the shader. MultiMesh with full, reduced and billboard levels. Default map has 15,000 or more.
- Grass tufts, bushes and rocks near the camera only.
- Building or paving removes trees underneath. Bulldozed land regrows slowly.

### P1-4 Roads that look like roads
- Mesh follows terrain corner heights, with smoothed slopes. It never floats or sinks.
- Cross-sections: **street** 1 tile, 2 lanes, narrow sidewalk, no centre line. **Road** 1 tile, 2 lanes, dashed centre line, kerbs, sidewalks. **Avenue** 2 tiles, 4 lanes, planted median with trees.
- Correct pieces for straight, corner (rounded), T, cross, dead end (turning circle) and joins between different types. Stop lines, zebra crossings, turn arrows on avenues, traffic lights on road and avenue crossings, stop signs on streets.
- PBR asphalt with wear, patches and manhole covers. Concrete sidewalks with joints.
- Furniture: lamp posts with real posts, street trees, bins, benches, hydrants, bus shelters, parked cars. Spaced by rule with random variation.
- Bridges built automatically over water: deck, railings, piers.
- Night: lamps throw warm pools of light. Use a cheap projected-light texture or decal for most, and real lights only near the camera.

### P1-5 Buildings: a generator, not a handful of models
Write `game/buildinggen/`, a procedural generator that produces meshes from **style definitions** in data. It must create believable, varied architecture at correct real-world scale, never by stretching.

**How it works**
- Input: lot size in metres, floors, style id, seed, wealth tier. Output: mesh, material parameters, lot layout, lower-detail versions.
- Floor height 3.0 m for homes, 4.5 m for shops at ground level, 3.6 m for offices. Doors 2.1 m. People and cars must look the right size next to them.
- Composition: base, middle and top. Footprints include rectangle, L, U, T, courtyard, stepped tower, podium plus tower.
- Real geometry for what shows in silhouette: roofs (gable, hip, mansard, flat with parapet), chimneys, dormers, porches, balconies, bays, cornices, awnings, stairs, roof plant, water tanks, billboards, antennas.
- Facade shader for windows: frames, glass reflection, curtains, and simple interior parallax. **Each window switches on and off individually at night** with 3 to 4 warm and cool tints. Offices empty out late, homes light up in the evening.
- PBR wall materials: brick (3 colours), render (6 colours), timber siding, stone, concrete, metal panel, curtain glass. Dirt gradient at the base and under sills.
- Shared materials and a texture atlas or array to keep draw calls low. Cache by (style, seed bucket).

**Styles needed in Phase 1 (8 or more distinct buildings from each)**
1. Small wooden bungalow
2. Two-storey suburban house with garage
3. Brick row house
4. 3 to 5 storey walk-up apartments with fire escapes or balconies
5. Main-street shop with flat above, awning and sign
6. Modern convenience store with parking
7. 6 to 10 storey 1930s-style office with a stepped top
8. Glass mid-rise office

**Lots.** Every building sits on a designed lot: front path, driveway, lawn or paving, fence or hedge, back garden, garden shed, pool (wealthy only), bins, trees, parked car. Shops get a paved apron. Offices get a small plaza. The front always faces the road. Corner lots face the corner or the bigger road.

**Frontage.** Lots fill each block side with no random gaps. At least 85 % of zoned road frontage must be covered when demand is high. Fix `lot_subdivider.gd` so blocks fill, and add a test.

**Level of detail.** Full mesh, then simplified mesh with the same facade texture, then a small textured impostor. No building ever turns into a flat coloured box. Changes must not be noticeable in a slow zoom.

**Growth on screen.** Lot cleared, then scaffolding and a crane, then the finished building over about 10 to 20 game days, with dust. Abandoned buildings get boarded windows, dark glass, graffiti-like stains and overgrown lawns, not grey paint. Demolition gives a dust cloud.

### P1-6 Landmark models
Original detailed models with their own lots: police station with patrol cars, fire station with red doors, clinic with ambulance bay, school with playground, small park (paths, pond, benches, trees), playground, coal plant (chimneys, coal heap, conveyor, smoke), wind turbine (turning blades), water tower, water pump. Power lines are real pylons with sagging cables.

### P1-7 Life
- Cars: 8 or more body types, varied colours. They keep to their lane, slow at junctions, queue, and use headlights and brake lights at night. No sliding sideways and no 90 degree snaps at corners: follow curved paths.
- Pedestrians: simple animated people on sidewalks, in parks and outside shops, near the camera only.
- Chimney smoke, plant smoke matching real pollution, birds, flags, a few boats.
- Quantities follow the simulation: busy roads look busy, abandoned areas look empty.

### P1-8 Zone overlay
Visible only while a zoning, road or bulldoze tool is active, or in the zones data view. Drawn as a clean outline per lot with a light fill and an arrow showing which way the lot faces. Unzoned and developed land shows no overlay in normal play. "No power" becomes a small icon above the building, grouped when zoomed out.

### P1-9 Performance on the owner's PC
Neighbourhood scene at 1080p on High: 60 fps average, lowest 1 % above 45. Report GPU name, average, 1 % low, draw calls and triangles for each camera. Add Low, Medium, High and Ultra presets that really change shadows, tree density, LOD distance, SSAO and reflections.

### STOP
Post the final 10 captures, a 60 second gameplay recording if you can make one, the rubric scores, the performance table and your own list of the 10 weakest things. Then wait for the owner.

---

## 4. PHASE 2: Reliability and core feel

**P2-1 Saves.** A save made on any day of the month must continue exactly like the original. Today it can drift, because half-finished monthly work (`_poll_coarse`, `_lv_coarse`, traffic and service slices, `_pending_water`) is not saved. Test every day 0 to 29: save, load, run both 90 days, equal `state_hash()`. Named save slots with screenshot, city name, population and date. Autosave keeps the last 3.

**P2-2 Speed test.** The "worst tick under 33 ms" test fails at random (32.6 to 38.6 ms on Claude's machine). Reduce the peaks, then assert on the median of three runs. Do not raise the limit.

**P2-3 Tools that feel good**
- Live preview of exactly what will be built, with cost beside the cursor. Green when valid, red with the reason when not.
- Undo and redo for at least 50 steps, with money returned.
- Road tool: drag straight and L-shaped routes, shows length and cost, upgrades existing roads in place.
- Zoning drags a rectangle and **lays internal streets automatically** when the block is too deep for its lots. Holding Shift turns that off.
- Bulldozer previews what will be lost. Pipette copies the building or zone under the cursor.
- Hotkeys for every tool, shown in tooltips and rebindable.
- Every failure gives a short reason. No silent failures anywhere.

**P2-4 Camera.** Smooth zoom toward the cursor, eased movement, middle-drag pan, Q/E rotate, tilt gets flatter as you zoom in, never clips into terrain or buildings, bookmarks on F5 to F8, follow a car or person, photo mode with hidden interface.

**P2-5 Underground view.** Terrain fades, pipes show with flow and pressure colours, buildings become ghost outlines.

**P2-6 Numbers that match what you see.** Residents and jobs follow floor area. Starting point: detached house 2 to 5 people, row house 4 to 8, walk-up 20 to 60, mid-rise 80 to 200, tower 300 to 1,200. Rebalance demand, service capacity, taxes and milestones to match, and prove it with the playtest.

---

## 5. PHASE 3: Interface and feedback

**P3-1 Visual language.** One custom theme. Dark translucent panels, 8 px rounding, one accent colour, a clear CC0 or OFL font (record its licence), 4 px spacing grid. Original icon set, 60 or more, one consistent line style. Scales from 1280x720 to 4K. Colour-blind-safe data palettes.

**P3-2 Layout**
- **Bottom centre:** category buttons with icons: Roads, Zones, Power, Water, Police and Fire, Health, Education, Parks, Transit, Landmarks, Terrain, Bulldoze. Opening one shows a tray of cards with picture, name, price and monthly cost. Locked items are dimmed with the unlock condition.
- **Bottom left:** city name, date, speed control, day and night indicator.
- **Bottom right:** money with monthly change, population with trend, demand bars R, C and I that open the detailed demand panel.
- **Top right:** mini-map with data view choices.
- **Right side:** alerts, stacked, at most 4, click to fly there.

**P3-3 Query panel.** Click any building: name, picture, wealth, residents or jobs, happiness, age, power and water, education, commute time and route drawn on the map. Then "what people like" and "what people dislike" with the actual numbers from the desirability formula. Show **why** it is abandoned or cannot grow. Click a road for traffic volume, capacity and who uses it. Click empty land for land value, pollution and why nothing is growing.

**P3-4 Data views.** Power, water, traffic volume, commute time, land value, air pollution, water pollution, garbage, crime, fire risk, health, education, wealth, happiness, zones, transit use. The city turns light grey and the data is a smooth coloured layer with a legend, hover value and a one-line explanation of how to improve it.

**P3-5 Advisors.** Seven original characters with original portraits and voices in text: Finance, Safety, Health and Education, Transport, Utilities, Environment, City Planning. Each watches real numbers and gives specific, clickable advice ("Commutes from Millbrook average 47 minutes. A bus line along 4th Street would help"). Generic tips are not allowed. Each has a mood shown by the portrait.

**P3-6 News and mail.** A ticker with 150 or more original lines tied to real events and conditions, with light humour. No repeats within 40 lines.

**P3-7 Graphs and budget.** Graph panel for 20 or more statistics over 1, 10 and 100 years. Budget with tax per zone and wealth level, funding slider per department and per building, loans, neighbour deals, and a forecast for the next 12 months.

**P3-8 Sound.** Ambience that mixes by what is on screen: birds, traffic, industry, crowd, water, wind, night insects. Interface sounds, build sounds, sirens, at least 6 CC0 or original music tracks, with separate volume sliders.

**P3-9 First hour.** An optional guided start of 10 to 12 short steps that highlight the actual buttons, and a searchable in-game help page for each system.

---

## 6. PHASE 4: Simulation depth

Each system needs its rule, its numbers in `data/tuning.json`, a data view or panel, an advisor reaction, a visible effect in the city, tests, and a playtest table.

**P4-1 Demand in detail.** Residential in three wealth levels. Commercial services in three, offices in two. Industry in four: farming, heavy, manufacturing, high-tech. Each has its own demand, tax and growth limit. Limits are raised by things the player builds: parks and recreation for homes, highway and neighbour links for industry, airport for offices, landmarks for wealthy residents.

**P4-2 Growth stages.** 8 stages per zone family. Bigger stages need population, land value, transit and services. Lots merge when a larger building is justified. Cities visibly progress: hamlet, town, small city, city with a skyline.

**P4-3 Education and health.** Education builds slowly by age group over years (primary, high school, college, library, museum) and falls if funding is cut. Health affects life expectancy and workforce. Higher education shifts industry from heavy to high-tech and raises wealth. Show population by age.

**P4-4 Safety.** Crime depends on unemployment, education, land value, density and patrol coverage. Visible crimes with police response. Fire risk by building type and age. Fires spread, engines drive to them along real roads, late arrival means loss.

**P4-5 Environment.** Air, water and garbage. Garbage needs collection, landfill, recycling or incineration, and piles up visibly when missed. Water pollution comes from industry and hurts pumps. Trees and parks clean the air.

**P4-6 Power and water.** Coal, gas, oil, wind, solar, nuclear, waste-to-energy, each with cost, output, pollution, lifespan and failure when old or overloaded. Wind and solar vary with weather. Blackouts are visible at night, district by district.

**P4-7 Traffic.** Trips for work, shopping, school and freight. Choice between car, bus, metro, train and walking by time and cost. Morning and evening peaks. Queues at junctions. Noise and pollution from traffic. Parking demand downtown.

**P4-8 Policies.** 25 or more ordinances with monthly cost and measurable effects (smoke detectors, recycling, free clinics, congestion charge, tourism campaign and so on), plus district-only versions.

**P4-9 Mayor rating and rewards.** Approval by group and by neighbourhood. Reward buildings unlocked by achievement: mayor's house, city hall that grows with the city, stadium, university, opera house, statue, central park, airport.

---

## 7. PHASE 5: Building tools of a modern city builder

- **P5-1 Free roads:** curves, free angles, roundabouts, one-way streets, ramps, elevated and tunnel sections, highways with interchanges. Lots adapt to curved frontage. Keep grid mode as an option.
- **P5-2 Transit:** bus, tram, metro, train, ferry. Draw a line, place stops, set vehicles and ticket price. Show riders, load and profit per line. Vehicles and waiting passengers are visible.
- **P5-3 Districts:** paint, name, set policies, taxes, building style and density limits. Name labels on the map.
- **P5-4 Modular services:** add wings to schools, hospitals, police stations and plants, each adding capacity and visible geometry.
- **P5-5 Terrain tools:** raise, lower, level, smooth, slope, river, lake, forest brush. Free before founding the city, paid afterwards.
- **P5-6 Specialisations:** tourism, high-tech, trade port, education, farming and food. Each with its own buildings, chain and look.

## 8. PHASE 6: The wider world

- **P6-1 Region:** a map of at least 16 city plots of different sizes on one continuous landscape, showing each city's real skyline. Move between them.
- **P6-2 Neighbours:** connect by road, rail and power line. Trade power, water, garbage and commuters with contracts. Demand in one city affects the others.
- **P6-3 Weather and seasons:** rain with wet roads and reflections, fog, storms, snow that settles, autumn trees.
- **P6-4 Disasters:** fire, tornado, earthquake, flood, meteor. Optional, with warning, response and rebuilding.
- **P6-5 Scenarios:** 6 or more with goals and time limits, plus achievements.
- **P6-6 Mod support:** documented data folder for buildings, styles, policies and maps, with one working example mod.
- **P6-7 Windows release:** one-click export with icon, version, settings, crash log and no console window.

---

## 9. Technical rules

- `sim/` stays free of rendering and stays deterministic. Views only read state and signals.
- Move work off the main thread with `WorkerThreadPool` for mesh generation. Never stall a frame above 33 ms while building, growing or loading.
- If GDScript is too slow for a measured hot path, use a compute shader or propose a C# or C++ module in the PR with numbers. Do not switch language without approval.
- Targets at 1080p High on the owner's PC: 60 fps at 20,000 people, 45 fps at 100,000. New game loads in under 10 seconds.
- Keep the repo under 500 MB. Textures at most 2K and compressed. Ask before adding Git LFS.
- Static typing everywhere. Files under about 400 lines. Values in data files, not in code.
- Update `TASKS.md`, `docs/BACKLOG.md` and this spec when a decision changes.

## 10. Definition of done, for every task

1. Works in the real game through real buttons
2. Good feedback for success and for failure
3. Visible in the city or in a data view
4. Automated tests for the rules, playtest table for balance
5. Captures looked at, three rounds done, every rubric line 4 or higher
6. Performance numbers reported
7. Assets credited
8. PR says what is still weak

## 11. What to send back

At the Phase 1 stop, and again at the end of each later phase: the PR links in order, the final captures, rubric scores, playtest and performance tables, and an honest list of what is unfinished.
