# 03. Roads and vehicles (V3-166)

## In the game
Roads are drawn tile by tile (8 m) by `game/road_mesh_builder.gd` with `game/shaders/road_surface.gdshader`. Kinds and widths (`width_ratio` in `data/roads.json` x 8 m): `street` 4.2 m, `road` 5.8 m, `avenue` 7.2 m, six-lane `boulevard` 7.6 m, eight-lane `grand_boulevard` 7.8 m, `highway` and `expressway` 8 m. More kinds are being added by the Roads team: read the file. The player can widen roads, add bus lanes, arrows, one-way, roundabouts, lights, bridges and tunnels.

Vertex alpha names the surface in the road shader: 0.0 asphalt, 0.35 paving, 0.70 paint, 0.96 kerb or concrete, 1.0 rail ballast. The lane layout must read correctly at every width.

## Look
- **Asphalt:** aggregate grain, two darker tyre tracks and a paler crown per lane, patches, cracks, sealed joints, oil near junctions. Colours from the art guide.
- **Markings:** real widths (0.10 to 0.15 m lines), worn paint, stop lines, zebra crossings, lane arrows, bus lane red-brown with letters.
- **Edges:** kerb stone 0.15 m high with a gutter, drains, pavement slabs with joints and repairs, tree pits, bollards.
- **Highways:** central barrier, edge barriers, hard shoulder, sign gantries (our own lettering), lamp columns 10 m.
- **Junctions:** continuous surface without seams or overlapping paint; curved kerbs.
- **Bridges, flyovers, tunnels:** deck thickness, parapets, piers with caps, abutments, portals with retaining walls; follow the hills the terrain work adds.
- **Night:** lamp pools, reflective paint; **rain:** dark, glossy, puddles in gutters; **snow:** cleared tracks, slush at edges.
- **Far:** lines fade to an even tone, no shimmer.

## Vehicles (`game/vehicle_models.gd`, `vehicle.gdshader`)
Bodies: hatchback, sedan, SUV, estate, pickup, van, taxi, bus, truck, auto-rickshaw, scooter, tanker (lengths in `SPECS` and `LENGTHS`; keep them). Build each from scratch: rounded profile, wheel arches, real wheels with rims, separate glass, mirrors, bumpers, head and tail lamps, number-plate area. About 800 to 2,000 triangles close, under 100 far (`get_mesh(body, detail)`). Muted real paint mix (white, silver, grey, black, then a few colours). Buses and auto-rickshaws take the city theme. Lamps lit at night. Trains and trams: `game/transit_models.gd`.

## Also
Street furniture: `game/road_furniture.gd`, `street_style.gd` (lamps, signs, bins, benches per theme). Traffic lights: `signal_lamps.gd`. Keep the storm drains from #257.

## Screenshots
`street`, `traffic`, `suburb`, `night_street`, plus new cameras on a wide junction, a highway and a bridge.
