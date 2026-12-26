# Art guide: a realistic city (V3-130)

> **26 December (the owner): speed comes first and the style is the clean, slightly cartoonish Quaternius one, not realistic. See `docs/briefs/51-speed.md` and `53-quaternius-models.md`.**

One look for everybody who draws the world (the Graphics team and GPT). It replaces `docs/ART.md` and section 1 of `docs/LOOK.md` for the world. Screens and menus stay in `docs/LOOK.md`.

**The goal, in the owner's words:** realistic, not cartoonish; the picture quality of Cities: Skylines II with the way SimCity 4 plays; a finished game from a proper studio. The camera is free, so everything must look real **from every angle**. The game may be sold.

Sections 1 to 3 are the rules to work by. Section 4 is what was learned from other games.

> **No AI slop (the owner, 24 December, after seeing the first street pictures).** Art that looks computer-made is a failure even if it passes every check: blob trees, box cars, stick people, pictures of one material on everything, pasted-on windows, roofs that do not fit the building, flat empty ground. Shapes before textures, one object done really well before many. Before showing anything, compare it with real photos (look only, never copy) and fix what gives it away. Details: the last part of `briefs/33-gpt-first-street.md`.

## 0. First: one showcase block (V3-161, the owner, 2026-12-23)

The owner finds the game very far from Cities: Skylines II. So quality is proven on one small place before it is spread over the city.

- **What:** about 10 buildings, a street with its pavement, gardens, a small park and trees. Finish it as far as you can.
- **First step, so that you can see your work:** you have no display. Add a GitHub Action that draws the block with a software renderer (Xvfb with Mesa lavapipe, as `tools/capture.gd` is run by Claude) and saves the pictures as a download. If you cannot add or read it, say so in a `To plan:` issue; do not claim a look you have not seen.
- **Materials:** real photo-based materials with colour, depth (normal) and roughness. Flat colours and simple code-drawn shapes are not enough.
- **Models:** window frames, sills, doors, balconies, gutters, roof equipment, dirt and wear. Blender (free) may be used to make and bake them.
- **Sources:** must allow selling. Poly Haven assets are CC0 (checked on polyhaven.com/license, 2026-12-23); use normal downloads or its public API under its terms, never scrape the site. Check every other source yourself, record each in `assets/CREDITS.md`, pay for nothing.
- **Judging:** every picture is compared with section 3 by area (buildings, ground, trees, roads, light), with an honest list of what is still worse.
- High and Very high may use more detail than Medium.

## 1. Rules

### Materials and colour

Colours are sRGB base colours, before light. Real surfaces are duller and closer together than game colours: when in doubt, take saturation out and add variation.

| Surface | Base colour range | Roughness | Notes |
|---|---|---|---|
| Asphalt | `#3C3D3F` to `#55565A` | 0.85 | Lighter where worn, darker patches and repairs |
| Concrete, paving | `#8E8B84` to `#B3AFA6` | 0.80 | Joints every 1 to 3 m, stains |
| Red and brown brick | `#7A3F31` to `#A0604A` | 0.90 | Mortar lines, brick to brick tone ±10% |
| Buff, yellow brick | `#A98F66` to `#C0A87E` | 0.90 | |
| Painted render | `#B8B0A0` to `#DDD8CC` | 0.85 | Pastels only slightly tinted. Never pure white |
| Stone | `#8F877A` to `#B9B1A2` | 0.80 | |
| Clay tile roof | `#8A4632` to `#A9674A` | 0.75 | Rows visible, a few odd tiles |
| Slate, asphalt shingle | `#3E4248` to `#62656A` | 0.75 | |
| Flat roof | `#4A4947` to `#98948B` | 0.90 | Never empty: parapet, vents, units, pipes, tanks, stains |
| Metal sheet | `#7C8187` to `#A8ADB1` | 0.45, metal 0.6 | Rust at edges in industry |
| Window glass | `#1B222A` to `#3A4A58` | 0.08 to 0.2 | Dark by day, reflects the sky. Not sky blue |
| Grass | `#4F6232` to `#74874A` | 0.95 | Dry and bare patches, never one green |
| Tree leaves | `#2F4224` to `#5A7036` | 0.90 | Vary tree to tree |
| Water | `#24393F` to `#3D5A5E` | 0.05 | Reflects; darker when deep |

- **Saturated colour is only for small things:** signs, awnings, cars, clothes, containers, flowers.
- **No flat surfaces.** Every large face has at least two of: material pattern, tone variation over 2 to 10 m, dirt at the foot, streaks under sills and roof edges.
- **No neighbours alike:** vary colour, roof and window shape per building (`BuildingView.own_look` does this without extra draw calls).
- **Zone colours** (green, blue, amber) belong to the interface and the far view, not to walls and roofs seen close.

### Scale and shape

- Real metres. A tile is 8 m. A home floor is 3.0 m, an office floor 3.6 m, a shop floor 4.5 m. Doors 1.0 by 2.1 m, windows about 1.2 by 1.5 m, cars 4.5 m long.
- **Depth is what reads as real:** windows set back into the wall, sills, lintels, eaves that overhang, parapets, balconies, steps, porches. A flat painted box reads as a toy from any distance.
- All four sides are finished. Backs are plainer (pipes, meters, small windows), never blank.
- No outlines, no rounded toy shapes, no oversized props.

### Detail by distance

| Camera | What must read |
|---|---|
| Close (under 100 m) | Material pattern, window frames, doors, roof clutter, people and street furniture |
| Middle (100 to 350 m) | Windows as a rhythm, roof shapes and colours, trees, road markings |
| Far | Calm colour and shape. Fine patterns fade to their average tone, never flicker |

### Light (Graphics team, V3-131)

A warm sun well above the sky light, cool readable shade, contact shade where things meet the ground, haze only in the distance, warm windows and lamps at night. Judge materials at midday and late afternoon; do not paint light or shadow into a texture.

### Graphics settings and budgets

| Setting | Draw calls / triangles per picture | May use |
|---|---|---|
| Low | 1,000 / 700,000 | Vertex colour and simple patterns |
| Medium | 1,000 / 700,000 | Material textures, soft shadows, ambient shade |
| High | 1,600 / 1,500,000 (first guess) | Full textures, screen reflections, bounce light |
| Very high | 2,500 / 3,000,000 (first guess) | Longest shadows and detail distance, global light |

- Textures: tiling materials shared by many buildings, at most 1024 px each, with mipmaps and GPU compression, packed so one building stays one draw call. All building textures together under 256 MB of graphics memory.
- Building UVs are already in metres, and vertex colour alpha names the material (see `building_facade.gdshader`), so a texture needs no new models.

### Licences

**Free art first** (the owner, 2026-12-24): where a free CC0 texture or model looks better than what we can build, use it; do not rebuild it from scratch. **CC0 only, no purchase, no sign-up** (fonts: SIL OFL). Keep within the limits in `briefs/32-antigravity-free-art.md`. Everything must be free to sell. Make it yourself (code or your own tools) or use **CC0** (fonts: SIL OFL). Record the source of every file in `assets/CREDITS.md`. Nothing from SimCity, its mods or any other game, and no AI pictures of their buildings.

### Ray tracing

Not practical. The owner's Intel UHD chip has no ray tracing hardware, and the standard Godot 4.8 renderer does not draw with ray tracing (the path tracers found were custom builds of the engine). The higher settings use Godot's own techniques instead: global illumination (SDFGI), screen-space light bounce and reflections, and temporal smoothing. Their cost on real hardware is not measured yet.

### Reviewing a change

Before and after pictures from the running game, from two camera angles, at midday. Ask: would this pass as a photo of a model city? Is anything flat, identical, too bright or too saturated?

## 2. Light as built (V3-131)

`game/day_night.gd` sets it: a warm sun about ten times the cool sky fill at midday, thin haze, contact shade from Medium up, bounced colour and screen reflections on High, global light (SDFGI) on Very high, contrast 1.10 and saturation 0.90. Choose material colours under this light and do not make up for it in a shader or texture.

Not checked: speed of High and Very high on real hardware, and how SDFGI looks in a big city.

## 3. What is left (GPT: V3-132, V3-133, V3-102)

The biggest gaps seen in pictures of our own game:

| Area | What still looks like a toy | Aim |
|---|---|---|
| Land (132) | One even grass tone, waiting plots as a brown checkerboard, forests of same-sized balls | Patches of dry grass and soil, verges, tree groups with mixed heights and species, rough plot earth without the grid |
| Water (132) | Flat blue ponds | Sky reflection, darker depth, a muddy edge |
| Roads (133) | Clean even grey, no wear | Tyre tracks, patches, kerbs, gutters, drains, parked cars, street furniture, more people on pavements |
| Lots | Buildings stand on bare lawn | Paths, drives, fences, parking, sheds, washing, bins (`game/yard_view.gd`) |
| Buildings (134 to 136) | Flat walls, identical roofs, saturated blue shops | Section 1 |

Settings (102): the light above is switched in `DayNightController.apply_quality` and `GameSettings.apply_preset`. Add new effects there.

### Seen in the owner's Cities: Skylines II pictures

Reference only: none of those pictures or their art goes in the game or the repository. Compared with our V3-131 picture, this is what they have and we lack.

| Seen there | What to do here | Task |
|---|---|---|
| Low warm sun with long soft shadows | Mornings and evenings should show it; keep the sun warm and shadows readable. Our light test was midday only | 102 and light |
| Muted, natural colours, dark greens | Darker, greyer grass and leaves; brick, concrete, slate and weathered roofs; no pastel or saturated blue blocks | 132, 134 to 136 |
| Dense dark woods up to the city edge | Forests with closed canopy and dark conifers, thinning into street and garden trees | 132 |
| Brick and concrete blocks with varied roofs | Several roof shapes and materials in one street, rooftop plant, parapets, stairwells | 134 to 136 |
| Fenced back gardens | Fences or hedges round every house lot, with paving, sheds, washing and planting inside, so no bare lawn | 134, `yard_view.gd` |
| Worn asphalt with clear lane arrows and crossings | Darker asphalt with patches and tyre tracks, lane arrows, stop lines, zebra crossings, tree medians, curved paths | 133 |
| Haze over distant hills | Keep near ground crisp and let only the far hills fade to blue grey; hills around the map edge | 132, `map_view.gd` |
| Dark rippled water | Deep blue green water with moving ripples, sun glint and a shore edge | 132 |
| People and cars on the streets | More pedestrians at crossings and shops, parked cars at kerbs | 133 |

## 4. What makes the games we study look real

Studied from written sources; no art was copied.

- **SimCity 4** draws buildings as pictures pre-rendered from detailed 3D models, with a second render for night ([Quigley's account](https://beyondsims.com/2010/04/ocean-quigleys-project-blog-lighting-buildings-in-simcity-4/)). Terrain and vehicles are real 3D, and the camera is locked to a fixed projection ([Wikipedia](https://en.wikipedia.org/wiki/SimCity_4)). That is why it can show so much detail cheaply, and why we cannot copy the method: our camera is free.
- **Its HD mods** mostly replace the ground, water, trees, rocks and beaches with natural, detailed textures ([terrain mod list](https://www.sc4evermore.com/index.php/downloads/category/37-terrain-mods-and-tree-controllers)). Land is half of the picture.
- **Custom building makers** work in real metres, size textures to the real brick or tile, keep shine low, pick textures darker than the target, and add small things: sills, ducts, pipes, roof boxes ([tutorial](https://community.simtropolis.com/omnibus/simcity-4/bat-lot-editor-tutorials/bat-essentials-part-3-r124/)).
- **Players** add parking lots around big buildings and follow real street patterns to make cities look lived in ([thread](https://community.simtropolis.com/forums/topic/56962-how-can-i-make-my-cities-more-realistic/)).
- **SimCity (2013)** finishes the picture with colour filters, tilt-shift blur and optional bloom ([EA](https://www.ea.com/en-gb/news/simcity-image-filters-colours)).

What this means for us: real materials and depth on buildings, detailed natural land, lived-in ground between buildings, and a graded final picture.
