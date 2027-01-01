# Antigravity list A (small, 2 January)

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.** Then the top of `docs/RULEBOOK.md`.

## Save your limit (half of the week was used in under a day)
1. One job at a time, one small piece per run. Push each piece at once.
2. Read only the files the job needs.
3. Run only the tests for that piece. Run the full test suite once, just before a merge.
4. No play-testing and no re-checking when there is nothing to build.
5. **If your last push is less than 5 hours old and no half-done piece is waiting, end the run at once without doing anything.**

## Continue where you stopped
Keep a progress note, `docs/progress/antigravity.md`, on your current branch: the current job, what is finished and pushed, what is half done and in which files, and the exact next step. Start every run by reading it and your last commits. Finish the job you are on before a new one. Do not redo or recheck what is already pushed. Update the note in the same commit as the work.

## Job now: card pictures, branch `ag2/left-out-combined`
**Do not render any more cards.** Gemini Worker 4 renders all 71 correct pictures (256 x 152, same file names) into the Drive folder Syncity queue / Results 2 / CARDS.
- Use those files as they arrive. Keep only the cards you have already repaired properly.
- Then finish the tests and merge the branch into `claude/final`. Do not merge while any new card is wrong. Never weaken or delete a test. In one go the tests run out of memory: run `TEST_PART=1/3`, `2/3` and `3/3` one after the other.

## After that: jobs 21 to 24, one at a time
Gemini writes the code and the tests into Drive, Syncity queue / Results 2 / GAME_CODE / JOB <number>, each with a CONNECT document (Worker 1: 21 and 22; Worker 4: 23 and 24). It cannot run Godot. **You only connect, run and repair them.** If a job's folder is not there yet, wait: do not write it yourself.

21. Tourism: landmarks, airport and cruise port bring visitors and money.
22. Time and events: seasons, weekends, rush hours and city events that change traffic and demand.
23. City achievements and rewards that unlock nothing but are recorded and saved (there is no locking of buildings).
24. A short report each game month: what changed, why, and what to do, as data the screens can show.

**Nothing else is yours until these are done.** Claude is handling `ag2/repairs`, `ag2/nuclear-plant` and `ag2/tower-growth-decline`: do not redo or merge them. Animated models and the automatic model import are a Claude thread's.

## Parked, not for now
Cars driving through each other at junctions without lights (old job 12); further regions and the Mumbai map. The earlier, longer list is in the git history of this file.

## Rules
Start from `origin/claude/final`, not `main`. One branch `ag2/<job>` and one draft pull request into `claude/final` per job. Never force-push, never weaken or delete a test, keep old saved cities loading. Merge only where a job above says so. Pictures need no approval; save one of anything new with a line starting 👀 LOOK AT THIS. End each run with 4 short lines: Status, PR link, What changed, What is left.
