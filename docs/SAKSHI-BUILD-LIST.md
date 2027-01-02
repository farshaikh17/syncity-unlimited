# Sakshi's Claude, second chat: build what is left (every 3 hours)

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.** Then `docs/RULEBOOK.md` and `docs/TESTED.md`.

This chat is separate from the first-hour chat (`docs/SAKSHI-LIST.md`). Work on branches `claude/build-<job>`, started from `claude/final`, one draft pull request into `claude/final` per job. Bring a job into `claude/final` when it is finished and all tests pass. Never merge into `main`, never force-push, never weaken or delete a test, keep old saved cities loading. Screens follow `docs/UI-PREMIUM.md` (the wheel look).

Read this file from `main` at the start of every run. Do the jobs in order, as many per run as you can finish and test. Check `claude/final` first, including the old `ag/` branches and pull requests for the same subject (for example 732 for job 19, 729 for job 20, 690, 691, 723 and 725 for job 6): use what is good, do not build it twice.

**Job numbers in titles:** when a job is finished and merged, or finished on its branch, put "Job <number> done" in the pull request title, so the dashboard can be updated from it.

## Jobs

**Order (2 January): 4, 5, 0, 8, 9, then the rest of 6, then 7.** Job numbers are unchanged. **Jobs 4, 5 and 0 are wanted in today's Windows version: aim to have them in `claude/final` by 2:30 PM IST.**

**Jobs 1 to 3 (money, utilities, responders) are DONE and in `claude/final`.** Do not build or merge them again. Start your next branch from the newest `claude/final`.

**0. The complete region.** One region with empty plots and four kinds of sample city: small town, farming town, industrial city and big city. Reuse the existing sample cities that fit (there are seven; pull request 815 did not add a farming town or an industrial city, so make those two). All four open from the region map and are playable from the start. A new city opens paused. The Mumbai map and further regions are later.

4. (20) Education and its effect on jobs, wealth and industry type. Finish `claude/build-education`, test it and bring it into `claude/final`.
5. A farming town that works: a player who builds farms and no towers gets a town that grows, pays its way and has things to do. Finish `claude/build-farming`, test it and bring it into `claude/final`.
6. Hidden and half-built items in `docs/HIDDEN-AND-LATER.md` (`claude/build-deadbuttons` is started). **Leave out trade, policies, farming seasons and building ageing: they are ChatGPT's.** Add nothing more to `claude/build-trade` (Neighbours page prices and deals); it overlaps ChatGPT's trade job.
7. **First-hour leftovers** (the first-hour chat was a one-off; `docs/FIRST-HOUR.md` on `claude/final` says these were not really checked): T5 random input, T9 keyboard, mouse and camera, T10 sound, T3 stalls, the PLAYTEST-1 faults, and telling the player how to join the highway (drag the road onto its edge; the placing preview counts the highway as a road for power and water, `game/tool_controller.gd` `_touches_network`). Build and fix, with one test each. No general test rounds.
8. **Big buildings rise in stages while being built.** Today only small homes do; big ones appear at full size under the scaffolding.
9. **The map views in the wheel look** (`docs/UI-PREMIUM.md`). **Only once that page on `main` says "Corrected 2 January";** until then skip this job. City Hall is not yours: the Claude thread "Redesign the game's menus" does it.
