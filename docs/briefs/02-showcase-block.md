# 02. The showcase block (V3-161, with V3-134)

**Why:** prove the quality in one small place, then spread it. The owner finds the game very far from Cities: Skylines II. Nothing else city-wide in art starts until this block is clearly better.

## What it contains
About **64 x 48 m (8 x 6 tiles)**: one two-lane street (`road`, 0.72 of a tile wide) with pavements; on one side three or four houses (1 x 1 and 2 x 2 tiles, 6 to 9 m high); on the other a row of shops with flats above (2 x 2, 9 to 16 m) and two mid-rise blocks (2 x 2 and 3 x 3, up to 22 m); gardens, fences, paths and drives; a small park (`park`) with paths, benches and lamps; 20 to 30 trees of at least four kinds; parked cars and people.

Ids to use (`data/buildings.json`): `res_l_t1_2x2`, `res_l_t2_2x2`, `res_m_t1_2x2`, `res_m_t3_3x3`, `com_l_t1_2x2`, `com_m_t1_2x2`. Make it one theme first (European), then check American and Indian.

## Look
- **Close:** brick with visible courses and mortar (230 x 75 mm brick), render with stains under sills, stone base course; **windows set back 0.15 m** with frames, mullions, sills, lintels, some curtains; panelled doors with steps and a canopy; gutters and downpipes; roof tiles in rows with ridge tiles, chimneys, a few vents; flat roofs with parapet, gravel, AC units and pipes; shopfronts with stall riser, glazing, goods, a signboard in our own lettering and an awning; grime where walls meet ground.
- **Normal zoom:** window rhythm, different roof shapes and colours from house to house, gardens readable, trees with light and shade inside the crown.
- **Far:** calm, muted colour; the block must not turn into one brown mass.
- **Night:** warm windows in some rooms only, shopfronts brightest, lamp pools on the pavement, porch lights.
- **Seasons:** autumn tints and fallen leaves under trees, bare crowns in winter, snow on roofs, sills and grass, wet dark asphalt in rain.
- **Variation:** at least 6 house bodies, 4 roofs, 6 wall tints, 3 shopfront designs, 3 fence kinds.

## Plugs into
- Walls and roofs: `game/buildinggen/theme_european.gd` (then `theme_american.gd`, `theme_indian.gd`), helpers in `theme_kit.gd` and `building_mesh_ops.gd`; `theme_looks.gd` chooses the shape.
- Materials: `building_facade.gdshader`. Put real tiling textures (colour, normal, roughness) in a texture array indexed by the material in vertex alpha; keep one draw call per batch. This finishes V3-134 (#225): start from that branch.
- Lots, fences, sheds, planting: `game/yard_view.gd`, `game/buildinggen/site_dressing.gd`. Per-building colour: `BuildingView.own_look`.
- Trees: `game/tree_models.gd`. Street: `game/road_mesh_builder.gd`, `street_edges.gd`, `road_furniture.gd`.
- **Stand-ins replaced:** flat tinted walls, painted-on windows, bare lawn lots, ball-shaped crowns.

## Budget for the block
Full detail: a house about 1,500 to 4,000 triangles, a mid-rise 4,000 to 9,000; mid level a quarter of that; far level under 150. The whole city must still stay within the budgets in the README.

## Steps
1. Add a camera set for the block to `tools/capture.gd` (close, 150 m, 320 m, night) and take "before" pictures. 2. Material textures and normals. 3. Window, door and roof parts as shared mesh pieces. 4. Houses, then shops, then mid-rise. 5. Yards and park. 6. Trees and street. 7. Night and seasons. 8. Compare with `../ART-REALISM.md` area by area and repeat the weakest.

## Done
The README checklist, and a row of pictures at all four cameras in the pull request.
