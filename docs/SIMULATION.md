# Simulation spec (v1)

Our own model. Numbers are starting values to tune in playtests. All simulation code lives in `sim/` and must NOT depend on rendering nodes, so it runs headless in tests.

## 1. Time
- Fixed simulation tick: 1 tick = 1 in-game day. 30 ticks = 1 month.
- At 1x speed, 1 tick = 0.5 s real time; 2x = 0.25 s; 4x = 0.125 s.
- Monthly systems (budget, demand recompute, growth pass) run on tick % 30 == 0.
- Deterministic: all randomness from one seeded RNG (`RandomNumberGenerator` with fixed seed stored in the save). Same seed + same inputs = same state hash.

## 2. Data layers (2D arrays, one value per tile, stored as PackedFloat32Array / PackedByteArray)
| Layer | Range | Updated |
|---|---|---|
| zone | enum | on player action |
| land_value | 0..255 | monthly |
| pollution_air | 0..255 | monthly |
| pollution_water | 0..255 | monthly (v1.1) |
| crime | 0..255 | monthly |
| traffic | 0..255 per road tile | weekly |
| power | bool | on network change |
| water | bool | on network change |
| coverage_police/fire/health/education | 0..255 | on service change |
| desirability_R/C/I | 0..255 | monthly |

Spreading values (pollution, land value effects) use a blur/diffusion pass over a lower-resolution grid (every 4x4 tiles = 1 cell) for speed.

## 3. Demand (RCI)
Population P_R (residents), jobs J_C, J_I.
Workers P_workers = P_R * workers_per_resident (0.5): children, retirees and others do not work. This must stay below the job ratios below (0.25 + 0.30 = 0.55 jobs per resident), or a growing city can never employ everyone and houses are abandoned however well it is run.
- Residential demand = (J_C + J_I) * 1.1 - P_workers + base_growth(=200, fading to 0 at `residential_base_growth_until` = 2000 people), scaled by tax and city attractiveness.
- Commercial demand = P_R * 0.25 - J_C (shops need customers).
- Industrial demand = P_R * 0.30 - J_I + export_demand(=150, grows with highway connection to map edge).
- Each demand is split by wealth tier in proportion to the population of each tier, then multiplied by tax factor: f(t) = clamp(1.4 - t/10, 0.2, 1.4) where t = tax %.
- Shown as bars clamped to -1..+1 after dividing by (P_R + 1000).
- People and companies stay away or leave when taxes are high, and homes also when the mayor is hated (`sim/moving_out.gd`, `moving_out` in tuning). Tax points above 10% each cost 3.5% of the buildings that pay them; a rating below 30 costs up to 20% of the homes; together at most half. They leave over about a year and return when it gets better. Taxes below 9% raise the growth limits by 2% per point.
- Workers who find no job within reach although jobs are free (`stranded_workers`) lower the wish for homes. New people come again once roads or public transport bring those jobs closer.

## 4. Desirability per tile (0..255)
desirability_R = land_value*0.5 + coverage_avg*0.25 + parks*0.15 - pollution_air*0.6 - crime*0.3 - traffic_noise*0.2
desirability_C = land_value*0.4 + traffic(customer flow, capped)*0.3 + coverage_avg*0.1 - crime*0.3
desirability_I = 128 + road_access_to_highway*0.4 - land_value*0.2 (industry likes cheap land)
Thresholds: low density 40, medium 90, high 140; wealth mid +30, high +70.

## 5. Land value
Base 64 + water view bonus (+40 within 4 tiles of water) + park bonus (+30 radius 6) + service coverage (+20) - pollution*0.5 - crime*0.3. Smoothed with diffusion.

## 6. Pollution
Sources emit per month: dirty industry 60, manufacturing 30, power plants (coal 120, gas 50, solar/wind 0), traffic 1 per vehicle-trip through tile. Diffuses 1 cell per month, decays 10 % per month. Trees/parks absorb 15 in radius 3.

## 7. Crime
crime = base(20) + density*0.3 + (255 - land_value)*0.2 - police_coverage*0.8, clamped.

## 8. Traffic and commute (MVP)
- Road graph: nodes at intersections, edges with length, speed limit and capacity (street 400, road 800, avenue 1600 trips/day).
- Each residential building sends its workers to jobs: pick nearest jobs by travel time using A* (or Dijkstra from each zone cluster, cached) on the road graph.
- Travel time on an edge = length/speed * (1 + 0.15*(volume/capacity)^4) (standard BPR congestion curve).
- If no job within 60 minutes commute, those workers are unemployed; >50 % unemployed for 3 months = abandonment.
- Visual cars are a sample (1 car per 20 trips) spawned along computed paths; they do NOT drive the simulation in MVP.
- v1.1: transit lines added as graph edges with wait time + ride time; Sims choose cheapest mode.

## 9. Utilities
Power and water are flood-fill connectivity on their networks (roads carry both, plus power lines/pipes for gaps without a road, and buildings adjacent to each other conduct). A plant must be within 3 tiles of a road, or touch a line/pipe or a connected building, to supply anyone. Each plant has capacity; if demand > capacity, buildings farthest from plants (by graph distance) lose service first.

## 10. Services coverage
Dijkstra from each service building over the road graph, max distance = radius. Coverage value falls linearly with distance. Capacity limit: if served population > capacity, coverage scaled by capacity/served.

## 11. Budget
Monthly. Tax income per building = residents_or_jobs * tier_rate * tax %, with tier_rate 8 / 17 / 30 for wealth tiers 1 to 3 (`economy.tier_rates`). Road upkeep per tile: street 1, road 2, avenue 4. After 12 bad months the state asks the mayor to resign (`bankruptcy_enabled` turns it off). A month is bad below -$100,000, or when all 4 loans are running, the city loses money or has none, and it owns less than it still owes. A good month makes up for two bad ones. Each running loan makes the next one 15 points dearer.
- City staff: `economy.staff_per_person` a month for every person over `economy.staff_from_people`, so money stays useful in a large city. Above `economy.big_city_from_people` every person costs `economy.big_city_staff_per_person` more, so money stays useful in a big city.

## 12. Growth pass (monthly)
- Big cities: between 8,000 and 60,000 people (`crowding_population`) the extra desirability that medium and high density ask for falls to 35% (`crowded_share`), so an ordinary street in a metropolis gets flats and towers. The demand bars count about 4 people in 100 above 20,000 instead of 20, so they don't sink to nothing.
- The game says why growth stops: no power or water, laboratories that want clean air (`growth_waits`), no empty plots (`demand.empty_plots`), or a limit (`held_back`).
- Nothing is built that the power could not carry in the worst weather (`utilities.growth_room`), and medium and high density also wait for water. `growth_waits` says what is missing, and the notice tells the player.
A new zone drawn beside a road gets its own streets when its land is deeper than the plots along that road reach: one street for every two rows of plots, with a cross street every 16 tiles. They cost the normal street price, and Shift leaves them out.

For up to N=200 random eligible lots per month: check conditions (section 5 of GDD), choose a building definition from data that fits lot size, zone, density, tier; replace or spawn. Evaluate abandonment for existing buildings.
- A new building needs its desirability threshold; an existing one only empties when it falls `keep_margin` (25) below it, so homes don't fill and empty in waves.
- Up to `normal_unemployment` (8 %) of workers without a job is normal. The number of homes emptied for lack of work never exceeds the people actually out of work, and recoveries never exceed the free jobs.
- Buildings abandoned for `redevelop_months` (6) make room for a new one. An upgrade never holds fewer people than before.

### Day slices
`SimWorld.advance_part()` runs a quarter of a heavy day; the game calls it once or more per frame so month-end work never freezes the picture. `tick()` runs whole days with exactly the same result. Commands and saves first finish the current day.
- A plot whose building burned down or was removed is settled land: `desirability.rebuild_bonus` is added when deciding if someone builds there again.
- Zoned land behind the plots (up to 4 tiles) is the yard of the plot in front (`LotSubdivider.tile_to_yard`, worked out from the plots, never saved). A larger building may grow into yards and may cut a neighbouring plot; what is left of that plot is divided again.
- Streets inside a drawn zone leave blocks 4, 6 or 8 tiles deep for low, medium and high density. A zone no road reaches waits (`WideWorld.waiting_zones`) and gets its streets when a road touches it.

## 13. Save format
v2 (every city has its own save plus an automatic copy, `<name>.auto.city`, written every three minutes of play, also while paused): magic `SYNCITY2`, a small header (name, population, funds, month, time) that the load list reads on its own, then the ZSTD-compressed `var_to_bytes` of the whole state, including work in progress, so a save from any day continues exactly like the original. Written to a temporary file first and then swapped in. v1 JSON files still go through the same loader. Cities are in `user://saves/<name>.city`, the automatic save in `user://saves/autosave.city` (`sim/save_files.gd`).

## Supply chain (V3-42)

Raw stocks (coal, oil, ore, gas) feed three processing plants, run in tier order each month in `ResourceSystem.settle_month`: Steel Mill (1 coal + 1 ore -> 1 steel, 60 a month), Plastics Plant (3 oil + 1 gas -> 4 plastics, 40 a month), then Electronics Factory (1 steel + 2 plastics -> 2 electronics, 30 a month). A plant never buys inputs; with an empty stock it idles. Recipes live in `data/utilities.json` (`recipe`, `tier`). Goods can be sold like any stock. The Fusion Plant, Holo Plaza, Skyspire Tower and each Skyspire section list `materials`; a build uses them from stock and buys the missing part at 1.5 times market price on top of the cost (`take_materials`, `materials_bill`), so a chain makes them cheaper but never blocks play.

### Supply chain over ten years (tools/chain_balance.gd, played city, rich land)
One coal mine, one ore mine, three oil wells and the three plants, run for ten years: steel 50 a month (the ore mine is the limit), plastics 132, electronics 60. Running cost of the chain $1,720 a month. The city's money kept rising ($853k over the run in a played 25,000-person city), so the chain does not drain it.
What it showed: stocks reach the 4,000 store limit after 5 to 6 years, and the plants then stop, because finished goods are not sold unless the player sets them to sell (default "off"). A fusion plant takes about 2.4 months of output, a Skyspire section 3, a Holo Plaza 0.6, so materials are never the bottleneck once the chain runs. Deposits are finite: with thin land the mines run dry in about three years and the chain stops with them. Not yet checked: what the chain earns when selling to neighbours.

## Special buildings (landmarks with a job)
Each is a `data/services.json` entry; its effects are keys summed over the built landmarks with `services.sum_bonus(key)`:
`attraction` (tourist points, read by the visitor system), `landmark_jobs` (extra jobs: open at the nearest road for commuters, and counted in the homes wish), `demand_c` and `limit_shops` (wish and room for shops and hotels). Every visitor asks for 0.8 shop and hotel jobs, so one Sun Pyramid lifts the shops bar of a 6,000-people town from about 0.2 to 0.65.
Crown Tower: 2,400 jobs. Sun Pyramid: 160 tourist points, shop and hotel wish +0.10, room for 1,200 more shops. One of each per city.
Undo gives back the goods a build took from the stock as well as the money. Models: `game/buildinggen/wonder_landmarks.gd` (about 1,000 and 1,500 triangles). Picture tool: `tools/shot_wonders.gd`.
Also: Iron Spire (lattice tower, 45 tourist points, 150 jobs, 2x2) and Marble Dome (white domed hall, 60 tourist points, room for homes and shops, 4x4).

### Resource towns (V3-43, `TOWN=coal|oil|trade tools/playtest.gd`, 20 years)
Played with the same careful mayor as the ordinary town, from an empty 256x256 map, with a rich map for coal or oil. After 20 years: ordinary 52,000 people and $3.1M, coal 51,500 and $3.8M, oil 44,000 and $4.1M, trade 51,000 and $2.3M.
- Coal: 8 mines made 480 coal a month and earned about $2,900 net, a small part of the city's $25,000 to $45,000 a month. The mines dug out their ground between years 15 and 19, then the income stopped (the game says so).
- Oil: 8 wells, about $5,000 a month at best, plus gas for the gas plant. Same pattern.
- Trade: the trade track reached level 3 and paid $14,000 a month by year 20, more than any mine. This town had the weakest money for 10 years, because the mayor kept zoning homes while the wish for shops sat above 1,000.
- Bug found: how much a city could sell a month (`ship_limit`) was 150 plus 250 per road out, and every kind shared it. 17 coal mines made 1,020 a month and 2,470 piled up unsold. Now 200 plus 500 per road out; 23 mines sell everything and earn $7,900 a month.
- Not changed: prices and the size of deposits. A mine pays for itself in about a year, so a coal town grows by building more mines; one mine on a $3,000 site is worth about $270 a month.

## Disasters: damage and money
Tornadoes, earthquakes and meteors break plain road tiles, and all but fires break plants and public buildings (floods only what stands in the water). Broken plants stand still. Repair crews (`sim/repairs.gd`) put everything back within about a month: a road at its price, a building at `disasters.repair_share` of its price. Clearing up costs the city `cleanup_share` of the lost value, at most `cleanup_max_months` months of taxes; the country pays `relief_share` of that bill and whatever the city can't pay. So help is never more than the bill.

## Trade between your own cities
Every player plot in the region keeps `imports`: from whom it buys power and water, own cities first, then towns. `RegionMap.free_supply` is what a plot can still sell after all buyers, counted from its own plants only. The seller loses that supply (`wide.region_exports`) and earns the buying price every month. Only the city being played has a running clock, so the other side's money waits in `owed` and is settled when that city is opened. Where the region ends nobody lives, so nothing is sold there.

## Weather and the unlimited cheats
Utilities with `"weather": "sun"` or `"wind"` in `data/utilities.json` make 0.8 to 1.1 (sun) or 0.8 to 1.3 (wind) of their number, about the full number over the years, and exactly it when weather is off. Each Battery Hall halves what bad weather takes away. The unlimited power and water cheats supply every tile, with no plant, line or pipe.

## City options
`sim/city_options.gd` holds the switches of a city (saved, old saves get the defaults). Both option pages (New City, and City Options in the menu) are built by `ui/option_rows.gd` from `CityOptions.DEFAULTS`; `read` and `set_value` know which system holds each switch. Growth: each month 12% (slow), 40% (normal) or all (fast) of the plots get a chance, up to a fixed number (`share_by_speed` in tuning), so a new street fills over some months. Buildings in `CityOptions.FUTURE_KEYS` open at their milestone, from the start, or never. Coal, oil and ore can be told never to run out; farmland never does. Small streets in new zones can stay off, and a zone that was waiting for a road waits until they are on again.

## Computer towns, on or off
`RegionMap.set_computer_towns(false)` turns every town into empty land (its people are kept in `town_pop` and come back later). A side with no city of the player's own then counts as not connected (`wide.empty_sides`), so there are no deals, shoppers or commuters that way. A road over the map edge (`roads_out`) still reaches the wider world, which buys goods and sends newcomers and tourists. The switch belongs to the region, so it holds for all cities in it.

## Upgrades for farms, mines and wells
They use the same extensions as other public buildings (`data/extensions.json`). `capacity` is what is dug up a month, `reach` widens the land it is taken from, and `saving` (Deep Drill) takes less out of the ground for the same amount.
