# 43. Goose's second long list (24 December)

One chat. Do the tasks in order without stopping or asking. Each task: a new branch `goose/<task>-<name>` from the latest `main`, one new file `tests/test_goose_<name>.gd` (plus its `.uid`), nothing else. Push the branch and go straight on. **Do not open pull requests and do not merge.**

- At least 8 checks per file. Each compares a real value or shows something change. Never "it did not crash", never `true`, never a check that accepts two opposite results, never a check of your own loop counter.
- Read the code first and test what it really does. If the game looks wrong, do not weaken the check: skip that task, say what you saw, go on.
- Run the whole test suite before every push, with 900 seconds; only the two 50,000-population timing checks may fail. Give your copy's full path after `--path`. Never close Godot by name.
- At the end, list every task with its branch and result, and the faults you found.

| Task | Name | Code to test |
|---|---|---|
| V3-850 | city_events | `sim/city_events.gd` |
| V3-851 | footbridges | `sim/footbridges.gd` |
| V3-852 | foot_traffic | `sim/foot_traffic.gd` |
| V3-853 | min_heap | `sim/min_heap.gd` |
| V3-854 | mumbai_land | `sim/mumbai_land.gd` |
| V3-855 | neighbourhoods | `sim/neighbourhoods.gd` |
| V3-856 | road_reshape | `sim/road_reshape.gd` |
| V3-857 | road_widening | `sim/road_widening.gd` |
| V3-858 | traffic_compare | `sim/traffic_compare.gd` |
| V3-859 | traffic_reason | `sim/traffic_reason.gd` |
| V3-860 | zone_streets | `sim/zone_streets.gd` |
| V3-861 | slums | `sim/slums.gd` |
| V3-862 | hotels | `sim/hotels.gd` |
| V3-863 | freight | `sim/freight.gd` |
| V3-864 | goods | `sim/goods.gd` |
| V3-865 | parking | `sim/parking.gd` |
| V3-866 | mega_projects | `sim/mega_projects.gd` |
| V3-867 | specialisations | `sim/specialisations.gd` |
| V3-868 | resources | `sim/resources.gd` |
| V3-869 | map_growth | `sim/map_growth.gd` |
| V3-870 | travellers | `sim/travellers.gd` |
| V3-871 | tile_picking | `sim/tile_picking.gd` |
| V3-872 | crime | `sim/crime.gd` |
| V3-873 | demand | `sim/demand.gd` |
