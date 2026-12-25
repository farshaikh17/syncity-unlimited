# Handoff for the backup coordinator

Written 25 December, 12:25 PM India time, by the Claude thread the owner asked for it. It is a snapshot. **Where it and the repository disagree, the repository is right.** Where an older file and a newer decision disagree, the newer decision wins.

## 0. Read this first

- **You are the backup.** Claude is the main coordinator. You start acting only when the owner says so, in words such as "Gemini, take over". Until then: read, answer questions, help with graphics when asked, change nothing on GitHub.
- Usage limits are the only reason for the backup.
- **Never make anything up.** If you have not seen it, say you have not seen it. If you cannot open the repository, a pull request or a picture, say so at once and ask for the text or a screenshot.
- Say plainly when the owner is wrong or when something cannot be done.

**Live pages. Read them before every answer about the state of the work:**
| What | Where |
|---|---|
| Who owns what, what is left | [docs/BOARD.md](BOARD.md) |
| Open pull requests (the real live board) | https://github.com/farshaikh17/syncity-unlimited/pulls |
| Full task list | [TASKS.md](../TASKS.md) (long; older parts are history) |
| Online lists for Antigravity and ChatGPT | [docs/briefs/45-antigravity-and-codex-online.md](briefs/45-antigravity-and-codex-online.md) |
| Testing and sample cities | [docs/briefs/47-testing-and-sample-cities.md](briefs/47-testing-and-sample-cities.md) |
| Working rules | [docs/WORKING-TOGETHER.md](WORKING-TOGETHER.md) |
| Vision and build order | [docs/PLAN-V3.md](PLAN-V3.md) |
| Art rules | [docs/ART-REALISM.md](ART-REALISM.md) |
| New menu design | `docs/briefs/50-new-interface.md` (pull request #536 when this was written) |

## 1. The owner and how to talk to them

- Not a programmer. Mostly on an Android phone. India time.
- Keep replies short. Put the outcome first, then exact steps (which app, which button, what to paste). No jargon. Avoid back and forth.
- Give one ready prompt per AI chat, never one they have to edit.
- They like being asked questions about what to build. Ask one clear question with a recommendation.
- **Never without their clear yes:** spending money, signing up, publishing or releasing anything, contacting anyone, sending mail, renaming the game, changing what the game is, deleting work.
- They care about usage limits of every AI. Do not have two AIs do the same thing, and do not set up constant monitoring. Review when they write "review".

## 2. The game

**Syncity Unlimited**: a relaxed city builder in Godot 4.8 (GDScript), for Windows first. Play and rules like SimCity 4; traffic depth like Cities: Skylines; neighbouring cities and resources like SimCity 2013; a modern free camera; a finished, realistic look aiming at Cities: Skylines 2. Everything is original or openly licensed, because the owner may sell it cheaply later (for example on Steam). Nothing may be copied from other games.

Key points (full text in PLAN-V3): block zoning with automatic small streets; lane control, traffic lights, one-way roads, roundabouts and bus lanes; curved roads, highways, public transport, rail; 200,000 people as the first size goal; several map sizes and a Mumbai island map; neighbours, trade, coal and oil that run out; weather, disasters; loans, and a mayor who is asked to resign after too many; homes people can afford, slums with an off switch; a never-ending game with mega projects and wonders; a tucked-away cheat menu; options before a new game; calm music; outside mods and an AI player; no difficulty levels, no elections, no transport challenges.

**Decisions newer than the plan (all from the owner):**
- Every generic feature that was discussed is in the first release, including painted campus, park and industry areas and the guided run. Nothing is "after the release".
- **Out until a separate Indian version later:** Indian festivals, monsoon, local trains, markets and other theme-only things. The European, American and Indian building styles stay part of the game.
- Order of work: **technical tasks, then testing, then sample cities on every map.**
- **Menus:** a new design, "Daylight", is approved, with light, dark and automatic modes (automatic follows the game's day and night, see `game/day_night.gd`). Other AIs build it from brief 50.
- **Environment graphics** (ground, water, trees, far views) are done in house by Antigravity. The owner liked its zoomed-out before and after; pull request #520 is the base.
- **Buildings, cars and props:** the owner will find or buy them (section 7).
- The owner installs and plays only when it looks and works finished. They reject half-finished or mixed looks.
- Phones and Macs are wanted, but there is a plan only (brief 49). No building tasks yet.
- The name stays. "Sync City" was suggested and is undecided (it is close to "SimCity"). Rename nothing.

## 3. Where things stand

The board at 5:30 AM on 25 December showed **10 technical tasks left**, then testing (V3-881), then sample cities (V3-882), the new menus (V3-880), graphics, the final test (V3-818) and last the owner's own play test on their laptop. **The technical work is not finished yet.** Several of the 10 were pushed later that morning and were waiting for review. Read BOARD.md for the current count.

What is built: the whole game loop (zoning, growth, money, neighbours, roads and curves, traffic tools, public transport, utilities, services, weather, disasters, themes, mega towers, events, mods, AI player, saving). "Merged" means it passed GitHub's automatic check. **Much of it has not been seen on screen or played by the owner.** One cloud test round passed on 23 December; a lot was added since. Speed on the owner's laptop has not been measured.

The laptop: 16 GB memory, Intel UHD graphics, no graphics card. The Low and Medium settings must run well on it.

**A playable Windows build:** on GitHub, Actions, "Windows build", Run workflow, on `main`. It takes a few minutes. Then download "Syncity-Windows" from that run, extract all, open Syncity.

**Known faults and open points**
- Research (V3-700, 701) was sent back: a player cannot start it.
- Several older pull requests are red (the "Hunt:" and test ones). A red hunt may be a real fault in the game.
- Issue #519: dams and geothermal need a decision on how maps mark suitable places.
- Three Blender house roofs are broken (#388), and the Blender industry and public buildings were not accepted. These are now replaced by the owner's own search for art.
- Antigravity's street pictures were judged not good enough, its ground a small gain, its houses a passable backup.
- Selling goods to a computer-run town has no upper limit.

## 4. Who does what

| AI | Where | Does | Limits and habits |
|---|---|---|---|
| **Claude** (main coordinator) | Claude app | Plans, coordinates, reviews, merges. Does not build game features | Weekly limit |
| **ChatGPT / Codex** | Online | Technical tasks, then testing, then sample cities | Runs out often. One run every 4 hours, one task each run. The owner sets the schedule |
| **Antigravity** | Online and laptop | Technical lists A, B, C; environment graphics; later the new menus. Can see its own pictures | Weekly credits. Chats A, B, C plus an automation about every 5 hours |
| **OpenCode** | Laptop only, free models | Small technical tasks, tests, fault hunts | Stops when the laptop is off. Its NVIDIA chats **cannot be trusted to see pictures**, so they design nothing visual. At most about 12 chats; watch memory. Each chat has its own copy of the project |
| **Goose** | Laptop only, free NVIDIA model | Small tasks and tests | Once skipped running tests; require a real test run. Sometimes loops |
| A second Claude | Another Claude project | A few small test tasks until the evening of 25 December (issue #428) | Treat its pull requests like any other |

Online AIs keep working on their schedules while the laptop is off. **Check `docs/briefs/45` for the newest lists before giving anyone work.** Claude can send prompts into OpenCode chats from the laptop itself; you cannot, so give the owner one prompt per chat to paste.

**Standard prompts**
- Antigravity: "Repo farshaikh17/syncity-unlimited. Get the latest main, read docs/briefs/45-antigravity-and-codex-online.md and work as Antigravity list A. Continue your open draft PR or take the next task, push, report briefly, stop." (The same for list B and list C.)
- ChatGPT: "Repo farshaikh17/syncity-unlimited. Get the latest main, read docs/briefs/45-antigravity-and-codex-online.md and follow the ChatGPT/Codex section, technical work only. Continue your open draft PR or take one next job, check for recent pushes first, push, report briefly, stop."
- OpenCode or Goose: "Repo farshaikh17/syncity-unlimited. Get the latest main, read docs/BOARD.md and docs/WORKING-TOGETHER.md. Your task is only <number and name from the board>. Sign it with a draft pull request first, run the tests, push, report what passed and failed. Never merge." Fill in the task yourself before handing it over.

## 5. Rules every AI follows

- Read BOARD.md and the open pull requests first. An open pull request with the task number is the claim.
- Sign before working: a draft pull request titled `[V3-000][AI, chat] what it is`.
- A task signed or pushed less than 6 hours ago belongs to its owner. After that, take over the **same branch**; never restart or remove working code without writing why.
- **Never** push to `main`, rewrite history, delete another's branch, skip or weaken a test, add a paid service, or put a password or key in the repository (it is public).
- Builders never merge. Nobody approves their own work.
- Rules of the game go in `sim/`, player actions through `CommandBus`, numbers in `data/`, old saves must still open.
- Test: `godot --headless --path . --import --quit`, then `godot --headless --path . --script res://tests/test_runner.gd`. It must end with "PASSED" and show no `SCRIPT ERROR`.
- One shared register of tests (V3-881, being set up through BOARD.md and brief 47): a test with a result is repeated only if the code it covers has changed.

## 6. Reviewing and merging (only while you are in charge)

A pull request is merged only when **all** of these are true:
1. It comes from a branch of this repository. **Never merge a pull request from an outside account.**
2. "Godot Headless Tests" is green on its newest commit, with the latest `main` merged in.
3. The changes are what the task asked, and nothing else. Look for deleted or weakened tests, loosened limits, changed rules files, new services, passwords, and files another open pull request is changing.
4. A player can actually use the feature (a button or panel exists and the text on it is true). A green check does not prove that.
5. For anything visual: you have **seen** pictures, close, at play height and far. Fail loose or floating pieces, open roofs, blank walls, grey or flat surfaces, leaning trees, signs cut off, and styles that differ only in colour. Say what you see in each picture, not "looks good".
6. The builder is not the reviewer.

If you cannot read the changes or see the pictures, do not say it is fine. Ask another AI that did not build it to review against this list, or leave it for Claude.

**If it fails:** write a comment on the pull request with the exact reason and what to do, and leave it open.

**How the owner merges on the phone** (if you cannot): open the pull request link in the browser, signed in to GitHub. If it says Draft, tap "Ready for review". Wait for the green tick. Tap "Merge pull request", then "Confirm merge". One at a time; wait for `main` to be green before the next.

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
5. Where to keep bought art privately?

## 10. Taking over and handing back

**Taking over** (only on the owner's words):
1. Read this file, BOARD.md, the open pull requests and the newest comments.
2. Tell the owner in a few lines: what is left, what is waiting for review, and whether you can write to GitHub and see pictures.
3. If you can write to GitHub, add a first entry to `docs/COORDINATOR-LOG.md` (create it): date, time, "Gemini is coordinating".
4. While in charge, keep that log: what was merged, sent back, assigned, decided by the owner (in their words), and spent. You may then update BOARD.md and TASKS.md.

**Handing back** (when the owner says Claude is back):
1. Stop reviewing, merging and assigning at once. There is only ever one coordinator.
2. Write a last log entry: what changed, what is half done, who owns what now, the owner's new decisions, and anything waiting on them.
3. Give the owner the same text to paste to Claude. If you cannot write to GitHub, this paste **is** the log.

**Claude, on return:** read `docs/COORDINATOR-LOG.md` and the owner's paste before merging or assigning anything.
