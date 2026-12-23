# Art guide: a realistic city (V3-130)

One look for everybody who draws the world (the Graphics team and GPT). It replaces `docs/ART.md` and section 1 of `docs/LOOK.md` for the world. Screens and menus stay in `docs/LOOK.md`.

**The goal, in the owner's words:** realistic, not cartoonish; SimCity 4 or better; a finished game from a proper studio. The camera is free, so everything must look real **from every angle**. The game may be sold.

Part 1 (materials, colour, scale, budgets) is the rule to work by now. Part 3 (the gap list with pictures) follows in a later pull request.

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

Everything must be free to sell. Make it yourself (code or your own tools) or use **CC0** (fonts: SIL OFL). Record the source of every file in `assets/CREDITS.md`. Nothing from SimCity, its mods or any other game, and no AI pictures of their buildings.

### Ray tracing

Not practical. The owner's Intel UHD chip has no ray tracing hardware, and the standard Godot 4.8 renderer does not draw with ray tracing (the path tracers found were custom builds of the engine). The higher settings use Godot's own techniques instead: global illumination (SDFGI), screen-space light bounce and reflections, and temporal smoothing. Their cost on real hardware is not measured yet.

### Reviewing a change

Before and after pictures from the running game, from two camera angles, at midday. Ask: would this pass as a photo of a model city? Is anything flat, identical, too bright or too saturated?

## 2. What makes the games we study look real

Studied from written sources; no art was copied.

- **SimCity 4** draws buildings as pictures pre-rendered from detailed 3D models, with a second render for night ([Quigley's account](https://beyondsims.com/2010/04/ocean-quigleys-project-blog-lighting-buildings-in-simcity-4/)). Terrain and vehicles are real 3D, and the camera is locked to a fixed projection ([Wikipedia](https://en.wikipedia.org/wiki/SimCity_4)). That is why it can show so much detail cheaply, and why we cannot copy the method: our camera is free.
- **Its HD mods** mostly replace the ground, water, trees, rocks and beaches with natural, detailed textures ([terrain mod list](https://www.sc4evermore.com/index.php/downloads/category/37-terrain-mods-and-tree-controllers)). Land is half of the picture.
- **Custom building makers** work in real metres, size textures to the real brick or tile, keep shine low, pick textures darker than the target, and add small things: sills, ducts, pipes, roof boxes ([tutorial](https://community.simtropolis.com/omnibus/simcity-4/bat-lot-editor-tutorials/bat-essentials-part-3-r124/)).
- **Players** add parking lots around big buildings and follow real street patterns to make cities look lived in ([thread](https://community.simtropolis.com/forums/topic/56962-how-can-i-make-my-cities-more-realistic/)).
- **SimCity (2013)** finishes the picture with colour filters, tilt-shift blur and optional bloom ([EA](https://www.ea.com/en-gb/news/simcity-image-filters-colours)).

What this means for us: real materials and depth on buildings, detailed natural land, lived-in ground between buildings, and a graded final picture.
