# 09. Transport structures (V3-177, V3-183). Do each part after its rules are on main.

## Read first
The Roads, City and Controls teams are adding these now. **Before building, read `main`:** `game/road_mesh_builder.gd`, `transit_models.gd` (`stop`, `_station`, `_metro`, `_pier`, `railway`), `transit_view.gd` (`_emit_rail_piers`, `_emit_road_station`, `_emit_sky_line`), `toll_view.gd`, `sky_train.gd`, and `data/roads.json`, `data/transit.json`. Keep positions, heights and clearances exactly as that code sets them; change only how it looks.

## Make
- **Flyovers, three-storey roads:** concrete deck with edge beam and parapet, single and portal piers with caps, joints, drains, lamps on the deck, curved ramps. Underneath: lit park, parking bays, stalls.
- **Stations:** street entrance with stairs, escalator and lift; concourse; platforms with canopy, edge line, benches, screens (our lettering); stacked stations that pass through flyovers; footbridges.
- **Rail:** sleepers, ballast or slab track, rails, overhead wires and masts, barriers when in a road's middle; high-speed viaducts and noise screens.
- **Vehicles:** metro cars, trains, high-speed train with a long nose, trams, buses with route boards, freight wagons with containers and tanks, ships and boats. Lit windows at night.
- **Toll booths:** booths with canopy, barriers and lane lights; the automatic version is a slim gantry with cameras and no barriers.
- **Streets:** cycle paths (our colour and symbol), bus shelters on footpaths, wide paving, walking streets with benches, planters and kiosks.

## Budgets and pictures
Pier or deck piece under 600 triangles per tile; station under 8,000; vehicle under 2,000 close and 100 far. Cameras: a three-storey junction, a station close, a toll plaza, day and night.
