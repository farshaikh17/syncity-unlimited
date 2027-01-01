# OpenCode list (1 January evening, about one hour, on the laptop)

**PAUSED (2 January): OpenCode is stopped for tonight because the laptop is going off. Both jobs below, the screen check and the model check, wait.**

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.**

Read `docs/RULEBOOK.md` first. Start from `origin/claude/final`. Never merge, never force-push, never weaken or delete a test. Push what you have before the hour ends.

## CLAIMED by Claude (2 January, 00:35 IST): roads and traffic, do not do these
Safar asked Claude to build road making and traffic: drawing and joining roads, the preview while dragging, junctions, bends, T-joins, road sizes, bridges, highway joins, grids, how cars drive, lanes and signals, and job 12 (cars driving through each other at junctions without lights). Road **panels and menus** stay with ChatGPT. Branch: `claude/project-thread-pxptcl`, merging into `claude/final`.

## Chat 1: screen check (branch `oc/screen-check`)
Open every screen of the game on the real laptop and list the faults, each with a picture. **Do not fix anything.** Start each picture with a line 👀 LOOK AT THIS and say what is wrong.

## Chat 2: every model loads (branch `oc/model-check-2`)
A check that loads every connected model and reports the ones that fail, with a test.

Chat 1 also has lines 1, 8 and 12 of "Never tried" in `docs/TESTED.md`: open the Windows build on the laptop, check every screen at 1366x768 and 1920x1080, and note the frame rate with a big sample city.
