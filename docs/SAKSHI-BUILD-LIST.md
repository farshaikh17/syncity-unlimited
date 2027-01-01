# Sakshi's Claude, second chat: build what is left (every 3 hours)

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.** Then `docs/RULEBOOK.md` and `docs/TESTED.md`.

This chat is separate from the first-hour chat (`docs/SAKSHI-LIST.md`). Work on branches `claude/build-<job>`, started from `claude/final`, one draft pull request into `claude/final` per job. Bring a job into `claude/final` when it is finished and all tests pass. Never merge into `main`, never force-push, never weaken or delete a test, keep old saved cities loading. Screens use the current plain look: the two ChatGPT chats own how screens look.

Read this file from `main` at the start of every run. Do the jobs in order, as many per run as you can finish and test. Check `claude/final` first, including the old `ag/` branches and pull requests for the same subject (for example 732 for job 19, 729 for job 20, 690, 691, 723 and 725 for job 6): use what is good, do not build it twice.

## Jobs
1. (17) Money in depth: income by zone and wealth, loans, bonds, bankruptcy and recovery. Warn early; bankrupt only if the player ignores it.
2. (18) Electricity, water and sewage networks with capacity, shortages and pollution that spreads and can be fixed.
3. (19) Fire, police and health response by real road travel, and what happens when they are too slow. See pull request 635.
4. (20) Education and its effect on jobs, wealth and industry type.
5. A farming town that works: a player who builds farms and no towers gets a town that grows, pays its way and has things to do.
6. **Connect and test Gemini Worker 5's code; do not write it:** policies, trade, crop seasons and farm income, and building life (order 9 in the Drive document SYNCITY QUEUE 11; the code is saved in Drive, Syncity queue). If it is not there yet, wait. Then the other hidden or half-built items in `docs/HIDDEN-AND-LATER.md`.
