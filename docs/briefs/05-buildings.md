# 05. Buildings of every density (V3-135, V3-136, V3-147). Start after the showcase block is good.

## In the game
Zones grow buildings by density (`data/buildings.json`: footprint in tiles, height, id). Upgrading changes the model.

| Zone and density | Tiles | Height now | What it must read as |
|---|---|---|---|
| Homes, low | 1x1, 2x2 | 5.5 to 8.5 m | Detached and semi-detached houses with gardens |
| Homes, medium | 1x1 to 3x3 | 9.5 to 22 m | Terraces, walk-ups, courtyard blocks |
| Homes, high | 2x2 to 4x4 | 28 to 76 m | Towers and slabs with balconies, lobbies, roof plant |
| Shops, low | 1x1, 2x2 | 6 to 9.5 m | Corner shops, cafes, small strips |
| Shops and offices, medium | 2x2, 3x3 | 14 to 30 m | Department stores, mid-rise offices |
| Offices, high | 2x2 to 4x4 | 46 to 88 m | Downtown towers: stone, stepped 1930s, glass |
| Industry, low to high | 2x2 to 4x4 | 4 to 24 m | Workshops, sheds with loading docks, plants with pipes, tanks, yards |

Ordinary towers reach about 100 m; the Crown Tower 150 m; mega towers 410 m. Keep that order: nothing ordinary rivals a mega tower.

## Do
- Use the showcase block's parts and materials everywhere. At least 6 bodies per zone and density for each theme, mirrored and recoloured (`BuildingView.own_look`).
- Styles: European (`theme_european.gd`), American (`theme_american.gd`), Indian (`theme_indian.gd`: painted render, balconies with grilles, water tanks, laundry, bazaar shops), glass, future. Continent styles come in their own brief.
- A skyline: towers differ in crown, setbacks, material and height; no repeated copies side by side.
- Ground floors that meet the street: entrances, shopfronts, ramps, parking.
- **Industry (V3-147):** vary chimneys, roofs (saw-tooth, barrel, flat with plant), cranes, silos, pipe racks, stacks of goods in irregular heaps; containers with ribs, doors, rust; landfill as irregular mounds with vehicles; never one repeated row.
- Abandoned and building-site states still readable (`abandoned_mode`, scaffolding).
- Homeless camps and slums keep their meaning: `slum_models.gd`.

## Screenshots
`downtown`, `industry`, `suburb`, `night_overview`.
