# Handover: Claude's Syncity work for Sakshi

Written 29 December 2026 (IST night) by Claude, at the end of Sakshi's last task. Safar judges every picture. No AI approves how something looks.

## claude/playtest: the one playable version
Draft PR 688. **Do not merge it**: it changes how the game looks and Safar has not approved it.

In it: every draft PR in the table below, `gpt/region-menu` (646), `gpt/style-b` (618), `gpt/land-maps` (660), `gpt/parks-buildings` (661) and `gemini/city-start` (626), as they stood on 29 December.

Fixed on this branch only, found by playing it:
- A road can cross the old railway on a bridge.
- New City offers the driest free plot, not the sea.
- The guide stands beside the build dock, the season label reads in full, the transport window sits above the adviser chip.
- Inspecting a building that is not a service no longer raises a script error.

Not in it: ChatGPT's newer side rail, header and Needs and Demand commits on `gpt/style-b` (after 9d8db1b0, up to be84e9c9 when this was written). They arrived while this work was closing, and conflict with this branch in `scripts/main.gd`, `ui/toolbar.gd`, `ui/top_bar.gd` and six other files. Merge them when ChatGPT says the screens are ready.

Left out on purpose: `gpt/style-b` commit 7ba96b27 (build card prices). Its test expects the bottom tray's cards; this branch has the side drawer from `gpt/region-menu`. The UI owner should bring the price fix to the drawer.

Not there yet: `oc/approved-buildings` and `ag/approved-vehicles` did not exist. When they do, merge them in and check size, on the ground and facing the road. PR 665 is now on main, so a building model needs `<id>.model.json` beside its files (`docs/MODEL-CATALOGUE.md`); rows in `data/owner_buildings.json` are no longer read.

## Region map and main menu
Another Claude thread now owns both, on branch `claude/region-rebuild` (started from claude/playtest). ChatGPT and others should leave those two screens alone.

## Merged into main (nothing to see)
PR 665 (models come from their folders), PR 671 (test that the city rises), PR 679 (`tools/compare_shots.gd`).

## Open draft pull requests (all green on GitHub, all inside claude/playtest, all waiting for Safar)
| PR | Branch | What it does |
|---|---|---|
| 623 | claude/job3-transport | Roads build their own bridges and tunnels, one-click bus stops, one Railway tool |
| 635 | claude/living-services | Upgradable services with staff and real road response |
| 656 | claude/project-thread-8wgy4t | Models look like their preview pictures |
| 659 | claude/night-lights | Softer, wider street light, readable signs |
| 666 | claude/density-transport | Density follows roads and transit (the 30-year test city comes out 35% smaller: owner's call) |
| 667 | claude/wealth-streets | Rich and poor areas look different |
| 668 | claude/lod-no-popping | No flicker between detail levels |
| 669 | claude/yard-trees | Garden trees use the tree models |
| 670 | claude/street-furniture | Benches and flower beds to add or remove |
| 672 | claude/smoke-and-fire-switches | Chimney smoke, switches for smoke and fire |
| 673 | claude/no-walking-through | People and animals keep apart |
| 674 | claude/cars-keep-apart | Vehicles keep apart |
| 675 | claude/water-edges | No water flicker, smooth banks |
| 676 | claude/double-click-move | Double click moves the camera |
| 677 | claude/screen-sounds | Street sounds follow the screen |
| 678 | claude/trouble-shows | Disaster and money trouble show on buildings |
| 680 | claude/approved-textures | Approved textures on buildings |
| 681 | claude/station-crowds | Station crowds |
| 682 | claude/heritage | Heritage buildings |
| 683 | claude/trade-prices | Trade prices |

## Unfinished
- **Models (656):** laptop FPS at the raised render scales is not measured (two numbers in `sim/game_settings.gd`); towers no longer vary wall colour per building (Safar decides); service buildings and landmarks are not yet built from owner files on main (OpenCode's import job); real Windows look unchecked; no verdict from Safar yet. Tools: `tools/preview_compare.gd`, `tools/model_clarity_probe.gd`.
- **Upgradable services (635):** works and can be bought in the game. Upgrade parts and view colours are placeholders for Gemini; level upgrades have no placement preview; parks and landmarks ask for no staff by design.
- **Trade by trucks and trains:** works (`tests/test_goods.gd`, `tests/test_freight.gd`): jams cut shop and factory taxes, and a rail line to a neighbour halves freight trucks. There is no separate goods train to see; that needs a model and a design.
- **Shadows and daylight:** no code change. Day pictures have no pure black and almost no pure white; night is dark by design. `tools/day_shots.gd` renders them again. Safar has not judged them.
- **Junctions without lights:** cars can still cross through each other there (674).
- **Not merged or not finished elsewhere:** items in `docs/HIDDEN-AND-LATER.md` that have no PR above.
- **Never checked:** the Windows build on a real Windows computer, mouse and keyboard by hand, speed on the Intel UHD laptop.

## How to test and build
- Full tests: `godot --headless --path . --script res://tests/test_runner.gd`. Also search the log for `SCRIPT ERROR`. The 50,000 people speed test fails on a slow machine.
- Play it by script (needs a display): `tools/play_through.gd`. Press every button (headless): `tools/click_through.gd`.
- Windows: `godot --headless --path . --export-release "Windows" Syncity.exe`. Export before running tests, because tests write extra sample cities into `assets/showcase/`.
