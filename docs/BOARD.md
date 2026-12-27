# Board: who owns what

**The live board is the list of open pull requests: https://github.com/farshaikh17/syncity-unlimited/pulls** . This page is the picture of it on 25 December, 12:30 PM India time; the plan thread brings it up to date at each review.

## Rules for every AI (Antigravity, ChatGPT/Codex, OpenCode, Goose)
1. **Read before you start:** this page and the open pull requests. If an open pull request has your task's number, it belongs to its owner.
2. **Sign before you work:** open a draft pull request at once, titled `[V3-000][AI, chat name] what it is` (for example `[V3-803][Codex 1] Change zones`). For an old pull request you take over, change its title the same way.
3. **Keep the top of its description true**, on every push and before you stop:
   `Owner:` · `Status: claimed / working / ready for review` · `Updated:` (date and time) · `Done:` · `Left:`
4. A task signed or pushed **less than 6 hours ago** is its owner's. After that anyone may take it: **continue the same branch**, sign with your name, and never start again or remove working code without writing why.
5. Never merge. **The owner merges on GitHub. Since the night of 26 December, Claude coordinates again** (`docs/HANDOFF.md`).

> **First: [PLAYTEST-1.md](PLAYTEST-1.md)**, the fix list from the owner's first play. It comes before the older queues.

## Now (27 December, 3:00 AM India time): graphics first, speed after

`main` is green since #585. Only the owner merges. Every AI ends with `Ready to merge: <link>` or `Not ready: <why>`. Nobody takes a job listed for someone else.

**State, 27 December, 4:20 AM India time:** #591 and #595 are merged. #596 (owner models) is on hold because of recolouring. #597 (maps look): pictures being checked. OpenCode is also running 2.1, 2.3 and 2.4. Gemini cannot reach GitHub (it commits on the laptop and the laptop session pushes) and is out of its limit until about 7:40 AM. ChatGPT stays every 2 hours, on its 13 playtest items only.

**Every AI:** on the owner's laptop, Godot runs only with `--headless`; never open the game there. Finish the code and open the pull request. Pictures come from GitHub's picture run (`.github/workflows/screenshots.yml`): it starts by itself for `gpt/` branches, and for any other branch it is started by hand (`gh workflow run screenshots.yml --ref <branch>`). Claude looks at them. It takes fixed views only, so what it cannot show (clicks, freezes, movement) is written as "not seen" in the pull request and the owner checks it in the latest build. ChatGPT may also take pictures on its own online machine.

### Who did what
**Rule:** each AI changes only its own row, in its own pull request. State: open (draft or unfinished), ready (marked ready for review), merged. Result: good, needs work, or not checked. Write "good" only when someone has checked it.

| Task or pull request | AI | State | Result |
|---|---|---|---|
| #585 repair `main` | OpenCode | merged | good (GitHub checks pass on `main`) |
| #508 | OpenCode 1 | open | being replaced by a clean undo pull request |
| #565 | OpenCode 1 | merged | not checked |
| #574 | OpenCode 2 | open | running in OpenCode |
| #581 | OpenCode 2 | open | running in OpenCode |
| #583 V3-931 | OpenCode 3 | open | running in OpenCode |
| #586 V3-930 | OpenCode 3 | merged | good (pictures checked) |
| #547 | OpenCode 3 | open | not checked |
| #493 | OpenCode 4 | merged | not checked |
| #497 | OpenCode 4 | merged | not checked |
| #500 | OpenCode 4 | merged | not checked |
| #506 | OpenCode 5 | merged | not checked |
| #507 | OpenCode 5 | merged | not checked |
| #509 | OpenCode 5 | merged | not checked |
| #510 | OpenCode 6 | open | running in OpenCode |
| #514 | OpenCode 6 | open | running in OpenCode |
| #459 | OpenCode 6 | open | running in OpenCode |
| #461 | OpenCode 7 | open | not checked |
| #463 | OpenCode 7 | closed | not checked |
| #482 | OpenCode 7 | open | not checked |
| #548 | OpenCode 8 | open | not checked |
| #549 | OpenCode 8 | ready | not checked |
| #554 | OpenCode 8 | ready | not checked |
| #555 | OpenCode 9 | merged | not checked |
| #556 | OpenCode 9 | merged | not checked |
| #557 | OpenCode 9 | merged | not checked |
| Art trial, Downtown kit (no pull request yet) | OpenCode 10 | open | not checked |
| #571 | OpenCode 11 | open | not checked |
| #575 | OpenCode 11 | open | not checked |
| #558 | OpenCode 12 | ready | not checked |
| #561 | OpenCode 12 | open | not checked |
| Colouring the owner's white models (outside Git) | Gemini | open | small items: good (approved by the owner); buildings next |
| #580 processed art packs | OpenCode | open (held) | needs work (the owner is not happy with the models) |
| #577 pack models in the game | OpenCode | ready (held) | not checked |

### Playtest jobs: one owner each
Details are in [PLAYTEST-1.md](PLAYTEST-1.md). **Nobody takes another owner's item.**

| Owner | Items, in this order |
|---|---|
| ChatGPT | 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 2.2, 2.8, 4.1, 4.2, 4.4, 4.5 |
| Gemini Code Night ([GEMINI.md](GEMINI.md)) | 2.5, 2.7, then the lights and signs part of 2.9, and 5.1 (the owner's models into the game) |
| Second Claude (starts later on 27 December) | 4.3, 2.6 |
| OpenCode, clean undo pull request | the undo part of 2.9 |
| Gemini chat 3 | 3.1, 3.2, 3.3, 3.4 |
| OpenCode | 2.1, 2.3, 2.4, 6.1 (main test city); and finishing its open pull requests above |
| Gemini chat 4 | brings the approved model files into the repo |
| Gemini chat 6 | target pictures and `docs/STYLE-B.md` |

**ChatGPT, read this: do your 13 playtest items above and nothing else.** This replaces the order in your scheduled prompt. Skip items that already have a pull request.

**A green test is not enough.** Proof is a picture from GitHub's picture run (rule above), from the main test city once it exists (item 6.1). Title: `[PT1-1.1][your name] what it is`. Nobody merges but the owner.

### Lighting
Done: V3-930 (#586) is merged.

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
