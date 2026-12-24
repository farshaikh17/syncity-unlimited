# 45. Antigravity and ChatGPT/Codex online, on schedules (25 December)

**Changed 25 December, 5:30 AM India time (the owner): technical work only until further notice.** Nobody makes or changes models, textures, looks or menu looks. Graphics are on hold: the owner will buy finished art (`docs/BOARD.md`, "On hold"). Order: finish the technical tasks, then testing, then sample cities (`docs/briefs/47-testing-and-sample-cities.md`).

**First read `docs/BOARD.md` and sign your task as it says.**

## Every run (all of them)
1. Get the latest `main`. Read this brief and your list.
2. If you have an open draft pull request with unfinished work or a review comment, continue that. Otherwise take the next task in your list.
3. Commit and push after every step. Draft pull request per task, body starts with your list name (`Claimed by: Antigravity A`). Never merge. Push, write one short report, stop. If nothing is left to do, say so and stop.
4. Never edit a file that belongs to another list.

## Antigravity: technical lists A, B and C
Do the tasks in your row, in order. One draft pull request per task, signed as `docs/BOARD.md` says. Never wait for a review: go on to the next. Godot: the official 4.8 Linux download.

| List | Tasks, in order |
|---|---|
| **A** | V3-704 seasons by region (`oc/V3-704-seasons`, #448, red), then V3-705 waterfront (brief 25; rules only, no new art) |
| **B** | V3-708 advisors with agendas (`oc/V3-708-advisors`, #488, unfinished), then V3-604 map views: water pollution, sewage, rubbish (brief 18), then V3-800 guided run (brief 35) |
| **C** | Red tests and fault hunts: #459, #461, #463 (or #493), #482, #472, #483, then #497, #500, #506, #509 (or #511), #508, #510, #514, #507 |

A red hunt may be a real fault: fix the game if so, never weaken the check. Close a duplicate by saying so in it. After your row, take the testing jobs in brief 47. Antigravity touches nothing in ChatGPT's list.

## Antigravity automation (about every 5 hours, a fresh conversation, next to chats A, B and C)
1. Get the latest `main`. For lists A, B and C, find when each was last pushed.
2. Take the list that has gone longest without a push, skipping any pushed in the last 2 hours, and continue its work.
3. If nothing is left in any list, take the testing jobs in brief 47.
Push, report briefly, stop. Never merge.

## ChatGPT/Codex: technical only
Work down without stopping. A red pull request is done when "Godot Headless Tests" is green. Merge `main` into an old branch first.

1. **V3-803, changing zones** (brief 46).
2. V3-700, 701, research: #460. **A player must be able to start research**: a screen or panel using today's menu style, and every branch must do what its text says.
3. V3-702, ageing: #456 (red).
4. V3-707, cemeteries: #458, on top of #456.
5. **V3-883, painted areas** (brief 48).
5b. #415, cards without help.
6. Tests V3-856 to V3-873 (brief 43), several per pull request.
7. Testing jobs in brief 47, then the sample cities there.

Antigravity owns V3-604, 704, 705, 708 and the red tests and hunts.
