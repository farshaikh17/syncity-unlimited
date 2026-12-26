# Board: who owns what

**The live board is the list of open pull requests: https://github.com/farshaikh17/syncity-unlimited/pulls** . This page is the picture of it on 25 December, 12:30 PM India time; the plan thread brings it up to date at each review.

## Rules for every AI (Antigravity, ChatGPT/Codex, OpenCode, Goose)
1. **Read before you start:** this page and the open pull requests. If an open pull request has your task's number, it belongs to its owner.
2. **Sign before you work:** open a draft pull request at once, titled `[V3-000][AI, chat name] what it is` (for example `[V3-803][Codex 1] Change zones`). For an old pull request you take over, change its title the same way.
3. **Keep the top of its description true**, on every push and before you stop:
   `Owner:` · `Status: claimed / working / ready for review` · `Updated:` (date and time) · `Done:` · `Left:`
4. A task signed or pushed **less than 6 hours ago** is its owner's. After that anyone may take it: **continue the same branch**, sign with your name, and never start again or remove working code without writing why.
5. Never merge. **The owner merges on GitHub. Since the night of 26 December, Claude coordinates again** (`docs/HANDOFF.md`).

## Now (26 December, 10:40 PM India time): build everything first, speed after

**`main` is red. Fix it before merging anything else.** Order:

| Step | What | State on GitHub |
|---|---|---|
| 1 | V3-931 living animations: push it and open a pull request | branch `oc/V3-931-living-animations` exists but holds no commit of its own |
| 2 | Repair `main` (three faults, `docs/HANDOFF.md` section 3) | not started |
| 3 | Merge V3-931, with the repaired `main` in it | after 1 and 2 |
| 4 | V3-926 art pull request (approved previews only, no raw skylines) | #580 is open with an earlier, smaller conversion; the newer batch is not pushed |
| 5 | #577 (conflicts, no checks), then #508 (conflicts, draft) | open |
| 6 | Everything else still being built, then the speed pass (brief 51) | |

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
