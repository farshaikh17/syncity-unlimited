# Sakshi's Claude, second chat: build what is left (every 3 hours)

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.** Then `docs/RULEBOOK.md` and `docs/TESTED.md`.

This chat is separate from the first-hour chat (`docs/SAKSHI-LIST.md`). Work on branches `claude/build-<job>`, started from `claude/final`, one draft pull request into `claude/final` per job. Bring a job into `claude/final` when it is finished and all tests pass. Never merge into `main`, never force-push, never weaken or delete a test, keep old saved cities loading. Screens follow `docs/UI-PREMIUM.md` (the wheel look).

Read this file from `main` at the start of every run. Do the jobs in order, as many per run as you can finish and test. Check `claude/final` first, including the old `ag/` branches and pull requests for the same subject (for example 732 for job 19, 729 for job 20, 690, 691, 723 and 725 for job 6): use what is good, do not build it twice.

**Job numbers in titles:** when a job is finished and merged, or finished on its branch, put "Job <number> done" in the pull request title, so the dashboard can be updated from it.

## Jobs

**Done, in `claude/final` or being joined into it; do not redo:** jobs 0 (region), 8 (buildings rising in stages), 4 and 5, and save, load and remembered settings. City Hall and the map views belong to the screens chat (below).

**Speed (job 10) belongs to the one-off speed chat** (branches `claude/speed-*`, progress in `docs/progress/speed.md`, limits in `docs/SPEED.md`). Only if `speed.md` shows no commit for 3 hours with work left, continue it.

**A third one-off chat, the looks chat** (branches `claude/looks-*`, progress in `docs/progress/looks.md`), owns plain blocks and repeated buildings on the map, spacing in every menu, and a Custom graphics page in Settings. This schedule chat does not do those.

**City Hall, the map views and all the old screens are DONE** (the screens chat's). Do not redo them.

**Job 7 belongs to a one-off chat** (branches `claude/hour-*`, progress in `docs/progress/first-hour.md`). **Joining branches, the full test with real models and the big-city check belong to the join chat** (branches `claude/join-*`, progress in `docs/progress/join.md`). This schedule chat does neither.

**Job 11 belongs to the mega chat** (branches `claude/mega-*`, progress in `docs/progress/mega.md`) and **job 12 to the regions chat** (branches `claude/regions-*`, progress in `docs/progress/regions.md`). Take job 11 or 12 yourself only if its progress file does not exist on any branch by **3 January, 12:00 IST**.

**This chat's order: the rest of 6, then 14, 15, 16, then 13.** Never start several background file loads at once: Godot 4.8 can freeze for good.

**Jobs 1 to 3 (money, utilities, responders) are DONE and in `claude/final`.** Do not build or merge them again. Start your next branch from the newest `claude/final`.

0. **DONE:** the complete region.
4. **BUILT: do not rebuild or merge.** (20) Education and its effect on jobs, wealth and industry type.
5. **BUILT: do not rebuild or merge.** A farming town that works: a player who builds farms and no towers gets a town that grows, pays its way and has things to do.
6. Hidden and half-built items in `docs/HIDDEN-AND-LATER.md` (`claude/build-deadbuttons` is started). **Leave out trade, policies, farming seasons and building ageing: they are ChatGPT's.** Add nothing more to `claude/build-trade` (Neighbours page prices and deals); it overlaps ChatGPT's trade job.
7. **First-hour leftovers: the one-off `claude/hour-*` chat's, not yours** (`docs/progress/first-hour.md`).
8. **DONE:** big buildings rise in stages.
9. **DONE:** the map views and City Hall in the wheel look.

## The week (to 9 January): never stop
**Faults from Safar's play test and laptop speed test go here, and come before everything below (none yet).**
After the order above:
10. **Speed: the one-off speed chat's, not yours** (see the top of this page).
11. **Mega towers and giant projects: the mega chat's** (see the top of this page).
12. **More regions, Mumbai first: the regions chat's** (see the top of this page).
13. **Standing job, always last:** the weakest part of the game's building and growth (something that looks or behaves wrong, or a rule with no test). Fix it, with a test. Do not redo finished work.
14. **A test for every file in `sim/` that has none,** and a test that old saved cities still load. Fix what they find.
15. **Sound:** every action the player takes has a fitting sound; put in the sounds that were made but are not in the game. One test each.
16. **Indian version,** only after Safar has played the build: monsoon, festivals, local trains, street markets. Gemini's drafts are in Drive, Results 2 / GAME_CODE; if you cannot reach them, write it yourself.
