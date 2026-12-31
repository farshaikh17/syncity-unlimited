# Handoff: finishing the combined Syncity game (claude/final)

Task from Sakshi, 31 Dec 2026 16:11Z. Parts A to D, in order. Never merge into main, never force-push, never weaken a test.

## Part A: merge what is ready. DONE (pushed, claude/final 8b1986e4d)
Merged into claude/final: auto/models-import (PR 754), oc/copy-script (PR 758), oc/missing-models (docs), ag2/freight (PR 750), gpt/style-b (12 new commits).
ag2/freight shipped with its own test failing (test_freight_system, 9 checks, plus a script error). Fixed in the code, test untouched:
freight hubs are now found next to the building when no road is there yet, `Specialisations.supply_chains()` added, `ServicesSystem.upkeep_for` no longer crashes on a service without "category", the freight report has `moved_total` / `goods_port`, and `freight_station` now has a build-menu entry (next to Trade Depot) and unlocks at Young City.

Left out, and why:
- oc/sample-cities, the OpenCode build-size, game-folder and model-check branches: they do not exist on GitHub (only the old `oc/V3-801-sample-city` and the draft `askai/model-check`, PR 709). I make the sample cities myself.
- PR 686 (calls `SurfaceTool.create_from_mesh`, which does not exist), PR 628 (unfinished), PR 639 (replaced by 687, merged).
- ag/age-happiness, ag/building-life, ag/economy-balance, oc/save-load-30dec: their own tests fail.
- Water pumping station and garbage dump: question to Sakshi still unanswered, so both stay OUT.

Full test suite (6 parts) after the merges: everything passes except the 50k-people speed check `test_performance` ("slowest whole day under 90 ms"). That check also fails on the old claude/final (104 ms) on this slow machine, so it is noise on this box, but the new tree looks about 15% slower (worst day 119 to 141 ms against 104 ms). Not proven either way.

## Part B: speed. NOT STARTED
## Part C: pedestrian streets. NOT STARTED (design below)
Design chosen: a pedestrian street is a connected run of footpath service tiles. A path tile counts as a street front only if its run reaches a tile next to a normal road within about 12 steps. Homes, shops, offices, parks and small services may front onto it; industry and vehicle stations still need a real road. It carries power and water like a road. Lots keep a link to the road tile they are served from, so trucks and emergency vehicles have somewhere to go. Shops beside it gain customers, homes gain land value.
## Part D: final tests, 20-year plays, Windows game folder. NOT STARTED
