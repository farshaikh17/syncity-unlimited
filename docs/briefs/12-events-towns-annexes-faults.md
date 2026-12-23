# 12. City events, neighbour towns, annexes, faults (V3-156, V3-146, V3-152, V3-163)

## City events (V3-156)
`data/events.json`: `street_festival` (venues `park`, `plaza`, `large_park`, `holo_plaza`, `farmers_market`): stalls, strings of lights, a small stage, a crowd. `concert` (`opera_house`, `large_park`, `holo_plaza`, `stadium`): big stage, screens, moving beams at night, dense crowd. `big_match` (`sports_field`, `stadium`): players on the pitch, stands full, floodlights, flags of our own, people walking in. An event runs 1 to 2 months. Crowds use cheap instanced figures (under 60 triangles each) sized to the venue.

## Neighbour towns (V3-146, draft #259, `game/map_view.gd`)
From the city edge they must read as towns: mixed low roofs, a centre with a few taller buildings, streets, trees, lit windows at night, roads joining them to our map, haze with distance. No dark boxes. Under 30,000 triangles each.

## Upgrade annexes (V3-152), one tile (8 m) each, replacing `game/buildinggen/extension_models.gd`
`runway` (markings, lights; tiles must join), `terminal`, `cargo_cranes`, `cruise_berth` (with a ship), `packing_line`, `clean_room`, `production_hall`, `stand`, `stadium_roof`, `hall_wing`, `research_wing`, `gallery_wing`, `playground`, `fountain` (moving water), `housing_block`, `filter_beds`. Each matches its parent building's material and reads from 200 m. Under 2,500 triangles.

## Faults (V3-163), pictures in `../reviews/pictures-2026-12-23/`
Do each with its task: bare pale land outside the map (04), toy industry with identical chimneys and containers, waiting plots as a brown grid, plain landfill (05), plain mega towers (06), dark box balconies and floating warning icons (01; icons in `game/problem_icons.gd` should sit just above the roof, small, and fade with distance), dull title screen (11).
