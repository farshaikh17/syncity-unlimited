# Antigravity list A (small, 2 January)

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.** Then the top of `docs/RULEBOOK.md`.

**Job numbers in titles:** when a job is finished and merged, or finished on its branch, put "Job <number> done" in the pull request title, so the dashboard can be updated from it.

## Light work only (2 January)
**Jobs 21 (tourism), 22 (time and events) and 23 (rewards) are DONE, already in `claude/final`. Job 24 (monthly report) is DONE on `ag2/monthly-report` (pull request 852). Do not redo them.**
**Faults from Safar's play test go here and come first (none yet).**
One small batch per run, to save the weekly limit. No full test runs, no merging, no play-testing.
- A1. Gemini's icon set (Results 2 / ICON_SET) into the game.
- A2. Gemini's menu pictures (Results 2 / MENU_PICTURES): roads first.
- A3. The menu pictures for zones, services, utilities, transport, parks and landmarks.
- A4. Rebuilt models (Results 2 / REPAIRS), homes, shops and industry, replacing by the same file name.
- A5. Rebuilt and lighter models: services, utilities, transport, parks and landmarks.
- A6. Regional buildings as Gemini finishes each set (European, Indian, Chinese).
- A7. Mega project models in stages (the game side is Sakshi's build chat's).
- **Standing job:** one model or picture in the game that is broken or missing: fix it or report it.

## Continue where you stopped
Keep a progress note, `docs/progress/antigravity.md`, on your current branch: the current job, what is pushed, what is half done and in which files, and the exact next step. Read it first every run and finish the job you are on before a new one.

## Parked, not for now
Cars driving through each other at junctions without lights (old job 12); further regions and the Mumbai map. The earlier, longer list is in the git history of this file.

## Rules
No speed or texture-lightening work in the game's code: a Claude speed chat owns it. Never start several background file loads at once: Godot 4.8 can freeze for good. Start from `origin/claude/final`, not `main`. One branch `ag2/<job>` and one draft pull request into `claude/final` per job. Never merge, never force-push, never weaken or delete a test, keep old saved cities loading. Pictures need no approval; save one of anything new with a line starting 👀 LOOK AT THIS. End each run with 4 short lines: Status, PR link, What changed, What is left.
