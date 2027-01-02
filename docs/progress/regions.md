# More regions (job 12 of docs/SAKSHI-BUILD-LIST.md)

Branch: `claude/regions-chooser` (from claude/final). Never merged into main.

## Drive files
All eight landscapes of Syncity queue / Results 2 (W2-01..W2-08) were reachable. Used: the height files (`*.bin`, SCMP format), the data files
(`*.json`: routes, landmarks, sources, licences) and the CONNECT notes. Not used as written: the loaders and tests in Drive (code that was never run);
`sim/real_region.gd` and `tests/test_region_real.gd` are new, built on the same file format.

## Design
- `sim/real_region.gd` loads one landscape (height, routes, landmarks, sources); the region (1792 x 1792 tiles) is a square window on the data.
- `sim/region_natural.gd` gets a real-data mode (`_init_real`): height, water, trees and routes come from the data; city lands are put on dry, fairly
  flat ground that no highway or railway crosses; the ground inside a land is calmed (relief x 0.3) so it can be built on.
  The region map, the city on a plot, trade and map growth all read RegionNatural, so they work unchanged and the ground is the same place.
- `sim/region_catalog.gd`: the list of regions with reserved seeds 15010002..15010008 (Mumbai, mountain valley, island chain, desert river, northern lakes,
  tropical delta, high plateau), their sentence, difficulty, climate and planting. The old Mumbai (seed 15010001) and all random regions are untouched.
- Main menu: "Choose region" page (`MainMenu._build_regions_page`): picture, name, sentence, difficulty, "Start here" / "Open region", and "Your saved regions".
  Pictures are `assets/regions/*.png`, made by `tools/regions/make_pictures.py` from the height data.

## Status
- done and tested: RealRegion; RegionNatural real mode; catalogue of 7 regions; chooser page with pictures; per-region ground colour, climate, planting;
  plots named after real landmarks; same ground on map and inside a city (tests check 81/81 corners per region); trade/links (4+ lands reach road and rail
  in every region); save/load keeps region; old Mumbai (15010001) and old saves untouched; credits (Copernicus, OpenStreetMap ODbL) in the game's credits.
- tests: test_region_real, test_region_real_play, test_region_chooser, test_region_menu, test_region_world, test_region_trade, test_region_play, test_region_nine, test_region_natural pass.
- the three hand-made regions are in the chooser as "Hand-made regions": six ready-planned cities each (roads and zones laid on flat land), opened as stand-alone cities.
- sample cities are not placed on the real regions (their own ground would not match the region); random regions keep them.
- not measured: loading time against docs/SPEED.md on a real laptop; pictures of the chooser inside the full game (tools/region_pictures.gd written, needs a full import).
- next: merge only after docs/progress/join.md shows Safar's Windows version is built, or from 3 January.
