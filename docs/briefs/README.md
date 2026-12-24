> **GPT and Antigravity are working again** (the owner, 2026-12-24 IST). **Claude threads do not build**: they plan, coordinate, review and merge. Free CC0 art may be used (brief 32).

# Visual briefs

**Since 24 December these are Antigravity's, not GPT's. GPT does technical work only.**

One brief per task. **Read this page first, then the brief.** The art rules (colours, scale, materials, licences) are in `../ART-REALISM.md`; screens follow `../LOOK.md`. The owner's bar: realistic, aiming at Cities: Skylines II, "a finished game from a proper studio". Ask for a lot of yourself; when a result still looks like a toy, it is not done.

| Brief | Tasks | Order |
|---|---|---|
| [01 Floating panels](01-floating-panels.md) | V3-165 | 1 |
| [02 Showcase block](02-showcase-block.md) | V3-161, V3-134 | 2 |
| [03 Roads and vehicles](03-roads-and-vehicles.md) | V3-166 | 3 |
| [04 Land, trees and water](04-land-trees-water.md) | V3-167 | 4 |
| [05 Buildings of every density](05-buildings.md) | V3-135, V3-136, V3-147 | 5 |
| [06 Mega towers](06-mega-towers.md) | V3-409 | 6 |
| [07 Wonders and landmarks](07-wonders-and-landmarks.md) | V3-168 | 7 |
| [08 Continent styles](08-continent-styles.md) | V3-155 | 8 |
| [11 Screens](11-screens.md) | V3-138, 139, 149, 157 | 9 |
| [12 Events, towns, annexes, faults](12-events-towns-annexes-faults.md) | V3-152, 156, 146, 163 | 10 |
| [09 Transport structures](09-transport-structures.md) | V3-177, 183 | as each part merges |
| [10 Services, people, goods](10-services-people-goods.md) | V3-183, 136 | as each part merges |
| [13 Icons](13-icons.md) | V3-178 | last |
| [16 Sewage](16-antigravity-sewage.md) | V3-602 | Antigravity |
| [17 Rubbish](17-antigravity-rubbish.md) | V3-603 | Antigravity |
| [18 Map views](18-antigravity-map-views.md) | V3-604 | Antigravity |
| [19 Fuel refinery](19-antigravity-refinery.md) | V3-605 | Antigravity |
| [20 Noise](20-antigravity-noise.md) | V3-606 | Antigravity |
| [14 Cars on slip ramps](14-antigravity-slip-ramp-cars.md) | V3-600 | Antigravity |
| [15 Fast days in big cities](15-antigravity-route-speed.md) | V3-601 | Antigravity |

Briefs 06, 07 and 12 (V3-409, V3-168, V3-152) are Antigravity's. Antigravity follows section 9 of `../WORKING-TOGETHER.md`, with branch `ag/...` in place of `gpt/...`.
| 21 to 31 (the owner's ideas) | V3-700 to V3-711 | Antigravity, after its earlier queue |
| [32 Download the free art](32-antigravity-free-art.md) | V3-720 | Antigravity, first |
| [33 First street with free art](33-gpt-first-street.md) | V3-721 | Antigravity |
| [34 Goose's tasks](34-goose-tasks.md) | V3-607, V3-730 to V3-733 | Goose, one at a time |

## Facts that hold for every task
- **Free art (2026-12-24):** where a brief says "from scratch", use CC0 art first where it looks better (briefs 32 and 33).
- **Scale:** 1 unit = 1 metre. A grid square (tile) is **8 m**. Home floor 3.0 m, office floor 3.6 m, shop floor 4.5 m, door 1.0 x 2.1 m, window about 1.2 x 1.5 m, car 4.5 m.
- **Buildings are code-made meshes** (`game/buildinggen/`), batched with multimeshes by `game/building_view.gd`, with three distance levels (full to 340 m by default, then mid, then far) and no drawing past 1,600 m. A few models are `.glb` files in `assets/models/` (`model_path` in `data/buildings.json`).
- **One material for building walls,** `game/shaders/building_facade.gdshader`. It reads vertex colour as the tint and **vertex alpha as the material:** 0.00 render, 0.18 brick, 0.35 stone or concrete, 0.50 roof, 0.65 glass, 0.80 greenery, 0.92 trim, door, wood, metal, 1.00 lit sign. `UV` is in metres (x along the wall, y above ground), `UV2.x` the style class (0.0 home, 0.45 shop or flats, 0.85 office, 1.0 industry), `UV2.y` a per-building seed. Keep this, so textures need no new draw calls.
- **Night, weather, seasons** reach shaders as `night_factor`, `late_night`, `weather_wet`, `weather_snow`, `season_dry`, `season_autumn`, `season_bare`. Every new surface must answer to them where it makes sense: warm windows at night (not all of them), wet shine in rain, snow on flat tops, autumn leaves.
- **Budgets** per picture: Low and Medium 1,000 draw calls and 700,000 triangles (`tools/draw_budget.gd`); High 1,600 and 1.5 million; Very high 2,500 and 3 million. Textures at most 1024 px, mipmapped and GPU-compressed; all building textures together under 256 MB.
- **Free assets only:** your own, or CC0 (fonts SIL OFL), recorded in `assets/CREDITS.md` (a test fails otherwise). Poly Haven is CC0; download normally, never scrape. Nothing from another game, no AI pictures of their art, nothing paid.

## Every pull request
1. Branch `gpt/V3-xxx-short-name`, title `V3-xxx: ...`, small enough to review.
2. Before and after pictures. The **Screenshots** check runs on `gpt/` pull requests (download `screenshots`); add a camera to the `shots` list in `tools/capture.gd` and to `SHOTS` in `.github/workflows/screenshots.yml` when nothing shows your work. **If you cannot view the pictures, say so in a `To plan:` issue.**
3. State triangles and draw calls before and after.
4. Change no rules in `sim/` or numbers in `data/` that affect play.
5. Tests pass; add one for what a test can check (mesh exists, triangle cap, textures credited).

## "Done" means all of these
- [ ] Looks right close (under 100 m), at normal zoom (100 to 350 m) and far (to 1,600 m), from **every side**.
- [ ] No large flat single-colour face; no two neighbours alike; no flicker or shimmer far away.
- [ ] Works at midday, late afternoon, night, in rain, snow and autumn.
- [ ] Within budget on Low and Medium.
- [ ] Pictures compared with `../ART-REALISM.md`, and the pull request says honestly what is still weaker than Cities: Skylines II.
