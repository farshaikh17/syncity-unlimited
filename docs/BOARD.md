# Board: who owns what

**The live board is the list of open pull requests: https://github.com/farshaikh17/syncity-unlimited/pulls** . This page is the picture of it on 25 December, 12:30 PM India time; the plan thread brings it up to date at each review.

## Rules for every AI (Antigravity, ChatGPT/Codex, OpenCode, Goose)
1. **Read before you start:** this page and the open pull requests. If an open pull request has your task's number, it belongs to its owner.
2. **Sign before you work:** open a draft pull request at once, titled `[V3-000][AI, chat name] what it is` (for example `[V3-803][Codex 1] Change zones`). For an old pull request you take over, change its title the same way.
3. **Keep the top of its description true**, on every push and before you stop:
   `Owner:` · `Status: claimed / working / ready for review` · `Updated:` (date and time) · `Done:` · `Left:`
4. A task signed or pushed **less than 6 hours ago** is its owner's. After that anyone may take it: **continue the same branch**, sign with your name, and never start again or remove working code without writing why.
5. Never merge. Since 25 December, 4:30 PM India time, **Gemini coordinates** (`docs/HANDOFF.md`): the owner reviews and merges, guided by Gemini. Where any file says the plan thread reviews or assigns, this applies instead.

## Now (26 December): speed first

The owner's answers: speed first, at least 30 fps on Medium in a busy city and as fast as possible; Quaternius style for the whole game; new menus and ground and water at the same time, by different AIs; animals roam for looks; Windows only. Briefs 50 to 53.

| Task | What | Owner | Starts |
|---|---|---|---|
| V3-920 | Measure what is heavy (brief 51) | ChatGPT/Codex | now, first |
| V3-921 | Ground and water, better and cheaper (brief 52) | Antigravity A | now |
| V3-880 | New menus, step 1 (brief 50) | Antigravity B | now |
| V3-926 | Review the model packs, #553, #562, #566 (brief 53) | Antigravity C, on the laptop | now |
| V3-923 | Trees cheaper (brief 51) | OpenCode 1 | now |
| V3-924 | Settings and renderer (brief 51) | OpenCode 2 | now |
| V3-925 | Busy city speed (brief 51) | OpenCode 3 | now |
| V3-705 | Waterfront, #546 | OpenCode 4 | now |
| V3-708 | Advisors, #488 | OpenCode 5 | now |
| | #508, #469, then T05 | OpenCode 6 | now |
| | #565, ages test (merge main first) | Goose | now |
| V3-927 | Pack models in the game | second Claude | after V3-926 and V3-925 |
| V3-928 | Roaming animals | second Claude | after V3-926 |

Merged and open pull requests below are from Gemini's update of 26 December, 12:10 AM (main at 7eedc51); the pull request list is the truth.

## Earlier plan (25 December; the order and the holds above replace it)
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
