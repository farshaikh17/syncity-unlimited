# Handoff: how the project is coordinated

Updated 26 December, 10:40 PM India time. **Where this and the repository disagree, the repository is right.** A newer decision of the owner beats anything written here.

## 0. Read this first

- **Claude coordinates again** (26 December, night). It plans and reviews; other AIs build. It works on a tight usage limit, so no constant watching.
- **The owner merges pull requests on GitHub in person.** Do not write merge prompts for any AI.
- **Order: build everything first** (features, Daylight menus, 3D art, living animations, lighting), **then speed and performance.** This replaces "speed first".
- Gemini is the backup coordinator. If you are Gemini and Claude is out of usage, everything below applies to you: you plan and advise, the owner pastes and merges.
- **Never make anything up.** If you have not seen it, say so.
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

**26 December, newest, wins over anything below:** speed first (at least 30 fps on Medium in a busy city, as fast as possible); the style is **clean, slightly cartoonish Quaternius, not realistic**, using the owner's downloaded packs; other AIs review those; new menus and ground and water at once, by different AIs; animals roam for looks only; Windows only.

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

## 3. Where things stand (26 December, 10:40 PM, checked on GitHub)

**Merged:** #458, #469, #472, #483, #488, #545, #546, #563, #564, #567, #569, #570 (Daylight menus, step 1), #572, #573, #576, #578, #579.

**Open and next:**
- V3-931 living animations: **no pull request, and the branch on GitHub has no commit of its own.** The work is only on the laptop. Push it first.
- #580 (art, V3-926): open draft, red. Holds an earlier conversion, not the newer textured batch.
- #577: open, not a draft, conflicts with `main`, no checks. #508: draft, conflicts, no checks.

**Why `main` is red (three faults):**
1. `tests/test_daylight_ui.gd`: `run` and its helpers are not `static`. The test runner stops there, hangs, and GitHub cancels the run after 20 minutes. Every test after that file has not run since #570.
2. `tests/test_animal_view.gd`: four `world.free()` lines. `SimWorld` frees itself, so each line is a `SCRIPT ERROR`, which fails the check by itself.
3. The model check fails 8 of the Blender buildings (since #469 was merged). The roofs are not open. The roof rule casts rays over the pavement in front and over the low base of a tower. The "not connected" messages are small details, at most 0.54 m across and under 0.2 m from the building.

**Art and the checks:** the model check reads only `assets/models/blender/`, so its 4.5 MB limit does not apply to `quaternius/` or `owner_packs/`. What does apply: `tests/test_licences.gd` needs every new asset file or folder listed in `assets/CREDITS.md` in backticks, and `tests/test_art_assets.gd` expects exactly 11 building model paths, so a pull request that adds buildings must update that number.

## 4. The two worker chats now
Paste in this order. Both are OpenCode.

**Chat 1** (folder `syncity-opencode`):
```
Repo farshaikh17/syncity-unlimited. Never use --force, never merge, never delete work, never weaken a test beyond what is written here.
Part A. git fetch. On branch oc/V3-931-living-animations, check git log origin/main..HEAD and git status. Commit your V3-931 files only (not .import files), push the branch and open a pull request titled [V3-931][OpenCode] Living animations. If you cannot find the work, say so.
Part B. New branch oc/fix-main from origin/main, only these changes:
1. tests/test_daylight_ui.gd: make run and every helper function "static func".
2. tests/test_animal_view.gd: delete the four "world.free()" lines.
3. tests/model_check.gd, roof rule: take the x/z grid limits only from vertices at least BUILDING_MIN_HEIGHT above the lowest point (return false if there are none), and count a ray as covered if it hits at or above lowest point + min(half the height, BUILDING_MIN_HEIGHT).
4. tests/model_check.gd, loose rule: add const DECORATION_SIZE = 0.6 and ignore an unconnected group whose longest side is smaller than that.
Run godot --headless --path . --import --quit, then godot --headless --path . --script res://tests/test_runner.gd. Tests after test_daylight_ui have not run since pull request 570, so new failures may appear: fix them if the fix is small and clear, otherwise report them. Push and open a pull request titled [fix] Make main green.
End with 4 lines: Status:, PR link:, Summary (2 lines max):, What is left or blocked:
```

**Chat 2** (folder `syncity-opencode-10/repo`, after it has finished and reported its present task, and after the owner has approved the two preview pictures):
```
Repo farshaikh17/syncity-unlimited. Never use --force, never merge, never delete files or work.
Get the V3-926 art batch onto GitHub. First run: git checkout -- assets/cards assets/fonts assets/icon assets/models/blender assets/models/*.import assets/music assets/textures
git fetch, then make a new branch oc/V3-926-art-2 from origin/main and bring over only assets/models/quaternius, assets/models/owner_packs and assets/CREDITS.md (keep main's CREDITS lines and add yours). Leave out the three raw skyline files (San Francisco, Dallas, Sydney); keep them on the laptop.
Every new file or folder must be listed in assets/CREDITS.md in backticks with source and licence. If you add model_path entries in data/, update the expected count in tests/test_art_assets.gd to the true number.
Run godot --headless --path . --import --quit, then godot --headless --path . --script res://tests/test_runner.gd. Open a draft pull request titled [V3-926][OpenCode] Owner art, batch 2, and say that pull request 580 holds the earlier batch.
End with 4 lines: Status:, PR link:, Summary (2 lines max):, What is left or blocked:
```

After the "Make main green" pull request is merged, both branches merge `origin/main` before the owner merges them.

## 5. Rules every AI follows

- Read BOARD.md and the open pull requests first. An open pull request with the task number is the claim.
- Sign before working: a draft pull request titled `[V3-000][AI, chat] what it is`.
- A task signed or pushed less than 6 hours ago belongs to its owner. After that, take over the **same branch**; never restart or remove working code without writing why.
- **Never** push to `main`, rewrite history, delete another's branch, skip or weaken a test, add a paid service, or put a password or key in the repository (it is public).
- Builders never merge. Nobody approves their own work.
- Rules of the game go in `sim/`, player actions through `CommandBus`, numbers in `data/`, old saves must still open.
- Test: `godot --headless --path . --import --quit`, then `godot --headless --path . --script res://tests/test_runner.gd`. It must end with "PASSED" and show no `SCRIPT ERROR`.
- One shared register of tests (`docs/TESTS.md`): a test with a result is repeated only if a file it covers has changed.

## 6. Reviewing and merging (the owner merges)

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
**Replaced in part on 26 December:** the art is Quaternius plus packs the owner picked and has checked the licences of (brief 53). The licence rules below still hold.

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
1. `main` green.
2. Build everything: features, Daylight menus, art in the game, living animations, lighting.
3. Speed pass (brief 51): 30 fps or more on Medium in a busy city on the owner's laptop.
4. Testing rows and sample cities, then the final test (V3-818); the owner builds for Windows and plays.

**Log.** Keep `docs/COORDINATOR-LOG.md` (date, merged, sent back, assigned, the owner's decisions in their words, money spent). If you cannot write to GitHub, keep the same as a running summary the owner can paste to Claude.
