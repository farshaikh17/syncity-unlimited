# Sakshi's Claude, second chat: build what is left (every 3 hours)

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.** Then `docs/RULEBOOK.md` and `docs/TESTED.md`.

This chat is separate from the first-hour chat (`docs/SAKSHI-LIST.md`). Work on branches `claude/build-<job>`, started from `claude/final`, one draft pull request into `claude/final` per job. Bring a job into `claude/final` when it is finished and all tests pass. Never merge into `main`, never force-push, never weaken or delete a test, keep old saved cities loading. Screens follow `docs/UI-PREMIUM.md` (the wheel look).

Read this file from `main` at the start of every run. Do the jobs in order, as many per run as you can finish and test. Check `claude/final` first, including the old `ag/` branches and pull requests for the same subject (for example 732 for job 19, 729 for job 20, 690, 691, 723 and 725 for job 6): use what is good, do not build it twice.

**Job numbers in titles:** when a job is finished and merged, or finished on its branch, put "Job <number> done" in the pull request title, so the dashboard can be updated from it.

## Jobs

**Jobs 4 (education, pull request 838) and 5 (farming town, pull request 840) are BUILT.** Neither chat rebuilds or merges them; the Claude thread "Build a new playable Windows version" is joining them into `claude/final`.

**Jobs 0 and 8 belong to the one-off "big push" chat** (branches `claude/push-*`, progress in `docs/progress/big-push.md`), together with save and load, autosave, remembered settings and City Hall in the wheel look. **This schedule chat must not touch them.**

**This chat's order: the rest of 6, then 7, then 9** (9 once the guide says "Corrected 2 January"). Job numbers are unchanged. Only if `docs/progress/big-push.md` shows the one-off chat stopped, with no commit for 3 hours, continue its next unfinished job.

**Jobs 1 to 3 (money, utilities, responders) are DONE and in `claude/final`.** Do not build or merge them again. Start your next branch from the newest `claude/final`.

**0. The complete region.** **(Big push chat's, not yours.)** One region with empty plots and four kinds of sample city: small town, farming town, industrial city and big city. Reuse the existing sample cities that fit (there are seven; pull request 815 did not add a farming town or an industrial city, so make those two). All four open from the region map and are playable from the start. A new city opens paused. The Mumbai map and further regions are later.

4. **BUILT: do not rebuild or merge.** (20) Education and its effect on jobs, wealth and industry type.
5. **BUILT: do not rebuild or merge.** A farming town that works: a player who builds farms and no towers gets a town that grows, pays its way and has things to do.
6. Hidden and half-built items in `docs/HIDDEN-AND-LATER.md` (`claude/build-deadbuttons` is started). **Leave out trade, policies, farming seasons and building ageing: they are ChatGPT's.** Add nothing more to `claude/build-trade` (Neighbours page prices and deals); it overlaps ChatGPT's trade job.
7. **First-hour leftovers** (the first-hour chat was a one-off; `docs/FIRST-HOUR.md` on `claude/final` says these were not really checked): T5 random input, T9 keyboard, mouse and camera, T10 sound, T3 stalls, the PLAYTEST-1 faults, and telling the player how to join the highway (drag the road onto its edge; the placing preview counts the highway as a road for power and water, `game/tool_controller.gd` `_touches_network`). Build and fix, with one test each. No general test rounds.
8. **(Big push chat's, not yours.)** **Big buildings rise in stages while being built.** Today only small homes do; big ones appear at full size under the scaffolding.
9. **The map views in the wheel look** (`docs/UI-PREMIUM.md`). **Only once that page on `main` says "Corrected 2 January";** until then skip this job. City Hall is not yours: the Claude thread "Redesign the game's menus" does it.

## The week (to 9 January): never stop
**Faults from Safar's play test and laptop speed test go here, and come before everything below (none yet).**
After the order above:
10. **Speed on a weak laptop** (Intel UHD, aim 30 frames a second). Use Gemini's SPEED PLAN and speed code; measure before and after.
11. **Mega towers and giant projects in the game**, rising in stages (Gemini supplies the models).
12. **More regions in the game, Mumbai first** (Gemini supplies the region data).
13. **Standing job:** the weakest part of the game's building and growth (something that looks or behaves wrong, or a rule with no test). Fix it, with a test. Do not redo finished work.
