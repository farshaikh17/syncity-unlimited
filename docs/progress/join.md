# Join and test (2 January, thread "Check Syncity is safe to build")

## Result on claude/final at 1462e1f28 (includes veil fix PR 907, menu pictures and gpt/style-b join), with all real models imported
- Full tests (3 parts, run side by side on a 4-core box): about 15,800 checks pass. The only failures are timing lines of the 50k-city benchmark (whole day 91 ms against 90; longest work 48 ms against 45; alone on this box the whole day was 131 ms). Before and after the join the result is the same.
- tools/final_check.gd (region, new city, build, 12 months, save and quit, load, all sample plots): passes, no errors.
- tools/play_through.gd with real drawing (lavapipe): new city, models and pictures draw (real buildings, no plain boxes in the town view), panels open, bus line, a year passes. Its "load ... same people -> false" line is the script: it waits only 5 frames while the load is still showing "Preparing buildings", so it compares too early. final_check, which waits for the load, says the loaded city is identical.

## Join
- ag2/menu-pictures-zones-services and the 8 newest gpt/style-b commits: clean merge; already in claude/final through another chat's merge of claude/join-menu-style. PR 901 closed as duplicate.
- auto/models-import (commit b3340cb26, 22,235 files, 12 new shops + approved-model records): NOT joined. Not tested with the game.

## Why auto/models-import never joins by itself
Workflow "Auto-connect new models" runs the full tests on GitHub. The only failing lines in its last run (PR 775, run 53278296560) are the two 50k-city timing lines, which fail on GitHub's slower runner. The workflow needs every line to pass, so it opens a PR instead of joining.
- Draft PR 900 lets those two lines report without blocking. That may count as weakening a test: it stays a draft, nothing merged. Open choice for the owner: (a) accept PR 900, (b) run the timing test separately on a faster machine, (c) keep the limits and join by hand.
- Scheduled runs use the workflow file on main, so any change must reach main too.

## Not done / not checked
- Job 4 (tests with auto/models-import), job 5 (gpt/style-b again), playing the big sample city three times with drawing, map clicks by hand (veil fix PR 907 is in the tested code; no click test of my own), Windows build.
- Faults for others: the 50k timing lines (speed chat, claude/speed-*).
- 2 Jan, 19:35: gpt/style-b up to 8f9d6afce is merged into claude/final by the build thread, except 3a9724e30 (model queue after a failed load): left out, not proven safe. Do not merge it again without testing it with the models imported.
