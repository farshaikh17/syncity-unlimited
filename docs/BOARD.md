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

## Now (27 December, 12:40 AM India time): graphics first, speed after

`main` is green since #585. Only the owner merges. Every AI ends with `Ready to merge: <link>` or `Not ready: <why>`. Nobody takes a job listed for someone else.

### Who did what
**Rule:** each AI changes only its own row, in its own pull request. State: open (draft or unfinished), ready (marked ready for review), merged. Result: good, needs work, or not checked. Write "good" only when someone has checked it.

| Task or pull request | AI | State | Result |
|---|---|---|---|
| #585 repair `main` | OpenCode | merged | good (GitHub checks pass on `main`) |
| #508 | OpenCode 1 | open | not checked |
| #565 | OpenCode 1 | open | not checked |
| #574 | OpenCode 2 | open | not checked |
| #581 | OpenCode 2 | open | not checked |
| #583 V3-931 | OpenCode 3 | open | not checked |
| #586 V3-930 | OpenCode 3 | open | not checked |
| #547 | OpenCode 3 | open | not checked |
| #493 | OpenCode 4 | open | not checked |
| #497 | OpenCode 4 | open | not checked |
| #500 | OpenCode 4 | open | not checked |
| #506 | OpenCode 5 | ready | not checked |
| #507 | OpenCode 5 | ready | not checked |
| #509 | OpenCode 5 | ready | not checked |
| #510 | OpenCode 6 | open | not checked |
| #514 | OpenCode 6 | open | not checked |
| #459 | OpenCode 6 | open | not checked |
| #461 | OpenCode 7 | open | not checked |
| #463 | OpenCode 7 | open | not checked |
| #482 | OpenCode 7 | open | not checked |
| #548 | OpenCode 8 | open | not checked |
| #549 | OpenCode 8 | open | not checked |
| #554 | OpenCode 8 | open | not checked |
| #555 | OpenCode 9 | open | not checked |
| #556 | OpenCode 9 | open | not checked |
| #557 | OpenCode 9 | open | not checked |
| Art trial, Downtown kit (no pull request yet) | OpenCode 10 | open | not checked |
| #571 | OpenCode 11 | open | not checked |
| #575 | OpenCode 11 | open | not checked |
| #558 | OpenCode 12 | open | not checked |
| #561 | OpenCode 12 | open | not checked |
| Colouring the owner's white models (outside Git) | Gemini | open | small items: good (approved by the owner); buildings next |
| #580 processed art packs | OpenCode | open (held) | needs work (the owner is not happy with the models) |
| #577 pack models in the game | OpenCode | ready (held) | not checked |

### ChatGPT (every 2 hours; several jobs per run are fine, one pull request each)
1. PLAYTEST-1.md groups 1, 2, 3, then 4, in order.
2. Then what is left of the new menus (V3-880, brief 50), testing (`docs/TESTS.md`, nothing tested twice) and speed (brief 51, not what is in #571, #575, #558 or #561).

ChatGPT may make new branches and pull requests freely. It never merges. OpenCode is down to about 3 chats and finishes its open pull requests.

### Lighting
V3-930 is #586. Nobody else does lighting. It must not stop `tests/test_models.gd` from failing on a bad building.

### Speed list, for later
Far away: buildings as flat pictures. Middle distance: lighter 3D. Close up: full 3D. Approved by the owner.

### Held
- #580 and #577: processed models. Do not merge or close; wait for the art trial.
- #553, #562, #566: wait for the art trial.
- Goose is off. Antigravity is out of its weekly limit.

## Earlier plan (25 December, out of date; kept for history)
1. Technical tasks. 2. Testing (V3-881, register `docs/TESTS.md`). 3. Sample cities on every map (V3-882). Lists: `docs/briefs/45-antigravity-and-codex-online.md`.

## Technical: 6 left

| Task | What | Owner | Pull request | State |
|---|---|---|---|---|
| V3-702 | Ageing | ChatGPT | #456 | red |
| V3-707 | Cemeteries | ChatGPT | #458 | waits for #456 |
| V3-708 | Advisors with agendas | OpenCode 1 | #488 | unfinished |
| V3-705 | Waterfront | OpenCode 2 | | not started |
| V3-604 | Map views: water pollution, sewage, rubbish | OpenCode 3 | | not started |
| V3-800 | Guided run (brief 35) | OpenCode 4 | | not started |

Merged 25 December: V3-600, 603, 700/701, 703, 704, 709, 710, 711, 801, 802, 803, 883.

## Graphics and menus

| Task | What | Owner | State |
|---|---|---|---|
| Ground (brief 41) | #520 merged, the base | Antigravity | improve |
| V3-163 | Water and far views | Antigravity | next |
| V3-815 | Trees | Antigravity | after that; #503 is an earlier try |
| V3-880 | New menus (brief 50), light, dark and automatic | Antigravity builds; Gemini and the owner review | after the environment; design approved |

**On hold, the owner is finding these:** buildings, cars and props (V3-811, 813, 814, 816, 819, 135, 136, 147, 152, 155, 156, 168, 177, 178, 183, 409) and streets (V3-817). Keep open, do not work on them: #522, #525, #426, #447, #457, #455, #452.

Out of the first release: Indian festivals, monsoon, local trains, markets and other theme-specific things. Phones and Macs: plan only (brief 49).
