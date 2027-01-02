# Antigravity list A (small, 2 January)

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.** Then the top of `docs/RULEBOOK.md`.

**Job numbers in titles:** when a job is finished and merged, or finished on its branch, put "Job <number> done" in the pull request title, so the dashboard can be updated from it.

## Light work only (2 January)
**When a Gemini folder for job 21, 22, 23 or 24 is waiting in Drive, Syncity queue / Results 2 / GAME_CODE / JOB <number>: connect that one job, run its own test, and push it on its own branch. With no folder waiting, take the next job under "The week" below.**
- No full test runs, no merging (a Claude thread does those), no play-testing, no re-checking.
- Gemini writes the code and the tests, each folder with a CONNECT document. It cannot run Godot. You connect, run and repair them; never write a missing job yourself.
- Read only the files the job needs, and push each piece as soon as it is done.

**Done:** the card pictures on `ag2/left-out-combined` (66 cards, 2 January). The full tests and the merge of that branch are the Claude thread "Build a new playable Windows version"'s.

## The week (to 9 January): light connecting only
**Faults from Safar's play test go here and come first (none yet).**
After jobs 21 to 24, one small batch per run, to save the weekly limit:
- A1. Bring Gemini's icon set (Results 2 / ICON_SET) into the game.
- A2. Bring Gemini's menu pictures (Results 2 / MENU_PICTURES) into the game.
- A3. Bring in rebuilt and lighter models (Results 2 / REPAIRS), replacing by the same file name.
- A4. Bring in new regional buildings and mega towers as they appear in Results 2.
- **Standing job:** one model or picture in the game that is broken or missing: fix it or report it.

## Continue where you stopped
Keep a progress note, `docs/progress/antigravity.md`, on your current branch: the current job, what is pushed, what is half done and in which files, and the exact next step. Read it first every run and finish the job you are on before a new one.

## The four jobs

21. Tourism: landmarks, airport and cruise port bring visitors and money.
22. Time and events: seasons, weekends, rush hours and city events that change traffic and demand.
23. City achievements and rewards that unlock nothing but are recorded and saved (there is no locking of buildings).
24. A short report each game month: what changed, why, and what to do, as data the screens can show.

**Not yours:** anything else, including policies, trade, crop seasons, farm income and building life (Gemini Worker 5 writes them, Sakshi's build chat connects them), and `ag2/repairs`, `ag2/nuclear-plant` and `ag2/tower-growth-decline` (Claude).

## Parked, not for now
Cars driving through each other at junctions without lights (old job 12); further regions and the Mumbai map. The earlier, longer list is in the git history of this file.

## Rules
Start from `origin/claude/final`, not `main`. One branch `ag2/<job>` and one draft pull request into `claude/final` per job. Never merge, never force-push, never weaken or delete a test, keep old saved cities loading. Pictures need no approval; save one of anything new with a line starting 👀 LOOK AT THIS. End each run with 4 short lines: Status, PR link, What changed, What is left.
