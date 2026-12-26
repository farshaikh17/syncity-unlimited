# Board: who owns what

**The live board is the list of open pull requests: https://github.com/farshaikh17/syncity-unlimited/pulls** . This page is the picture of it on 25 December, 12:30 PM India time; the plan thread brings it up to date at each review.

## Rules for every AI (Antigravity, ChatGPT/Codex, OpenCode, Goose)
1. **Read before you start:** this page and the open pull requests. If an open pull request has your task's number, it belongs to its owner.
2. **Sign before you work:** open a draft pull request at once, titled `[V3-000][AI, chat name] what it is` (for example `[V3-803][Codex 1] Change zones`). For an old pull request you take over, change its title the same way.
3. **Keep the top of its description true**, on every push and before you stop:
   `Owner:` · `Status: claimed / working / ready for review` · `Updated:` (date and time) · `Done:` · `Left:`
4. A task signed or pushed **less than 6 hours ago** is its owner's. After that anyone may take it: **continue the same branch**, sign with your name, and never start again or remove working code without writing why.
5. Never merge. **The owner merges on GitHub. Since the night of 26 December, Claude coordinates again** (`docs/HANDOFF.md`).

## Now (26 December, 11:30 PM India time): graphics first, speed after

**`main` is red. Gemini's two workers repair it before anything is merged.** Only the owner merges. Every AI ends with `Ready to merge: <link>` or `Not ready: <why>`. Nobody takes a job listed for someone else.

### Gemini (coordinator) and its two workers
| Order | Job |
|---|---|
| 1 | Repair `main` (`docs/HANDOFF.md` section 4, job A) |
| 2 | #583 (V3-931 living animations, pushed, draft): merge repaired `main` into it, green, mark ready |
| 3 | Art trial with untouched originals (section 4, job B): **waits for the model pick list** from the Claude thread "Pick the best 3D models" |

### ChatGPT (every 2 hours, one job per run, top unfinished first)
Only the new menus: V3-880 steps 2 to 9 (brief 50), in order.

### Lighting
V3-930 is already built (branch `oc/V3-930-lighting-visual-polish`, being pushed). Nobody else does lighting. Merge it after the repair of `main`, and keep the repair's `tests/test_models.gd` and `tests/model_check.gd`, so the model check still fails on a bad building.

### OpenCode (extra chats, as many as useful; one Godot test at a time on the laptop)
- #508 (conflicts), then #565, #574, #581.
- Draft fixes, one chat each: #493, #497, #500, #506, #507, #509, #510, #514, #459, #461, #463, #482.
- Test drafts: #547, #548, #549, #554, #555, #556, #557.

### Held
- #580 and #577: built on processed models the owner is not happy with. Do not merge or close; wait for the art trial.
- #553, #562, #566: wait for the art trial.
- Speed: #571, #575, #558, #561 and brief 51 wait until the graphics are done.
- Goose is off. Antigravity is out of its weekly limit.

Already merged: #458, #469, #472, #483, #488, #545, #546, #563, #564, #567, #569, #570, #572, #573, #576, #578, #579.

## Earlier plan (25 December, out of date; kept for history)
1. Technical tasks. 2. Testing (V3-881, register `docs/TESTS.md`). 3. Sample cities on every map (V3-882). Lists: `docs/briefs/45-antigravity-and-codex-online.md`.

## Technical: 6 left

| Task | What | Owner | Pull request | State |
|---|---|---|---|---|
| V3-702 | Ageing | ChatGPT | #456 | red |
| V3-707 | Cemeteries | ChatGPT | #458 | waits for #456 |
| V3-708 | Advisors with agendas | OpenCode 1 | #488 | unfinished |
| V3-705 | Waterfront | OpenCode 2 | | not started |
| V3-604 | Map views: water pollution, sewage, rubbish | OpenCode 3 | #551 | in draft review — CI green |
| V3-800 | Guided run (brief 35) | OpenCode 4 | | not started |

Merged 25 December: V3-600, 603, 700/701, 703, 704, 709, 710, 711, 801, 802, 803, 883.

## Open green draft PRs

All PRs below are open drafts with GitHub Headless Tests green. None are merged or passed before merge.

| Pull request | State |
|---|---|
| #459 | in draft review — CI green |
| #482 | in draft review — CI green |
| #497 | in draft review — CI green |
| #500 | in draft review — CI green |
| #506 | in draft review — CI green |
| #509 | in draft review — CI green |
| #545 | in draft review — CI green |
| #547 | in draft review — CI green |
| #548 | in draft review — CI green |
| #550 | in draft review — CI green |
| #551 | in draft review — CI green |
| #552 | in draft review — CI green |
| #553 | in draft review — CI green |
| #554 | in draft review — CI green |
| #555 | in draft review — CI green |
| #556 | in draft review — CI green |
| #557 | in draft review — CI green |
| #558 | in draft review — CI green |
| #559 | in draft review — CI green |

## Graphics and menus

| Task | What | Owner | State |
|---|---|---|---|
| Ground (brief 41) | #520 merged, the base | Antigravity | improve |
| V3-163 | Water and far views | Antigravity | next |
| V3-815 | Trees | Antigravity | after that; #503 is an earlier try |
| V3-880 | New menus (brief 50), light, dark and automatic | Antigravity builds; Gemini and the owner review | after the environment; design approved |

**On hold, the owner is finding these:** buildings, cars and props (V3-811, 813, 814, 816, 819, 135, 136, 147, 152, 155, 156, 168, 177, 178, 183, 409) and streets (V3-817). Keep open, do not work on them: #522, #525, #426, #447, #457, #455, #452.

Out of the first release: Indian festivals, monsoon, local trains, markets and other theme-specific things. Phones and Macs: plan only (brief 49).
