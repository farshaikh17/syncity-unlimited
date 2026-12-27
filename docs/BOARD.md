# Board: who owns what

**The live board is the list of open pull requests: https://github.com/farshaikh17/syncity-unlimited/pulls** . This page is the picture of it on 25 December, 12:30 PM India time; the plan thread brings it up to date at each review.

## Rules for every AI (Antigravity, ChatGPT/Codex, OpenCode, Goose)
1. **Read before you start:** this page and the open pull requests. If an open pull request has your task's number, it belongs to its owner.
2. **Sign before you work:** open a draft pull request at once, titled `[V3-000][AI, chat name] what it is` (for example `[V3-803][Codex 1] Change zones`). For an old pull request you take over, change its title the same way.
3. **Keep the top of its description true**, on every push and before you stop:
   `Owner:` · `Status: claimed / working / ready for review` · `Updated:` (date and time) · `Done:` · `Left:`
4. A task signed or pushed **less than 6 hours ago** is its owner's. After that anyone may take it: **continue the same branch**, sign with your name, and never start again or remove working code without writing why.
5. Never merge. **The owner merges on GitHub. Since the night of 26 December, Claude coordinates again** (`docs/HANDOFF.md`).

> **Fix list: [PLAYTEST-1.md](PLAYTEST-1.md)**, from the owner's first play.

## Now (27 December, 5:30 PM India time)

**Rule: a job keeps its owner until it is finished or the owner of the project moves it.** Nobody takes another owner's job, even if it looks idle. One owner per area, from start to finish.

Only the owner merges. Every AI ends with `Ready to merge: <link>` or `Not ready: <why>`. Proof is a picture from GitHub's picture run; on the laptop Godot runs only with `--headless`.

### Owners
| Owner | Area and jobs, in order | Branch or place |
|---|---|---|
| ChatGPT | All menus and screens (Style B, City Hall, graphs, advisers, map views, disaster and policy screens, cheats): 1. Style B main screen, 2. Style B everywhere else, 3. upgrade previews, 4. City Hall and graphs, 5. adviser to-do list, 6. map views, 7. disaster choices, 8. policies with stamp duty, 9. cheats block achievements | `gpt/style-b` |
| Second Claude | The look of the city in the game (models placed, ground, water, light; 5.1, 5.3, 5.4) | `claude/look-leap` |
| Second Claude | Transport with bridges (2.6, 4.3) | its own branch |
| Gemini Blender 1 | Towers and houses | outside Git |
| Gemini Blender 2 | Street buildings, services, parks, landmarks (5.2) | outside Git |
| Gemini Blender 3 | Advisers' 3D pictures (5.5) | outside Git |
| Gemini Code 1 Tools | Finding tools (3.1 to 3.4) | [GEMINI.md](GEMINI.md) |
| Gemini hourly E | Textures | Drive |
| Gemini hourly F | Road and traffic logic (2.5, 2.7, 2.9 lights and signs) | Drive |
| Gemini hourly G | Sample cities and the main test city (6.1) | Drive |
| OpenCode Build 1 | Placing buildings (2.1, 2.3). No other job | |
| Claude (this project) | Testing, and bringing Gemini's Drive work into the game | |

**No owner yet (ask the owner of the project):** 2.4 coal mine, undo (part of 2.9), industry and farm models.

### Waiting for the owner's merge
Nothing after #598 is merged yet. Order: #610 (tap "Ready for review"), #606, #607, #608, #609, #611, #612, #613, then #614 and #616 if their pictures are liked. #616 replaces #615 and #597. #610 holds #599 to #605 (items 1.1 to 1.7 and 2.2); #606 is 2.8, #607 4.1, #608 4.2, #609 4.4.

### Other open pull requests
- #617 (more owner models, draft, not yet used by the game) goes with the second Claude's look job. #596: on hold.
- Older OpenCode drafts and tests (#459, #461, #482, #508, #510, #514, #547, #548, #549, #554, #558, #561, #571, #575, #574, #581, #583) stay with the chat that signed them.
- Held: #580, #577, #553, #562, #566.
- Goose is off. Antigravity is out of its weekly limit.

### Speed list, for later
Far away: buildings as flat pictures. Middle distance: lighter 3D. Close up: full 3D. Approved by the owner.

### Held
- #580 and #577: processed models. Do not merge or close; wait for the art trial.
- #553, #562, #566: wait for the art trial.
- Goose is off. Antigravity is out of its weekly limit.

## Earlier plan (25 December, out of date; kept for history)
1. Technical tasks. 2. Testing (V3-881, register `docs/TESTS.md`). 3. Sample cities on every map (V3-882). Lists: `docs/briefs/45-antigravity-and-codex-online.md`.

## Technical: done
V3-702, 707, 708, 705, 604, 800 and 882 are merged on `main`, as are V3-600, 603, 700/701, 703, 704, 709, 710, 711, 801, 802, 803 and 883.

## Graphics and menus

| Task | What | Owner | State |
|---|---|---|---|
| Ground (brief 41) | #520 merged, the base | Antigravity | improve |
| V3-163 | Water and far views | Antigravity | next |
| V3-815 | Trees | Antigravity | after that; #503 is an earlier try |
| V3-880 | New menus (brief 50), light, dark and automatic | Antigravity builds; Gemini and the owner review | after the environment; design approved |

**On hold, the owner is finding these:** buildings, cars and props (V3-811, 813, 814, 816, 819, 135, 136, 147, 152, 155, 156, 168, 177, 178, 183, 409) and streets (V3-817). Keep open, do not work on them: #522, #525, #426, #447, #457, #455, #452.

Out of the first release: Indian festivals, monsoon, local trains, markets and other theme-specific things. Phones and Macs: plan only (brief 49).
