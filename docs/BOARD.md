# Board: who owns what

**The live board is the list of open pull requests: https://github.com/farshaikh17/syncity-unlimited/pulls** . This page is the picture of it on 25 December, 12:30 PM India time; the plan thread brings it up to date at each review.

## CLAIMED by Claude (2 January, 00:35 IST): roads and traffic, do not do these
Safar asked Claude to build road making and traffic: drawing and joining roads, the preview while dragging, junctions, bends, T-joins, road sizes, bridges, highway joins, grids, how cars drive, lanes and signals, and job 12 (cars driving through each other at junctions without lights). Road **panels and menus** stay with ChatGPT. Branch: `claude/project-thread-pxptcl`, merging into `claude/final`.

## Rules for every AI (Antigravity, ChatGPT/Codex, OpenCode, Goose)
1. **Read before you start:** this page and the open pull requests. If an open pull request has your task's number, it belongs to its owner.
2. **Sign before you work:** open a draft pull request at once, titled `[V3-000][AI, chat name] what it is` (for example `[V3-803][Codex 1] Change zones`). For an old pull request you take over, change its title the same way.
3. **Keep the top of its description true**, on every push and before you stop:
   `Owner:` · `Status: claimed / working / ready for review` · `Updated:` (date and time) · `Done:` · `Left:`
4. A task signed or pushed **less than 6 hours ago** is its owner's. After that anyone may take it: **continue the same branch**, sign with your name, and never start again or remove working code without writing why.
5. Never merge. **The owner merges on GitHub. Since the night of 26 December, Claude coordinates again** (`docs/HANDOFF.md`).

> **Fix list: [PLAYTEST-1.md](PLAYTEST-1.md)**, from the owner's first play.

## Now (27 December, 11:30 PM India time)

**Rule: a job keeps its owner until it is finished or the owner of the project moves it.** Nobody takes another owner's job, even if it looks idle. One owner per area, from start to finish.

Only the owner merges. Every AI ends with `Ready to merge: <link>` or `Not ready: <why>`. Proof is a picture from GitHub's picture run; on the laptop Godot runs only with `--headless`. **No Windows build unless the owner asks for one.**

### Owners
| Owner | Area and jobs, in order | Branch or place |
|---|---|---|
| ChatGPT | All menus and screens. Done: Style B (on `main`), upgrade previews (still in #618, not on `main`). Now, in order: 1. City Hall and graphs at the side, with tax per income group, 2. adviser to-do list, 3. map views, 4. disaster choices, 5. policies with stamp duty, 6. cheats block achievements, 7. freezes on graphics quality and blue/orange, 8. "why isn't this growing", 9. new city page, 10. money warnings, 11. trade page, 12. ticket prices, 13. save and load page, 14. controls page and small-screen check, 15. city news and names, 16. a walk through every screen | `gpt/style-b` (#618) |
| Second Claude | The look of the city in the game: night too blue, roofs, new homes, parks, decorations and industry from the part 2 models, variety | `claude/look-night` |
| Second Claude | Transport and bridges (2.6, 4.3): finished, being tested | #623 |
| Gemini hourly E and F | Textures, road and traffic logic: finished | Drive |
| Gemini hourly G, H, I | Finishing their improvements (G: sample cities and the main test city, 6.1) | Drive |
| Gemini hourly J | Small 3D models as `.glb` (new) | Drive |
| Gemini hourly K | Sounds and icons (new) | Drive |
| Gemini Code 1 Tools | Finding tools (3.1 to 3.4). Unfinished, waits for the laptop on 28 December | #625 |
| Gemini Code 2 | How a city starts: historic highway and railway, buying connections and land. Unfinished, waits for the laptop on 28 December | #626 |
| Gemini Code 3 | Planting trees, living farms, camera limit. Unfinished, waits for the laptop on 28 December | #627 |
| OpenCode Build 1 | Placing buildings (2.1, 2.3), then the coal mine (2.4) and undo (part of 2.9). Unfinished, waits for the laptop on 28 December | #628 |
| Gemini Blender 1 | Towers and houses, then industry and farm models. Continues on 28 December | outside Git |
| Gemini Blender 2 | Street buildings, services, parks, landmarks (5.2). Continues on 28 December | outside Git |
| Gemini Blender 3 | Advisers' 3D pictures (5.5). Continues on 28 December | outside Git |
| Claude (this project) | Connecting Gemini's F, H and I work; testing #623, #626, #627 | `claude/project-thread-mr2nqw` |

### Merged on 27 December
#606 to #617 (#615 included #597), #619 to #622 and #624 are on `main`. #618 stays open for ChatGPT's newest work.

### Other open pull requests
- #596: on hold.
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
