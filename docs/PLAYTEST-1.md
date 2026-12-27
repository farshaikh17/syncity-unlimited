# Playtest 1: the owner's first play (27 December)

**This list comes before the older queues.** The owner played a real build and was very disappointed: freezes, confusing screens, tools that seem missing, a look far behind a 20-year-old city builder.

**Proof rule for every item:** a green test is not enough. Never open the game on the owner's laptop (Godot only with `--headless` there). Proof is a picture from GitHub's picture run (`screenshots.yml`; started by hand for branches other than `gpt/`), looked at by Claude; where a column below says clip, or a fixed view cannot show it, write "not seen" and the owner checks it in the latest build. ChatGPT may take pictures on its own online machine. Fix in the order below, one pull request per item or small cluster, titled `[PT1-1.1][AI] ...`.

**The target look is Style B** (approved pictures; `docs/STYLE-B.md` when written): dark see-through bars with labels, amber for the selected tool. City Hall and graphs open at the left or right side, never the centre; graphs are large and wide; settings stay in the centre. City Hall tax: pick an income group from a drop-down and set its own rate. Build cards show the real building's picture, and the coverage area shows on the map.

**Testing:** use the sample cities made by `tools/sample_city.gd` (8 map types), not every map. Every new feature is added to one main test city, and its proof picture is taken there.

SimCity 4 may be studied for how it plays, and we may match that. We never copy its code, files or art.

Code notes marked "look at" are starting points from a quick read. The causes are not measured.

## 1. Broken feel
| Id | Seen | Good looks like | Prove it |
|---|---|---|---|
| 1.1 | The game freezes for seconds on any settings click (graphics, full screen, reduce motion, menu colours, music slider) and on closing City Hall | No visible freeze. Only what changed is re-applied. Look at `_apply_settings` in `scripts/main.gd`: every click re-applies everything | Clip of each click, and the longest frame time for each, before and after |
| 1.2 | Paused, but cars, rain and windmills keep moving; rain does not speed up at 3x | Pause stops them; they follow game speed. Look at `_process` in `game/car_sampler.gd`, `weather_view.gd`, `utility_view.gd`, which move on frame time | Clip: pause, then 3x |
| 1.3 | Edge scrolling does not work | Mouse at the screen edge moves the camera, on by default. It is off by default (`edge_pan` in `sim/game_settings.gd`, `data/tuning.json`); also check it works once on, windowed and full screen | Clip in both |
| 1.4 | Cheat menu text turns white on hover and cannot be read | Readable in light and dark. Look at the hover colours in `ui/ui_theme.gd` and `ui/cheat_panel.gd` | Screenshots hovering |
| 1.5 | Closing the game asks nothing | "Quit? Save first?" on close and on quit | Screenshot |
| 1.6 | A finished adviser task stays in the list, and the count still says 11 | Finished tips leave the list and the count drops | Before and after |
| 1.7 | Zoomed far out: blob-like blocks beyond the map and a big slash in the water | A clean edge and unbroken water at every zoom | Screenshots at full zoom out on several maps |

## 2. Building things
| Id | Seen | Good looks like | Prove it |
|---|---|---|---|
| 2.1 | Adviser "pick the police station" opens a tray without selecting it; no preview | It selects the police station and a see-through copy of the building follows the mouse (every placeable building) | Clip from the tip to the placed building |
| 2.2 | The build pop-up is bad | A clean card: name, cost, upkeep, what it does | Screenshot |
| 2.3 | Buildings appear at once | A short building stage with animation; pause and speed apply; the "finish all building" cheat then means something | Clip |
| 2.4 | The coal mine would not build | It builds, or a plain message says why (it needs a coal deposit) and shows where the deposits are | Clip of both |
| 2.5 | Bend options do not bend the road; diagonals are ugly (curves look great: keep them) | Every road option does what it says; clean diagonals | Clips |
| 2.6 | Bridge and tunnel are a separate choice | Made automatically while drawing over water or through a hill | Clip |
| 2.7 | The roundabout is huge | A small one-way roundabout like Cities: Skylines. Look at `ROUNDABOUT_RADII` in `sim/road_builder.gd` and the default radius 3 in `sim/command_bus.gd` | Screenshot with a car going round |
| 2.8 | Upgrades (windmill battery) change nothing you can see | Upgrades add visible parts to the building, like SimCity 2013 | Before and after |
| 2.9 | Traffic lights and stop signs feel weak; undo is weak | Visible, clearly working lights and signs; undo takes back the last action, whole | Clips |

## 3. Finding things
A new city hides locked tools (`sim/beginner.gd`), so the owner thought highways, medium density, metro and most services do not exist. Medium density homes are labelled "Apartments".
| Id | Seen | Good looks like | Prove it |
|---|---|---|---|
| 3.1 | Tools seem missing (highways, metro, police, fire, clinic, school types, power, water, sewage) | Every tool shows, locked ones greyed with the reason. Where a kind really has only one building, list it for item 5.2 | Screenshot of every tray in a new city |
| 3.2 | Zoning is confusing and looks cheap; no medium density found | Homes, shops and industry each in plain low, medium and high density; simple picker | Screenshots |
| 3.3 | Farm estate, factories and workshops read as free | Say what it costs and what "free" means (zoning costs nothing, the buildings grow by themselves), or charge | Screenshot |
| 3.4 | Landmarks: rewards, special and future are empty | Show what will arrive and how to unlock it | Screenshot |

## 4. Simpler screens
| Id | Seen | Good looks like | Prove it |
|---|---|---|---|
| 4.1 | Plan mode is buggy and confusing (bus stop in plan mode) | Hide its button until it is redone | Screenshot |
| 4.2 | Adviser texts too long, no faces | Two short lines, a portrait or animation | Screenshots |
| 4.3 | Transport is only bus stops and lines, unclear | No route drawing anywhere. Buses run by themselves once stops are placed, as in SimCity 4. Trams, trains and metro run wherever track and stations are built, and share one connected rail network | Clip |
| 4.4 | Graphs look cheap; World and new-district screen confusing; City Hall plain | Style B: City Hall and graphs at a side, graphs large and wide, tax by income group from a drop-down | Screenshots |
| 4.5 | UI in general looks bad; the owner likes neither light nor dark yet | Finish V3-880, then show both again | Screenshots |

## 5. Look
| Id | What | Who |
|---|---|---|
| 5.1 | The owner's own models in the game, looking like the originals (`docs/HANDOFF.md` section 7) | Second Claude |
| 5.2 | Many more buildings for services, power, water and sewage | Gemini Blender 2 |
| 5.3 | The maps look bad | Second Claude |
| 5.4 | Paths and footpaths look poor | Second Claude |
| 5.5 | Before the final playthrough: advisers with a 3D, animated look instead of flat portraits that look AI-made | Gemini Blender 3 (pictures); ChatGPT (screens) |

## 6. Testing
| Id | What | Good looks like | Prove it |
|---|---|---|---|
| 6.1 | One main test city | Holds every kind of building, road and transport; built by the sample city tool, so every new feature can be added to it | Screenshots |

**Keep:** clicking buildings and cars is quick, road information reads well, curved roads look great, likes and dislikes are good, small traders can be switched on and off.

## Who does what
A job keeps its owner until it is finished or the owner of the project moves it. Full table: [BOARD.md](BOARD.md).

| Items | Owner |
|---|---|
| 1.1 to 1.7, 2.2, 2.8, 4.1, 4.2, 4.4, 4.5 | ChatGPT |
| 2.1, 2.3 | OpenCode Build 1 |
| 2.4, undo in 2.9 | no owner yet |
| 2.5, 2.7, lights and signs in 2.9 | Gemini hourly F |
| 2.6, 4.3 | Second Claude |
| 3.1 to 3.4 | Gemini Code 1 Tools |
| 6.1 | Gemini hourly G |
