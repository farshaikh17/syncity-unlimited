# OpenCode list (1 January evening, about one hour, on the laptop)

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.**

Read `docs/RULEBOOK.md` first. Start from `origin/claude/final`. Never merge, never force-push, never weaken or delete a test. Push what you have before the hour ends.

## Chat 1: screen check (branch `oc/screen-check`)
Open every screen of the game on the real laptop and list the faults, each with a picture. **Do not fix anything.** Start each picture with a line 👀 LOOK AT THIS and say what is wrong.

## Chat 2: every model loads (branch `oc/model-check-2`)
A check that loads every connected model and reports the ones that fail, with a test.

Chat 1 also has lines 1, 8 and 12 of "Never tried" in `docs/TESTED.md`: open the Windows build on the laptop, check every screen at 1366x768 and 1920x1080, and note the frame rate with a big sample city.
