# Sakshi's Claude, second chat: build what is left (every 3 hours)

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.** Then `docs/RULEBOOK.md` and `docs/TESTED.md`.

This chat is separate from the first-hour chat (`docs/SAKSHI-LIST.md`). Work on branches `claude/build-<job>`, started from `claude/final`, one draft pull request into `claude/final` per job. Bring a job into `claude/final` when it is finished and all tests pass. Never merge into `main`, never force-push, never weaken or delete a test, keep old saved cities loading. Screens use the current plain look: the two ChatGPT chats own how screens look.

Read this file from `main` at the start of every run. Do the jobs in order, as many per run as you can finish and test. Check `claude/final` first, including the old `ag/` branches and pull requests for the same subject (for example 732 for job 19, 729 for job 20, 690, 691, 723 and 725 for job 6): use what is good, do not build it twice.

**Job numbers in titles:** when a job is finished and merged, or finished on its branch, put "Job <number> done" in the pull request title, so the dashboard can be updated from it.

## Jobs
**0. FIRST: the complete region** (moved here from the first-hour chat, 2 January). One region with empty plots and four kinds of sample city: small town, farming town, industrial city and big city. Reuse the existing sample cities that fit (there are seven; pull request 815 did not add a farming town or an industrial city, so make those two). All four open from the region map and are playable from the start. A new city opens paused. The Mumbai map and further regions are later.

**Jobs 1 to 3 below: the Claude thread "Build a new playable Windows version" is merging those three branches (money, utilities, responders) into `claude/final` now. Do not merge them again. Start your next branch from the newest `claude/final`.**

1. (17) Money in depth: income by zone and wealth, loans, bonds, bankruptcy and recovery. Warn early; bankrupt only if the player ignores it.
2. (18) Electricity, water and sewage networks with capacity, shortages and pollution that spreads and can be fixed.
3. (19) Fire, police and health response by real road travel, and what happens when they are too slow. See pull request 635.
4. (20) Education and its effect on jobs, wealth and industry type.
5. A farming town that works: a player who builds farms and no towers gets a town that grows, pays its way and has things to do.
6. **Moved to ChatGPT (2 January):** connecting Gemini Worker 5's code (policies, trade, crop seasons and farm income, building life). Do not do it. Then the other hidden or half-built items in `docs/HIDDEN-AND-LATER.md`.
7. **First-hour leftovers** (the first-hour chat was a one-off; `docs/FIRST-HOUR.md` on `claude/final` says these were not really checked): T5 random input, T9 keyboard, mouse and camera, T10 sound, T3 stalls, the PLAYTEST-1 faults, and telling the player how to join the highway (drag the road onto its edge; the placing preview counts the highway as a road for power and water, `game/tool_controller.gd` `_touches_network`). Build and fix, with one test each. No general test rounds.
