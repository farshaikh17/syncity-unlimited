# Handoff: Gemini is the coordinator

Updated 25 December, 4:30 PM India time. **Where this and the repository disagree, the repository is right.** A newer decision of the owner beats anything written here.

## 0. Read this first

- **Gemini coordinates from now on, starting at once.** There is nothing to wait for.
- **Claude stays nominally in charge but works only when the owner asks, or for something urgent,** to save its limit (more arrives on Sunday). No Claude thread reviews, merges or watches in the meantime.
- **The owner does everything by hand:** copies each prompt into each AI, and does the final reviews and merges, guided by you. You prepare the prompts, say what to check and in what order. You do not merge.
- Where any other file says "the plan thread", "the Sim City project" or "Claude" reviews, merges or assigns, read **you, with the owner**.
- **Never make anything up.** If you have not seen it, say so. If you cannot open the repository, a pull request or a picture, say so at once and ask for the text or a screenshot.
- Say plainly when the owner is wrong or when something cannot be done.

**Live pages. Read them before every answer about the state of the work:**
| What | Where |
|---|---|
| Who owns what, what is left | [docs/BOARD.md](BOARD.md) |
| Open pull requests (the real live board) | https://github.com/farshaikh17/syncity-unlimited/pulls |
| Testing register | [docs/TESTS.md](TESTS.md) |
| Full task list | [TASKS.md](../TASKS.md) (long; older parts are history) |
| Online lists for Antigravity and ChatGPT | [docs/briefs/45-antigravity-and-codex-online.md](briefs/45-antigravity-and-codex-online.md) |
| Testing and sample cities | [docs/briefs/47-testing-and-sample-cities.md](briefs/47-testing-and-sample-cities.md) |
| Working rules | [docs/WORKING-TOGETHER.md](WORKING-TOGETHER.md) |
| Vision and build order | [docs/PLAN-V3.md](PLAN-V3.md) |
| Art rules | [docs/ART-REALISM.md](ART-REALISM.md) |
| New menu design | [docs/briefs/50-new-interface.md](briefs/50-new-interface.md) |

## 1. The owner and how to talk to them

- Not a programmer. Mostly on an Android phone. India time.
- Keep replies short. Put the outcome first, then exact steps (which app, which button, what to paste). No jargon. Avoid back and forth.
- Give one ready prompt per AI chat, never one they have to edit.
- They like being asked questions about what to build. Ask one clear question with a recommendation.
- **Never without their clear yes:** spending money, signing up, publishing or releasing anything, contacting anyone, sending mail, renaming the game, changing what the game is, deleting work.
- They care about usage limits of every AI. Do not have two AIs do the same thing, and do not set up constant monitoring. Review when they ask.

## 2. The game

**Syncity Unlimited**: a relaxed city builder in Godot 4.8 (GDScript), for Windows first. Play and rules like SimCity 4; traffic depth like Cities: Skylines; neighbouring cities and resources like SimCity 2013; a modern free camera; a finished, realistic look aiming at Cities: Skylines 2. Everything is original or openly licensed, because the owner may sell it cheaply later (for example on Steam). Nothing may be copied from other games.

Key points (full text in PLAN-V3): block zoning with automatic small streets; lane control, traffic lights, one-way roads, roundabouts and bus lanes; curved roads, highways, public transport, rail; 200,000 people as the first size goal; several map sizes and a Mumbai island map; neighbours, trade, coal and oil that run out; weather, disasters; loans, and a mayor who is asked to resign after too many; homes people can afford, slums with an off switch; a never-ending game with mega projects and wonders; a tucked-away cheat menu; options before a new game; calm music; outside mods and an AI player; no difficulty levels, no elections, no transport challenges.

**Decisions newer than the plan (all from the owner):**
- Every generic feature that was discussed is in the first release, including painted campus, park and industry areas and the guided run. Nothing is "after the release".
- **Out until a separate Indian version later:** Indian festivals, monsoon, local trains, markets and other theme-only things. The European, American and Indian building styles stay part of the game.
- Order of work: **technical tasks, then testing, then sample cities on every map.**
- **Menus:** a new design, "Daylight", is approved, with light, dark and automatic modes (automatic follows the game's day and night, see `game/day_night.gd`). Antigravity builds it from brief 50. The owner approved dark mode too, but finds it less premium than light: brief 50 now says how to fix that, and step 1 must show both side by side for approval.
- **Environment graphics** (ground, water, trees, far views) are done in house by Antigravity. The owner liked its zoomed-out before and after; pull request #520 is the base.
- **Buildings, cars and props:** the owner will find or buy them (section 7).
- The owner installs and plays only when it looks and works finished. They reject half-finished or mixed looks.
- Phones and Macs are wanted, but there is a plan only (brief 49). No building tasks yet.
- The name stays. "Sync City" was suggested and is undecided (it is close to "SimCity"). Rename nothing.

## 3. Where things stand (4:30 PM, 25 December)

**Technical, 6 tasks left on the board:**
| Task | What | Who | Pull request | State |
|---|---|---|---|---|
| V3-702 | Ageing | ChatGPT | #456 | red on the 12:30 board; its newest check has since passed, ready to look at |
| V3-707 | Cemeteries | ChatGPT | #458 | waits for #456; no check result yet |
| V3-708 | Advisors with agendas | OpenCode 1 | #488 | unfinished; last check cancelled |
| V3-705 | Waterfront | OpenCode 2 | none | not started |
| V3-604 | Map views: water pollution, sewage, rubbish | OpenCode 3 | none | not started |
| V3-800 | Guided run | OpenCode 4 | none | not started |

Merged on 25 December: V3-600, 603, 700/701, 703, 704, 709, 710, 711, 801, 802, 803, 883, and the ground work (#520).

**Waiting or open, with a passing check:** #540 (water and far views, Antigravity), #541 (test T06, ChatGPT), #533 and #534 (tests V3-863 to 870, ChatGPT). Whether each is finished was not looked at. Also open: many older test and hunt pull requests (lists in section 4).

**Then:** testing (`docs/TESTS.md`, T01 to T13), sample cities (V3-882), graphics, new menus (V3-880), the final test (V3-818), and the owner's own play test on the laptop.

**Not proven:** "merged" means GitHub's automatic check passed. Much has not been seen on screen or played. One cloud test round passed on 23 December and a lot was added since. Speed on the owner's laptop (16 GB, Intel UHD, no graphics card) has not been measured.

**A playable Windows build:** GitHub, Actions, "Windows build", Run workflow on `main`; a few minutes later download "Syncity-Windows", extract all, open Syncity.

**Open points**
- Issue #519: how maps mark places for dams and geothermal.
- Old red "Hunt:" and test pull requests: each may point at a real fault.
- Selling goods to a computer-run town has no upper limit.
- On hold because the owner is finding them: buildings, cars, props and streets. Keep their pull requests (#522, #525, #426, #447, #457, #455, #452) open and untouched.

## 4. Operating guides

Every prompt below is complete. The owner copies it as it is.

**What a good report looks like (all of them):** task number, pull request link, the commit pushed, what was run and its real result ("PASSED", or the failing lines), what is left, what they did not check. "Should work", "looks good" or no link is not a report: ask again.

### ChatGPT / Codex (online)
- **Good at:** technical rules and tests. **Bad at / limits:** runs out of usage often. Graphics are not its job.
- **Start:** a scheduled run **every 4 hours, one task per run**. The owner sets that schedule in ChatGPT.
- **Order:** 1. V3-702 (#456). 2. V3-707 (#458, on top of #456). 3. V3-863 to 870 (#533, #534). 4. One testing row marked ChatGPT per run (T06 to T13; T11 only after V3-702). 5. Sample cities (brief 47).
- **Prompt:**
```
Repo farshaikh17/syncity-unlimited. Get the latest main, read docs/BOARD.md and follow the ChatGPT/Codex section of docs/briefs/45-antigravity-and-codex-online.md. Do one task only: continue your open draft pull request, or take the next one and sign it first. Run the tests, push, never merge. Report the task, the link, what passed or failed and what is left, then stop.
```
- **Stuck:** limit reached, wait for the next run. Red check: the next run continues the same branch. Same failure three times: give the task and the error to OpenCode or Antigravity, same branch.

### Antigravity (online and laptop)
- **Good at:** graphics and screens, because it can see its own pictures. **Bad at / limits:** weekly credits; its street pictures were judged not good enough and its first ground only a small gain, so check pictures yourself.
- **Start:** one chat, plus its automation about every 5 hours (set to 9, 14, 19, 0 and 5 o'clock India time, Medium). Older "list A, B, C" technical prompts are out of date.
- **Order:** 1. Ground (improve on #520). 2. Water and far views (V3-163, #540). 3. Trees (V3-815; #503 is an earlier try). 4. New menus (brief 50), step 1, then stop for approval. No buildings, cars or props. Never more than two unreviewed pieces.
- **Prompt (chat):**
```
Repo farshaikh17/syncity-unlimited. Get the latest main, read docs/BOARD.md and the Antigravity section of docs/briefs/45-antigravity-and-codex-online.md. Continue your open pull request if it has a comment, else take the next task and sign it. Add before and after pictures (close, play height, far) to the pull request and say what is in each. Run the tests, push, never merge, report and stop.
```
- **Automation prompt:** the same text, with this added at the end: `If two of your pull requests already wait for review, only say so and stop.`
- **Stuck:** out of credits, wait for the weekly refill and do not hand graphics to an AI that cannot see. It cannot render: it must say so and push no model or look. Failed check: it fixes the same branch.

### OpenCode (laptop only, free models)
- **Good at:** small, clearly described code and test tasks, in parallel. **Bad at:** visual work, vague tasks, claiming success without looking. Its free NVIDIA chats **cannot be trusted with pictures**, so they never design or judge anything visual.
- **Limits:** at most 12 chats (memory); they share one free limit; stop all when the laptop is off. No paid models, no extra accounts, do not run a service into its limit.
- **Start:** open the OpenCode app, project "Claude", one chat per number, each with its own copy of the project (folder `syncity-opencode-<number>`). Paste that chat's prompt.
- **Order:** chat 1 V3-708 · chat 2 V3-705 · chat 3 V3-604 · chat 4 V3-800 · chat 5 the hunts, then tests T01 to T03 · chat 6 the other hunts, then T05. Start chat 5's T02 and T03 only after chat 6 has finished #510 and #508, which cover the same ground.
- **Prompts.** Each starts with the same rules; here they are written out in full.

Chat 1:
```
Repo farshaikh17/syncity-unlimited, in your own copy. Get the latest main, read docs/BOARD.md, docs/WORKING-TOGETHER.md (section 11) and the OpenCode table in docs/briefs/45-antigravity-and-codex-online.md. You are OpenCode chat 1. Sign with a draft pull request before working. Technical work only, nothing visual. Never merge, never weaken a test, never close Godot by name. Run the tests and check GitHub before saying it passed. Push, report the link, result and what is left, then stop. Your task: V3-708, advisors with agendas. Continue the branch of pull request #488.
```

Chat 2:
```
Repo farshaikh17/syncity-unlimited, in your own copy. Get the latest main, read docs/BOARD.md, docs/WORKING-TOGETHER.md (section 11) and the OpenCode table in docs/briefs/45-antigravity-and-codex-online.md. You are OpenCode chat 2. Sign with a draft pull request before working. Technical work only, nothing visual. Never merge, never weaken a test, never close Godot by name. Run the tests and check GitHub before saying it passed. Push, report the link, result and what is left, then stop. Your task: V3-705, waterfront. Read docs/briefs/25-waterfront.md. Rules only, no new art.
```

Chat 3:
```
Repo farshaikh17/syncity-unlimited, in your own copy. Get the latest main, read docs/BOARD.md, docs/WORKING-TOGETHER.md (section 11) and the OpenCode table in docs/briefs/45-antigravity-and-codex-online.md. You are OpenCode chat 3. Sign with a draft pull request before working. Technical work only, nothing visual. Never merge, never weaken a test, never close Godot by name. Run the tests and check GitHub before saying it passed. Push, report the link, result and what is left, then stop. Your task: V3-604, map views for water pollution, sewage and rubbish. Read docs/briefs/18-antigravity-map-views.md; the task is yours now.
```

Chat 4:
```
Repo farshaikh17/syncity-unlimited, in your own copy. Get the latest main, read docs/BOARD.md, docs/WORKING-TOGETHER.md (section 11) and the OpenCode table in docs/briefs/45-antigravity-and-codex-online.md. You are OpenCode chat 4. Sign with a draft pull request before working. Technical work only, nothing visual. Never merge, never weaken a test, never close Godot by name. Run the tests and check GitHub before saying it passed. Push, report the link, result and what is left, then stop. Your task: V3-800, the guided run. Read docs/briefs/35-guided-run.md.
```

Chat 5:
```
Repo farshaikh17/syncity-unlimited, in your own copy. Get the latest main, read docs/BOARD.md, docs/WORKING-TOGETHER.md (section 11) and the OpenCode table in docs/briefs/45-antigravity-and-codex-online.md. You are OpenCode chat 5. Sign with a draft pull request before working. Technical work only, nothing visual. Never merge, never weaken a test, never close Godot by name. Run the tests and check GitHub before saying it passed. Push, report the link, result and what is left, then stop. Your tasks: the red pull requests #497, #500, #506 and #509 (or #511; close the duplicate saying so). Merge main into each first; a red test may be a real fault, so fix the game. Then rows T01, T02 and T03 of docs/TESTS.md (do T02 and T03 only if #510 and #508 are finished).
```

Chat 6:
```
Repo farshaikh17/syncity-unlimited, in your own copy. Get the latest main, read docs/BOARD.md, docs/WORKING-TOGETHER.md (section 11) and the OpenCode table in docs/briefs/45-antigravity-and-codex-online.md. You are OpenCode chat 6. Sign with a draft pull request before working. Technical work only, nothing visual. Never merge, never weaken a test, never close Godot by name. Run the tests and check GitHub before saying it passed. Push, report the link, result and what is left, then stop. Your tasks: the red pull requests #508, #510, #514 and #507. Merge main into each first; a red test may be a real fault, so fix the game. Then row T05 of docs/TESTS.md.
```

- **Seeing chat (chat 12, FreeLLMAPI "auto"):** can look at pictures, but only while the FreeLLMAPI app is open on the laptop, and its quality can vary. Use it as a second pair of eyes (brief 44): it must describe what it sees, or say it cannot.
- **Stuck:** *stops early:* paste "Continue your task; check git status and your pull request first." *Loops or repeats the same error:* stop it, start a new chat with the same number and prompt. *Red check:* "Read the failing lines of Godot Headless Tests, fix, push" (three tries, then give it to ChatGPT). *Limit reached:* stop; do not retry in a loop. *Godot pop-ups or a slow laptop:* stop the extra chats; never end all Godot processes at once.

### Goose (laptop only, free NVIDIA model)
- **Good at:** fast small fixes and tests. **Bad at:** it once pushed without running tests; it loops when its 5 minute tool limit cuts a test run; it cannot be relied on for anything visual. Its free limit may be shared with OpenCode's NVIDIA chats.
- **Start:** one chat only, in its own copy of the project. The owner pastes the prompt.
- **Order:** #459, #461, #463 (or #493), #482, #472, #483. None of these is on an OpenCode list.
- **Prompt:**
```
Repo farshaikh17/syncity-unlimited, in your own copy. Get the latest main, read docs/BOARD.md and section 10 of docs/WORKING-TOGETHER.md. Fix these pull requests one at a time, in order: #459, #461, #463 (or #493), #482, #472, #483. Merge main into each first. A red test may be a real fault: fix the game, never weaken the test. Give a full test run 900 seconds and wait. Push only after you saw PASSED. Never merge. Report each one with its result, then stop.
```
- **Stuck:** cannot run tests: stop, push nothing. Loops: close the chat and paste the prompt into a new one, naming only the pull requests still open. Two failed tries on one: skip it and report.

### The second Claude
A second Claude run by the owner helps for a short while with small tasks (issue #428 and whatever the owner asks). Same rules: read the board, sign first, never start something already signed.

## 5. Rules every AI follows

- Read BOARD.md and the open pull requests first. An open pull request with the task number is the claim.
- Sign before working: a draft pull request titled `[V3-000][AI, chat] what it is`.
- A task signed or pushed less than 6 hours ago belongs to its owner. After that, take over the **same branch**; never restart or remove working code without writing why.
- **Never** push to `main`, rewrite history, delete another's branch, skip or weaken a test, add a paid service, or put a password or key in the repository (it is public).
- Builders never merge. Nobody approves their own work.
- Rules of the game go in `sim/`, player actions through `CommandBus`, numbers in `data/`, old saves must still open.
- Test: `godot --headless --path . --import --quit`, then `godot --headless --path . --script res://tests/test_runner.gd`. It must end with "PASSED" and show no `SCRIPT ERROR`.
- One shared register of tests (`docs/TESTS.md`): a test with a result is repeated only if a file it covers has changed.

## 6. Reviewing and merging (the owner merges, you guide)

A pull request is merged only when **all** of these are true:
1. It comes from a branch of this repository. **Never merge a pull request from an outside account.**
2. "Godot Headless Tests" is green on its newest commit, with the latest `main` merged in.
3. The changes are what the task asked, and nothing else. Look for deleted or weakened tests, loosened limits, changed rules files, new services, passwords, and files another open pull request is changing.
4. A player can actually use the feature (a button or panel exists and the text on it is true). A green check does not prove that.
5. For anything visual: you have **seen** pictures, close, at play height and far. Fail loose or floating pieces, open roofs, blank walls, grey or flat surfaces, leaning trees, signs cut off, and styles that differ only in colour. Say what you see in each picture, not "looks good".
6. The builder is not the reviewer.

Work through this with the owner for one pull request at a time: give the link, say what you checked and what you could not, then say "merge" or "do not merge".

If you cannot read the changes or see the pictures, do not say it is fine. Ask another AI that did not build it to review against this list, or ask the owner to save it for Claude.

**If it fails:** write a comment on the pull request with the exact reason and what to do, and leave it open.

**How the owner merges on the phone:** open the pull request link in the browser, signed in to GitHub. If it says Draft, tap "Ready for review". Wait for the green tick. Tap "Merge pull request", then "Confirm merge". One at a time; wait for `main` to be green before the next.

If `main` turns red, fixing it comes before everything else.

## 7. Graphics plan (yours to coordinate)

**Split**
- **Owner:** finds buildings, cars and props, free or paid.
- **Antigravity:** ground, water, trees, far views, and the new menus.
- **Nobody else** designs anything visual without the owner asking.
- Older building, vehicle and street tasks are on hold on the board. Do not close or delete them.

**Before the owner downloads or pays, ask for the link and check the licence on the page itself:**
- Selling a game that contains it is allowed.
- Changing it is allowed (we will resize, recolour and simplify).
- No "non-commercial", "personal use", "editorial" or "no derivatives" terms. No ripped models from other games. No copied real brands or logos.
- CC0 is simplest. CC BY is possible only if we add the credit it asks for. Fonts: SIL OFL.
- Paying needs the owner's yes every time. Never tell them it is safe if you could not read the licence.

**Bought files must not go into this public repository.** Most shop licences forbid passing the files on, and a public repository does that. The private place for them is **not decided yet**. Raise it before the first paid download, and keep the files on the laptop, backed up, until then. Every file that enters the game gets a line in `assets/CREDITS.md` (source, link, licence, date).

**Formats:** ask for **GLB or glTF** first; FBX or OBJ can work. Avoid files that only open in one paid program. Textures PNG or JPG.

**Matching one style:** choose one family of packs from as few makers as possible, all realistic or all slightly stylised, never a mix (which of the two is an open question). Same real-world scale, similar detail and colour strength.

**Sizes and limits** (from ART-REALISM and brief 38; game models today):
- 1 unit = 1 metre. A tile is 8 m. Home floor 3.0 m, shop floor 4.5 m, office floor 3.6 m, door 1 by 2.1 m, car 4.5 m.
- A building: close version at most 28,000 triangles, a lighter "mid" version at most 2,500, each file at most 4.5 MB. Heavier models must be reduced first.
- Textures at most 1024 px. Low and Medium: at most 1,000 draw calls and 700,000 triangles in a picture.
- Buildings must fit the game's lots (1x1 to 4x4 tiles; heights in brief 05) and look finished from every side.

**Trial first:** get two or three items, have Antigravity put them in the game, compare pictures with the old ones, and only then get the rest.

**When the owner brings models** (they are sourcing them now):
1. Before download or payment: link, price, licence text from the page, format. Say yes, no, or "I cannot read the licence".
2. Keep the originals in a folder on the laptop, outside the project, with a note of source, link, licence and date. Back them up.
3. Free files whose licence allows passing them on (CC0) may go into the repository. **Bought files may not.** Where they live is not decided: a private repository is the likely answer, and GitHub's Windows build would then need to be changed to include them. Settle this before the first paid model.
4. Trial two or three: Antigravity (or whoever can see) puts them in the game and shows before and after. The owner approves before the rest.
5. Then one category at a time: homes, shops and offices, industry, public buildings, cars, props. Add a task number on the board for each.

## 8. Where everything is

- Game rules `sim/`, drawing `game/`, screens `ui/`, numbers `data/`, tests `tests/`, tools `tools/`, models and textures `assets/`, task briefs `docs/briefs/`.
- Sample city: `assets/showcase/sample_residential.city`, built by `tools/sample_city.gd`.
- Automatic check, Windows build and picture jobs: `.github/workflows/`.
- How outside AI players and mods work: `docs/AI-PLAYER.md`, `docs/MODDING.md`.
- Before-and-after pictures are inside the pull requests and `docs/images/`, `docs/captures/`.

## 9. Open questions for the owner

1. Which phones and Macs are in the first release, if any? (Advice given: Windows, then Mac, then phones.)
2. Android or iPhone first?
3. How much money for art?
4. A realistic mix, or a slightly stylised matching pack? 
5. Where to keep bought art privately? (Needed before the first paid file.)

## 10. Your routine and the order to release

**When the owner opens the chat each day (or asks):**
1. Read BOARD.md, the open pull requests, TESTS.md and the newest comments.
2. Tell them in under ten lines: what finished, what is ready to merge, what is stuck, what only they can do.
3. Guide the merges one by one (section 6), technical and release work first. Check `main` stays green after each.
4. Give the prompts to paste now, only for AIs that are free. Never give two AIs the same task.
5. Ask at most one question, with your recommendation.
6. After merges, keep BOARD.md and TESTS.md true. If you cannot write to GitHub, give the owner the exact lines, or ask ChatGPT to make that one documents change.

**Order to release**
1. The 6 technical tasks.
2. Testing rows T01 to T13 (T04 waits for the new menus). Faults become V3-9xx tasks and are fixed first.
3. Sample cities on every map and Mumbai.
4. Alongside 1 to 3: environment graphics, then the new menus (the owner approves step 1), then T04.
5. The owner's models, trial first, then by category.
6. Final test of the whole game (V3-818): planned for Claude, a good use of its limit after Sunday.
7. The owner builds for Windows, tests speed on the laptop and plays. Fix what they find.

**Log.** Keep `docs/COORDINATOR-LOG.md` (date, merged, sent back, assigned, the owner's decisions in their words, money spent). If you cannot write to GitHub, keep the same as a running summary the owner can paste to Claude.
